//
//  ScriptureReference.swift
//  Concordancia Biblica
//
//  Recognises "Juan 3:16", "1 Cor 13", "Sal 23:1-6" and friends.
//

import Foundation

/// A reference the user typed into the search field.
struct ScriptureReference: Equatable {
    let book: Book
    let chapter: Int?
    let verse: Int?
    let endVerse: Int?

    var display: String {
        var text = book.name
        if let chapter { text += " \(chapter)" }
        if let verse { text += ":\(verse)" }
        if let endVerse { text += "-\(endVerse)" }
        return text
    }

    /// The verse to open, when the reference names one.
    func verseID() -> VerseID? {
        guard let chapter, let verse else { return nil }
        return VerseID(book: book.id, chapter: chapter, verse: verse)
    }
}

enum ScriptureReferenceParser {
    /// Common Spanish abbreviations that aren't already a slug or a name
    /// prefix. Hand-curated — this is editorial, not derivable.
    private static let aliases: [String: String] = [
        "gen": "gn", "ge": "gn",
        "exo": "ex", "exod": "ex",
        "lev": "lv",
        "num": "nm",
        "deut": "dt", "deu": "dt",
        "jos": "jos", "josue": "jos",
        "jue": "jue", "jc": "jue",
        "rut": "rt",
        "1sam": "1s", "2sam": "2s",
        "1re": "1r", "1rey": "1r", "2re": "2r", "2rey": "2r",
        "1cron": "1cr", "2cron": "2cr",
        "esd": "esd",
        "neh": "neh",
        "est": "est",
        "sal": "sal", "sl": "sal", "salmo": "sal", "salmos": "sal",
        "prov": "pr", "pro": "pr",
        "ecl": "ec", "ecle": "ec",
        "cant": "cnt", "cnt": "cnt",
        "isa": "is",
        "jer": "jer",
        "lam": "lm",
        "eze": "ez", "ezeq": "ez",
        "dan": "dn",
        "ose": "os",
        "joe": "jl",
        "amo": "am",
        "abd": "abd",
        "jon": "jon",
        "miq": "miq",
        "nah": "nah",
        "hab": "hab",
        "sof": "sof",
        "hag": "hag",
        "zac": "zac",
        "mal": "mal",
        "mat": "mt",
        "mar": "mr", "mc": "mr",
        "luc": "lc",
        "juan": "jn",
        "hech": "hch", "hec": "hch",
        "rom": "ro",
        "1cor": "1co", "2cor": "2co",
        "gal": "ga",
        "efe": "ef",
        "flp": "fil", "fili": "fil",
        "col": "col",
        "1tes": "1ts", "2tes": "2ts",
        "1tim": "1ti", "2tim": "2ti",
        "tit": "tit",
        "flm": "flm", "file": "flm",
        "heb": "heb",
        "sant": "stg",
        "1pe": "1p", "1ped": "1p", "2pe": "2p", "2ped": "2p",
        "1jn": "1jn", "2jn": "2jn", "3jn": "3jn",
        "jud": "jud",
        "apoc": "ap", "apo": "ap",
    ]

    private static let ordinals: [String: Int] = [
        "1": 1, "2": 2, "3": 3,
        "i": 1, "ii": 2, "iii": 3,
        "1a": 1, "1ra": 1, "2a": 2, "2da": 2, "3a": 3, "3ra": 3,
        "primera": 1, "segunda": 2, "tercera": 3,
    ]

    // 1: optional ordinal, which must be a separate word ("1 Corintios").
    // 2: the book token, which may itself start with a digit so that slug
    //    input works too ("1jn 3:16", "1co 13").
    // 3: chapter, 4: verse, 5: end of a verse range.
    private static let pattern = try! NSRegularExpression(
        pattern: #"^(?:(1|2|3|i|ii|iii|1a|1ra|2a|2da|3a|3ra|primera|segunda|tercera)\s+)?"#
              + #"(\d?[a-z]+)\.?"#
              + #"(?:\s*(\d{1,3})"#
              + #"(?:\s*[:.,]\s*(\d{1,3})(?:\s*-\s*(\d{1,3}))?)?)?$"#,
        options: [])

    /// Parses `input` as a reference. Returns nil when it doesn't look like one.
    ///
    /// Callers should treat a hit as an *offer* (a card above the results), not
    /// as a navigation: someone searching for the name "Juan" must still get
    /// text results.
    static func parse(_ input: String, books: BookIndex) -> ScriptureReference? {
        let normalized = normalize(input)
        guard !normalized.isEmpty else { return nil }

        let range = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
        guard let match = pattern.firstMatch(in: normalized, range: range) else { return nil }

        func group(_ index: Int) -> String? {
            guard let r = Range(match.range(at: index), in: normalized) else { return nil }
            return String(normalized[r])
        }

        let ordinal = group(1).flatMap { ordinals[$0] }
        guard let name = group(2) else { return nil }
        guard let book = resolveBook(ordinal: ordinal, name: name, books: books) else { return nil }

        let chapter = group(3).flatMap(Int.init)
        let verse = group(4).flatMap(Int.init)
        let endVerse = group(5).flatMap(Int.init)

        // Reject impossible chapters outright so we never offer a dead link.
        if let chapter, chapter < 1 || chapter > book.chapterCount { return nil }
        if let verse, verse < 1 { return nil }
        if let endVerse, let verse, endVerse < verse { return nil }

        return ScriptureReference(book: book, chapter: chapter,
                                  verse: verse, endVerse: endVerse)
    }

    private static func resolveBook(ordinal: Int?, name: String, books: BookIndex) -> Book? {
        // With an ordinal, "1" + "corintios" reproduces both the slug ("1co"
        // via the alias table) and the full name ("1corintios").
        let key = ordinal.map { "\($0)\(name)" } ?? name

        if let book = books.book(slug: key) { return book }
        if let slug = aliases[key], let book = books.book(slug: slug) { return book }
        // Compared without spaces because `key` joins the ordinal to the name
        // ("1" + "corintios"), while the stored name is "1 Corintios".
        if let book = books.all.first(where: { compact($0.name) == key }) { return book }

        // Unique prefix: "apoc" -> Apocalipsis, but a prefix matching several
        // books is ambiguous and rejected.
        let candidates = books.all.filter { compact($0.name).hasPrefix(key) }
        return candidates.count == 1 ? candidates[0] : nil
    }

    /// Case- and accent-insensitive. Dots are deliberately *kept*: they are
    /// significant as the chapter/verse separator in "jn.3.16", and a trailing
    /// abbreviation dot ("Gn.") is consumed by the pattern instead.
    private static func normalize(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
    }

    private static func compact(_ value: String) -> String {
        normalize(value).filter { !$0.isWhitespace }
    }
}
