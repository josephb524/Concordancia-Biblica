//
//  main.swift — logic checks for the Bible data + search layer.
//
//  Compiles the non-UI sources against the real generated database and
//  asserts on behaviour. Run with `make verify`.
//
//  This exists because the riskiest parts of the rewrite (FTS5 query
//  escaping, reference parsing, highlight-marker offsets) are pure logic that
//  should be checked without launching a simulator.
//

import Foundation

var failures = 0
var checks = 0

func expect(_ condition: Bool, _ label: String, _ detail: @autoclosure () -> String = "") {
    checks += 1
    if condition {
        print("  ok    \(label)")
    } else {
        failures += 1
        let extra = detail()
        print("  FAIL  \(label)\(extra.isEmpty ? "" : "  — \(extra)")")
    }
}

func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
    expect(actual == expected, label, "got \(actual), expected \(expected)")
}

func section(_ title: String) {
    print("\n\(title)")
}

// ---------------------------------------------------------------------------

let dbPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Concordancia Biblica/bible.sqlite"

let database: BibleDatabase
do {
    database = try BibleDatabase(url: URL(fileURLWithPath: dbPath))
} catch {
    print("cannot open \(dbPath): \(error)")
    exit(1)
}
// `books` is nonisolated — immutable after init — so it needs no await.
let books = database.books

// ---------------------------------------------------------------------------
section("Book index")

expectEqual(books.all.count, 66, "66 books")
expectEqual(books.books(in: .old).count, 39, "39 in the Old Testament")
expectEqual(books.books(in: .new).count, 27, "27 in the New Testament")
expectEqual(books.book(slug: "gn")?.name, "Génesis", "slug gn resolves, accented")
expectEqual(books.book(slug: "1co")?.name, "1 Corintios", "slug 1co resolves")
expectEqual(books.range(for: .old), 0...38, "Old Testament is a contiguous ID range")
expectEqual(books.range(for: .new), 39...65, "New Testament is a contiguous ID range")
expectEqual(books.range(for: nil), 0...65, "whole Bible range")
// The legacy favourites blob stored unaccented names.
expectEqual(books.book(matchingName: "Exodo")?.slug, "ex", "legacy 'Exodo' matches Éxodo")
expectEqual(books.book(matchingName: "1 Corintios")?.slug, "1co", "legacy '1 Corintios' matches")

// ---------------------------------------------------------------------------
section("VerseID")

let john316 = VerseID(book: 42, chapter: 3, verse: 16)
expectEqual(john316.book, 42, "book unpacks")
expectEqual(john316.chapter, 3, "chapter unpacks")
expectEqual(john316.verse, 16, "verse unpacks")
expectEqual(john316.slug(using: books), "jn.3.16", "slug round-trips out")
expectEqual(VerseID(slug: "jn.3.16", books: books), john316, "slug round-trips in")
expect(VerseID(slug: "zz.1.1", books: books) == nil, "unknown book slug rejected")
expect(VerseID(slug: "jn.3", books: books) == nil, "malformed slug rejected")
// Sorting by the packed value must give canonical order.
let unsorted = [VerseID(book: 42, chapter: 3, verse: 16),
                VerseID(book: 0, chapter: 1, verse: 1),
                VerseID(book: 42, chapter: 1, verse: 1),
                VerseID(book: 0, chapter: 1, verse: 2)]
expectEqual(unsorted.sorted().map { $0.slug(using: books)! },
            ["gn.1.1", "gn.1.2", "jn.1.1", "jn.3.16"],
            "packed IDs sort canonically")

// ---------------------------------------------------------------------------
section("Folding")

// The Swift fold and the build script's fold must agree exactly, or every
// search silently returns the wrong rows. Checked against the real column.
expectEqual(Fold.apply("Jehová"), "jehova", "accents folded")
expectEqual(Fold.apply("SEÑOR"), "senor", "uppercase and ñ folded")
expectEqual(Fold.apply("creó"), "creo", "ó folded")
expectEqual(Fold.apply("¿Quién?"), "¿quien?", "punctuation preserved")
expectEqual(Fold.apply("Jesús").count, "Jesús".count, "fold preserves length")

