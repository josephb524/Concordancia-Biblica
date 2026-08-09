//
//  BibleDatabase.swift
//  Concordancia Biblica
//
//  All Bible reads go through here.
//
//  This replaces decoding a 10.6 MB JSON file on the main thread at launch and
//  re-folding all 31,104 verses in Swift on every search. Opening the database
//  is a memory-mapped `sqlite3_open` costing about a millisecond, and the
//  folding is done once at build time.
//

import Foundation

/// Serialised access to the bundled Bible database.
///
/// An actor because the connection is opened `NOMUTEX` — cheaper, and safe
/// precisely because the actor guarantees one caller at a time. Every query
/// therefore runs off the main thread.
actor BibleDatabase {
    private let connection: SQLiteConnection
    private var statements: [String: SQLiteStatement] = [:]

    /// Book metadata, resolved once at startup.
    ///
    /// `nonisolated` because it is immutable after `init`, so views can read
    /// book names and build the browser without awaiting the actor.
    nonisolated let books: BookIndex

    init(url: URL) throws {
        connection = try SQLiteConnection(readOnlyPath: url.path)

        let statement = try connection.prepare("""
            SELECT id, slug, name, testament, chapter_count, verse_count
            FROM books ORDER BY id
            """)
        let loaded = try statement.rows { row in
            Book(id: row.int(0),
                 slug: row.string(1),
                 name: row.string(2),
                 testament: Testament(rawValue: row.string(3)) ?? .old,
                 chapterCount: row.int(4),
                 verseCount: row.int(5))
        }
        guard !loaded.isEmpty else {
            throw SQLiteError.step(message: "la base de datos no contiene libros")
        }
        books = BookIndex(loaded)
    }

    /// Opens the database shipped in the app bundle.
    static func bundled() throws -> BibleDatabase {
        guard let url = Bundle.main.url(forResource: "bible", withExtension: "sqlite") else {
            throw SQLiteError.open(path: "bible.sqlite", message: "no está en el paquete")
        }
        return try BibleDatabase(url: url)
    }

    private func statement(_ sql: String) throws -> SQLiteStatement {
        if let cached = statements[sql] { return cached }
        let prepared = try connection.prepare(sql)
        statements[sql] = prepared
        return prepared
    }

    // MARK: - Reading

    /// Verse counts for each chapter of a book, indexed from chapter 1.
    func chapterVerseCounts(bookID: Int) throws -> [Int] {
        let statement = try statement("""
            SELECT verse_count FROM chapters WHERE book_id = ?1 ORDER BY chapter
            """)
        statement.bind(bookID, at: 1)
        return try statement.rows { $0.int(0) }
    }

    func verses(bookID: Int, chapter: Int) throws -> [Verse] {
        let statement = try statement("""
            SELECT v.id, b.name, v.chapter, v.verse, v.text
            FROM verses v JOIN books b ON b.id = v.book_id
            WHERE v.book_id = ?1 AND v.chapter = ?2
            ORDER BY v.verse
            """)
        statement.bind(bookID, at: 1).bind(chapter, at: 2)
        return try statement.rows(Self.verse)
    }

    func verse(_ id: VerseID) throws -> Verse? {
        let statement = try statement("""
            SELECT v.id, b.name, v.chapter, v.verse, v.text
            FROM verses v JOIN books b ON b.id = v.book_id
            WHERE v.id = ?1
            """)
        statement.bind(id.raw, at: 1)
        return try statement.firstRow(Self.verse)
    }

    /// Resolves many verses at once, preserving the order of `ids`.
    /// Used by favourites, which store only IDs.
    func verses(ids: [VerseID]) throws -> [Verse] {
        guard !ids.isEmpty else { return [] }
        var resolved: [VerseID: Verse] = [:]
        // Chunked so the statement cache doesn't grow a new entry per distinct
        // favourites count.
        for chunk in stride(from: 0, to: ids.count, by: 64).map({
            Array(ids[$0..<min($0 + 64, ids.count)])
        }) {
            let placeholders = chunk.indices.map { "?\($0 + 1)" }.joined(separator: ",")
            let statement = try statement("""
                SELECT v.id, b.name, v.chapter, v.verse, v.text
                FROM verses v JOIN books b ON b.id = v.book_id
                WHERE v.id IN (\(placeholders))
                """)
            for (offset, id) in chunk.enumerated() {
                statement.bind(id.raw, at: Int32(offset + 1))
            }
            for verse in try statement.rows(Self.verse) {
                resolved[verse.id] = verse
            }
        }
        return ids.compactMap { resolved[$0] }
    }

    /// A deterministic "verse of the day" for a given day number.
    func verse(forDay day: Int) throws -> Verse? {
        let statement = try statement("SELECT count(*) FROM verses")
        guard let total = try statement.firstRow({ $0.int(0) }), total > 0 else { return nil }
        let offsetStatement = try self.statement("""
            SELECT v.id, b.name, v.chapter, v.verse, v.text
            FROM verses v JOIN books b ON b.id = v.book_id
            ORDER BY v.id LIMIT 1 OFFSET ?1
            """)
        offsetStatement.bind(abs(day &* 7919) % total, at: 1)
        return try offsetStatement.firstRow(Self.verse)
    }

    // MARK: - Search

    /// Substring search over the folded column.
    ///
    /// `LIKE '%needle%'` can't use an index, but scanning all 31,104 folded
    /// verses measures 1.5-7 ms — quicker than the full-text lookup it
    /// replaced for most queries, and it matches inside words, which is what
    /// makes typing feel responsive.
    func search(_ query: SearchQuery, limit: Int, offset: Int = 0) throws -> [SearchHit] {
        guard !query.isEmpty else { return [] }
        let range = books.range(for: query.scope)
        let statement = try statement("""
            SELECT v.id, b.name, v.chapter, v.verse, v.text, v.text_norm
            FROM verses v JOIN books b ON b.id = v.book_id
            WHERE v.text_norm LIKE ?1 ESCAPE '\\' AND v.book_id BETWEEN ?2 AND ?3
            ORDER BY v.id
            LIMIT ?4 OFFSET ?5
            """)
        statement
            .bind(query.likePattern, at: 1)
            .bind(range.lowerBound, at: 2)
            .bind(range.upperBound, at: 3)
            .bind(limit, at: 4)
            .bind(offset, at: 5)

        return try statement.rows { row in
            let verse = Verse(id: VerseID(raw: row.int64(0)),
                              bookName: row.string(1),
                              chapter: row.int(2),
                              verse: row.int(3),
                              text: row.string(4))
            // Offsets found in the folded text are valid against the original
            // because the fold preserves length (asserted at build time).
            return SearchHit(verse: verse,
                             matchRanges: Fold.ranges(of: query.needle, in: row.string(5)))
        }
    }

    /// Where `query` matches inside one specific verse.
    ///
    /// Used by the detail screen so it can highlight without re-running the
    /// whole search or doing any string matching of its own.
    func matchRanges(for id: VerseID, query: SearchQuery) throws -> [Range<Int>] {
        guard !query.isEmpty else { return [] }
        let statement = try statement("SELECT text_norm FROM verses WHERE id = ?1")
        statement.bind(id.raw, at: 1)
        guard let normalized = try statement.firstRow({ $0.string(0) }) else { return [] }
        return Fold.ranges(of: query.needle, in: normalized)
    }

    func matchCount(_ query: SearchQuery) throws -> Int {
        guard !query.isEmpty else { return 0 }
        let range = books.range(for: query.scope)
        let statement = try statement("""
            SELECT count(*) FROM verses
            WHERE text_norm LIKE ?1 ESCAPE '\\' AND book_id BETWEEN ?2 AND ?3
            """)
        statement
            .bind(query.likePattern, at: 1)
            .bind(range.lowerBound, at: 2)
            .bind(range.upperBound, at: 3)
        return try statement.firstRow { $0.int(0) } ?? 0
    }

    /// Match counts per book, for grouping results.
    func matchCountsByBook(_ query: SearchQuery) throws -> [Int: Int] {
        guard !query.isEmpty else { return [:] }
        let range = books.range(for: query.scope)
        let statement = try statement("""
            SELECT book_id, count(*) FROM verses
            WHERE text_norm LIKE ?1 ESCAPE '\\' AND book_id BETWEEN ?2 AND ?3
            GROUP BY book_id ORDER BY book_id
            """)
        statement
            .bind(query.likePattern, at: 1)
            .bind(range.lowerBound, at: 2)
            .bind(range.upperBound, at: 3)
        let pairs = try statement.rows { ($0.int(0), $0.int(1)) }
        return Dictionary(uniqueKeysWithValues: pairs)
    }

    // MARK: - Helpers

    private static func verse(_ row: SQLiteStatement) -> Verse {
        Verse(id: VerseID(raw: row.int64(0)),
              bookName: row.string(1),
              chapter: row.int(2),
              verse: row.int(3),
              text: row.string(4))
    }

}
