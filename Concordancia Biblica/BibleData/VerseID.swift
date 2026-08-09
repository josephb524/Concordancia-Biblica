//
//  VerseID.swift
//  Concordancia Biblica
//
//  Stable identity for a verse.
//
//  The bundled data used to key verses by random UUID, which meant favourites
//  broke if the corpus was ever regenerated and nothing could be deep-linked.
//  A verse is now identified by where it *is*.
//

import Foundation

/// A verse's canonical position, packed into a single integer.
///
/// Layout: `book << 24 | chapter << 12 | verse`. Book fits in 8 bits (66
/// books), chapter and verse in 12 each (max 150 and 176 respectively). The
/// packed value is also the row ID in the database, and sorting by it yields
/// canonical Bible order — which is exactly the order search results and
/// favourites want.
struct VerseID: Hashable, Comparable, Sendable {
    let raw: Int64

    init(raw: Int64) {
        self.raw = raw
    }

    init(book: Int, chapter: Int, verse: Int) {
        raw = Int64(book) << 24 | Int64(chapter) << 12 | Int64(verse)
    }

    var book: Int { Int(raw >> 24) }
    var chapter: Int { Int((raw >> 12) & 0xFFF) }
    var verse: Int { Int(raw & 0xFFF) }

    static func < (lhs: VerseID, rhs: VerseID) -> Bool { lhs.raw < rhs.raw }
}

// MARK: - Persisted form

extension VerseID {
    /// The form written to disk and used in deep links, e.g. `"jn.3.16"`.
    ///
    /// Deliberately *not* the packed integer: that depends on canonical book
    /// ordering, whereas a slug does not. Favourites therefore survive a data
    /// regeneration, and a stored value is legible when debugging.
    func slug(using books: BookIndex) -> String? {
        guard let info = books.book(id: book) else { return nil }
        return "\(info.slug).\(chapter).\(verse)"
    }

    /// Parses `"jn.3.16"`. Returns nil for an unknown book or malformed input.
    init?(slug: String, books: BookIndex) {
        let parts = slug.split(separator: ".")
        guard parts.count == 3,
              let info = books.book(slug: String(parts[0])),
              let chapter = Int(parts[1]), let verse = Int(parts[2]),
              (1..<4096).contains(chapter), (1..<4096).contains(verse)
        else { return nil }
        self.init(book: info.id, chapter: chapter, verse: verse)
    }
}

extension VerseID: CustomStringConvertible {
    /// Debug form only — the persisted form is `slug(using:)`.
    var description: String { "\(book).\(chapter).\(verse)" }
}