// Ranges are found in folded text but applied to the original, which only
// works because folding preserves length.
expectEqual(Fold.ranges(of: "amor", in: "por amor a los"), [4..<8], "single match range")
expectEqual(Fold.ranges(of: "a", in: "banana").count, 3, "all occurrences found")
expectEqual(Fold.ranges(of: "zz", in: "banana"), [], "no match yields no ranges")
do {
    // Accented haystack: the offset must still index the right substring in
    // the *unfolded* text. This is what the original highlighter got wrong.
    let original = "Jehová creó los cielos"
    let ranges = Fold.ranges(of: "creo", in: Fold.apply(original))
    expect(ranges.count == 1, "accented haystack matches")
    if let r = ranges.first {
        let lower = String.Index(utf16Offset: r.lowerBound, in: original)
        let upper = String.Index(utf16Offset: r.upperBound, in: original)
        expectEqual(String(original[lower..<upper]), "creó",
                    "offset from folded text indexes the original exactly")
    }
}

// The whole corpus, not a sample: if the Swift fold and the build script's
// fold ever disagree, every search silently returns wrong rows. This is the
// check that makes the two-language duplication safe.
do {
    let raw = try SQLiteConnection(readOnlyPath: dbPath)
    let statement = try raw.prepare("SELECT text, text_norm FROM verses")
    var mismatches = 0
    var lengthBreaks = 0
    var first = ""
    _ = try statement.rows { row -> Int in
        let text = row.string(0), stored = row.string(1)
        if Fold.apply(text) != stored {
            mismatches += 1
            if first.isEmpty { first = text }
        }
        if text.utf16.count != stored.utf16.count { lengthBreaks += 1 }
        return 0
    }
    expectEqual(mismatches, 0, "Swift fold matches text_norm for all 31,104 verses")
    if mismatches > 0 { print("        first mismatch: \(first.prefix(60))") }
    expectEqual(lengthBreaks, 0, "fold is length-preserving across the corpus")
}

// ---------------------------------------------------------------------------
section("Query building — LIKE escaping")

expectEqual(SearchQuery(text: "amor").needle, "amor", "folded needle")
expectEqual(SearchQuery(text: "  Amor  ").needle, "amor", "trimmed and lowercased")
expectEqual(SearchQuery(text: "Jesús").needle, "jesus", "accents folded in the query")
expectEqual(SearchQuery(text: "amor").likePattern, "%amor%", "wrapped in wildcards")
// A typed % or _ is literal text, not a LIKE wildcard.
expectEqual(SearchQuery(text: "50%").likePattern, "%50\\%%", "percent escaped")
expectEqual(SearchQuery(text: "a_b").likePattern, "%a\\_b%", "underscore escaped")
expect(SearchQuery(text: "").isEmpty, "empty input yields no needle")
expect(SearchQuery(text: "   ").isEmpty, "whitespace yields no needle")

// ---------------------------------------------------------------------------
section("Query execution — nothing typed may be read as syntax")

@MainActor
func run(_ text: String, scope: Testament? = nil) async -> Int {
    let query = SearchQuery(text: text, scope: scope)
    do {
        return try await database.matchCount(query)
    } catch {
        failures += 1
        print("  FAIL  query \(text.debugDescription) threw: \(error)")
        return -1
    }
}

// LIKE wildcards and anything that looked like FTS syntax must all be
// literal text now; none of these may throw.
for hostile in ["50%", "a_b", "back\\slash", "amor AND", "\"quoted", "(paren", "*star"] {
    let n = await run(hostile)
    expect(n >= 0, "hostile input \(hostile.debugDescription) is handled")
}

// ---------------------------------------------------------------------------
section("Search semantics")

