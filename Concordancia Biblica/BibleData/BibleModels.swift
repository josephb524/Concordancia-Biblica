//
//  BibleModels.swift
//  Concordancia Biblica
//
//  View-facing value types resolved from the database.
//

import Foundation

enum Testament: String, Codable, Sendable, CaseIterable {
    case old = "OT"
    case new = "NT"

    var displayName: String {
        switch self {
        case .old: return "Antiguo Testamento"
        case .new: return "Nuevo Testamento"
        }
    }
}

/// A book's metadata. Loaded once at startup and never mutated.
struct Book: Identifiable, Hashable, Sendable {
    let id: Int
    let slug: String
    let name: String
    let testament: Testament
    let chapterCount: Int
    let verseCount: Int
}

/// An in-memory index over the 66 books.
///
/// Small enough to keep resident, and it means book name lookups, slug
/// resolution and reference parsing never touch the database.
struct BookIndex: Sendable {
    let all: [Book]
    private let byID: [Int: Book]
    private let bySlug: [String: Book]

    init(_ books: [Book]) {
        all = books
        byID = Dictionary(uniqueKeysWithValues: books.map { ($0.id, $0) })
        bySlug = Dictionary(uniqueKeysWithValues: books.map { ($0.slug, $0) })
    }

    func book(id: Int) -> Book? { byID[id] }
    func book(slug: String) -> Book? { bySlug[slug.lowercased()] }

    /// Looks a book up by display name, ignoring case, accents and spacing.
    ///
    /// Needed because the legacy favourites blob stored unaccented names
    /// ("Exodo", "1 Corintios") while the database now holds proper ones
    /// ("Éxodo"). Used by the favourites migration.
    func book(matchingName name: String) -> Book? {
        let target = Self.normalize(name)
        return all.first { Self.normalize($0.name) == target }
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .filter { !$0.isWhitespace }
    }

    func books(in testament: Testament) -> [Book] {
        all.filter { $0.testament == testament }
    }

    /// Book-ID range for a testament. The data is ordered so each testament is
    /// contiguous, which lets a scoped search be a plain `BETWEEN` on book_id
    /// rather than a join or an `IN` list.
    func range(for testament: Testament?) -> ClosedRange<Int> {
        guard let testament else { return 0...(all.count - 1) }
        let ids = all.filter { $0.testament == testament }.map(\.id)
        return (ids.min() ?? 0)...(ids.max() ?? 0)
    }
}

/// A verse resolved for display.
struct Verse: Identifiable, Hashable, Sendable {
    let id: VerseID
    let bookName: String
    let chapter: Int
    let verse: Int
    let text: String

    var reference: String { "\(bookName) \(chapter):\(verse)" }

    /// The text shared or copied, reference first.
    var shareText: String { "\(reference)\n\(text)" }
}

/// A search result: the verse plus where the query matched inside it.
///
/// Ranges are UTF-16 offsets into `verse.text`, computed once by the database
/// layer from FTS5's `highlight()`. The view never re-searches the text — the
/// previous implementation did, using mismatched index spaces, which was both
/// slow and a latent out-of-bounds crash.
struct SearchHit: Identifiable, Hashable, Sendable {
    let verse: Verse
    let matchRanges: [Range<Int>]

    var id: VerseID { verse.id }
}