let amor = await run("amor")
let clamor = await run("clamor")
expect(amor > 0, "'amor' matches something", "\(amor)")
expect(clamor > 0, "'clamor' matches something", "\(clamor)")

// Substring matching: a search matches inside words, so "amor" finds
// "clamor" and a half-typed word finds something.
expect(clamor > 0, "'clamor' matches")
expect(amor > clamor, "'amor' matches more than 'clamor' (it contains it)")
do {
    let hits = try await database.search(SearchQuery(text: "amor"), limit: 100_000)
    expect(hits.contains { $0.verse.text.lowercased().contains("clamor") },
           "'amor' does match verses containing 'clamor'")
    // Every hit really does contain the needle somewhere.
    let bogus = hits.filter { !Fold.apply($0.verse.text).contains("amor") }
    expect(bogus.isEmpty, "every hit contains the needle",
           bogus.first.map { $0.verse.reference } ?? "")
}
expect(await run("jesu") > 0, "partial word 'jesu' matches")
expect(await run("j") > 0, "single letter 'j' matches")

// Accent folding.
expect(await run("creo") > 0, "'creo' finds accented 'creó'")
expect(await run("senor") > 0, "'senor' finds 'Señor'")
let senorAccented = await run("Señor")
let senorPlain = await run("senor")
expectEqual(senorAccented, senorPlain, "accented and unaccented queries agree")

// Scoping.
expectEqual(await run("jesus", scope: .old), 0, "'jesus' has no Old Testament matches")
expect(await run("jesus", scope: .new) > 0, "'jesus' matches in the New Testament")
let jesusAll = await run("jesus")
let jesusNT = await run("jesus", scope: .new)
expectEqual(jesusAll, jesusNT, "whole-Bible equals NT for 'jesus'")

// Phrases are literal substrings.
do {
    let hits = try await database.search(SearchQuery(text: "en el principio"), limit: 10)
    expect(hits.contains { $0.verse.id == VerseID(book: 0, chapter: 1, verse: 1) },
           "literal phrase finds Génesis 1:1")
}

// ---------------------------------------------------------------------------
section("Reference parsing")

func ref(_ text: String) -> String? {
    ScriptureReferenceParser.parse(text, books: books).map(\.display)
}

expectEqual(ref("Juan 3:16"), "Juan 3:16", "Juan 3:16")
expectEqual(ref("juan 3:16"), "Juan 3:16", "lowercase")
expectEqual(ref("jn 3:16"), "Juan 3:16", "slug form")
expectEqual(ref("jn.3.16"), "Juan 3:16", "dotted slug form")
expectEqual(ref("1 Corintios 13:4"), "1 Corintios 13:4", "ordinal + full name")
expectEqual(ref("1 Cor 13"), "1 Corintios 13", "ordinal + abbreviation, chapter only")
expectEqual(ref("1co 13"), "1 Corintios 13", "slug with digit")
expectEqual(ref("1jn 2:3"), "1 Juan 2:3", "1 Juan by slug")
expectEqual(ref("Sal 23:1-6"), "Salmos 23:1-6", "verse range")
expectEqual(ref("Salmos"), "Salmos", "book alone")
expectEqual(ref("apoc 21"), "Apocalipsis 21", "unique prefix")
expectEqual(ref("Génesis 1:1"), "Génesis 1:1", "accented book name")
expectEqual(ref("Exodo 3"), "Éxodo 3", "unaccented input, accented output")
// Chapters that don't exist must not be offered.
expect(ref("Juan 99") == nil, "chapter beyond the book is rejected")
expect(ref("Judas 2") == nil, "Judas has one chapter, so 2 is rejected")
// Ordinary search words must not be mistaken for references.
expect(ref("amor") == nil, "'amor' is not a reference")
expect(ref("misericordia") == nil, "'misericordia' is not a reference")
expect(ref("") == nil, "empty is not a reference")

// ---------------------------------------------------------------------------
section("Verse and chapter reads")

do {
    let verse = try await database.verse(john316)
    expectEqual(verse?.reference, "Juan 3:16", "Juan 3:16 resolves")
    expect(verse?.text.contains("de tal manera amó Dios") == true, "with the expected text")

    let psalm119 = try await database.verses(bookID: 18, chapter: 119)
    expectEqual(psalm119.count, 176, "Salmos 119 has 176 verses")

    // The verse restored by the build script.
    let gen3312 = try await database.verse(VerseID(book: 0, chapter: 33, verse: 12))
    expect(gen3312 != nil, "Génesis 33:12 exists after the data patch")
    expect(gen3312?.text.contains("Esaú") == true, "and reads correctly")

    // Favourites resolve in the order they were asked for.
    let ids = [VerseID(book: 42, chapter: 3, verse: 16),
               VerseID(book: 0, chapter: 1, verse: 1)]
    let resolved = try await database.verses(ids: ids)
    expectEqual(resolved.map(\.reference), ["Juan 3:16", "Génesis 1:1"],
                "verses(ids:) preserves the requested order")

    // A missing ID must be skipped, not crash.
    let withGhost = try await database.verses(ids: ids + [VerseID(book: 0, chapter: 999, verse: 1)])
    expectEqual(withGhost.count, 2, "unknown IDs are dropped")
}

// ---------------------------------------------------------------------------
section("Single-verse highlighting")

do {
    let query = SearchQuery(text: "amor")
    let ranges = try await database.matchRanges(for: VerseID(book: 0, chapter: 18, verse: 24),
                                                 query: query)
    expect(!ranges.isEmpty, "the detail view gets ranges for a matching verse")

    let none = try await database.matchRanges(for: VerseID(book: 0, chapter: 1, verse: 1),
                                               query: query)
    expect(none.isEmpty, "and none for a non-matching verse")
}


// ---------------------------------------------------------------------------
section("Favourites")

@MainActor
func makeStore(_ name: String, seedLegacy: [[String: Any]]? = nil) -> (FavoritesStore, UserDefaults, URL) {
    let suite = "verify.\(name)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    let file = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("verify-\(name)-favorites.json")
    try? FileManager.default.removeItem(at: file)
    if let seedLegacy {
        let data = try! JSONSerialization.data(withJSONObject: seedLegacy)
        defaults.set(data, forKey: "favoriteVerses")
    }
    // cloud: nil so the checks never touch iCloud.
    let store = FavoritesStore(books: books, cloud: nil, defaults: defaults, fileURL: file)
    return (store, defaults, file)
}

do {
    let (store, _, file) = makeStore("basic")
    expect(store.isEmpty, "a fresh store is empty")

    let jn316 = VerseID(book: 42, chapter: 3, verse: 16)
    let gn11 = VerseID(book: 0, chapter: 1, verse: 1)

    store.add(jn316)
    expect(store.isFavorite(jn316), "added verse is a favourite")
    expect(!store.isFavorite(gn11), "other verses are not")

    store.add(jn316)
    expectEqual(store.favorites.count, 1, "adding twice does not duplicate")

    store.add(gn11)
    expectEqual(store.orderedIDs, [gn11, jn316], "canonical order is by position")

    store.order = .recent
    expectEqual(store.orderedIDs, [gn11, jn316], "recent order puts the newest first")

    expectEqual(store.toggle(jn316), false, "toggle removes")
    expect(!store.isFavorite(jn316), "and it is gone")
    expectEqual(store.toggle(jn316), true, "toggle adds back")

    store.remove(jn316)
    store.remove(gn11)
    expect(store.isEmpty, "removing everything empties the store")
    expect(FileManager.default.fileExists(atPath: file.path), "the store persisted to disk")
}

do {
    // Persistence round-trip through a second store over the same file.
    let suite = "verify.persist"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    let file = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("verify-persist-favorites.json")
    try? FileManager.default.removeItem(at: file)

    let first = FavoritesStore(books: books, cloud: nil, defaults: defaults, fileURL: file)
    first.add(VerseID(book: 42, chapter: 3, verse: 16))
    first.add(VerseID(book: 18, chapter: 23, verse: 1))

    let second = FavoritesStore(books: books, cloud: nil, defaults: defaults, fileURL: file)
    expectEqual(second.favorites.count, 2, "favourites survive a relaunch")
    expect(second.isFavorite(VerseID(book: 42, chapter: 3, verse: 16)),
           "and the right ones are present")
}

// ---------------------------------------------------------------------------
section("Favourites migration from the legacy format")

do {
    // The legacy blob stored unaccented book names and random UUIDs. IDs are
    // re-derived from bookName/chapter/verse; the UUIDs are never used.
    let legacy: [[String: Any]] = [
        ["id": "9adde8ce-f13c-4ccf-b33b-2be23dd80872", "bookName": "Juan",
         "chapterNumber": 3, "verseNumber": 16, "verseText": "Porque de tal manera…"],
        ["id": "1111", "bookName": "Exodo", "chapterNumber": 3, "verseNumber": 14,
         "verseText": "YO SOY"],
        ["id": "2222", "bookName": "1 Corintios", "chapterNumber": 13, "verseNumber": 4,
         "verseText": "El amor es sufrido"],
    ]
    let (store, defaults, _) = makeStore("migrate", seedLegacy: legacy)

    expectEqual(store.favorites.count, 3, "all three legacy favourites migrated")
    expect(store.isFavorite(VerseID(book: 42, chapter: 3, verse: 16)), "Juan 3:16 carried over")
    expect(store.isFavorite(VerseID(book: 1, chapter: 3, verse: 14)),
           "unaccented 'Exodo' resolved to Éxodo")
    expect(store.isFavorite(VerseID(book: 45, chapter: 13, verse: 4)),
           "'1 Corintios' resolved")
    expect(defaults.data(forKey: "favoriteVerses") != nil,
           "the legacy blob is preserved, not deleted")
    expect(defaults.bool(forKey: "favorites.migratedToV2"), "migration is marked complete")

    // Running again must not duplicate.
    FavoritesMigration.runIfNeeded(books: books, store: store, defaults: defaults)
    expectEqual(store.favorites.count, 3, "migration is idempotent")
}

do {
    // Unresolvable records must be skipped, not lost silently in a crash.
    let legacy: [[String: Any]] = [
        ["id": "a", "bookName": "Juan", "chapterNumber": 3, "verseNumber": 16, "verseText": ""],
        ["id": "b", "bookName": "Libro Inventado", "chapterNumber": 1, "verseNumber": 1,
         "verseText": ""],
        ["id": "c", "bookName": "Juan", "chapterNumber": 999, "verseNumber": 1, "verseText": ""],
    ]
    let (store, _, _) = makeStore("migrate-bad", seedLegacy: legacy)
    expectEqual(store.favorites.count, 1, "only the resolvable record migrated")
    expect(store.isFavorite(VerseID(book: 42, chapter: 3, verse: 16)), "and it is the right one")
}

do {
    // A corrupt blob must not crash or wipe anything.
    let suite = "verify.corrupt"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    defaults.set(Data([0xDE, 0xAD, 0xBE, 0xEF]), forKey: "favoriteVerses")
    let file = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("verify-corrupt-favorites.json")
    try? FileManager.default.removeItem(at: file)

    let store = FavoritesStore(books: books, cloud: nil, defaults: defaults, fileURL: file)
    expect(store.isEmpty, "a corrupt legacy blob yields an empty store")
    expect(defaults.data(forKey: "favoriteVerses") != nil,
           "and the corrupt blob is still preserved for recovery")
}

// ---------------------------------------------------------------------------
print("\n\(checks - failures)/\(checks) checks passed")
if failures > 0 {
    print("\(failures) FAILED")
    exit(1)
}
print("OK")
