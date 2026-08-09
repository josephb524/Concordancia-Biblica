//
//  SearchQuery.swift
//  Concordancia Biblica
//
//  What the user typed, ready to match against `verses.text_norm`.
//

import Foundation

/// A search as a single folded substring.
///
/// Matching is accent- and case-insensitive and matches *anywhere* in a verse,
/// including inside a word: "amor" finds "clamor", "jesu" finds "Jesús". This
/// is the behaviour the app has always had, and it's what makes search feel
/// responsive while typing — every prefix of a word matches something.
struct SearchQuery: Equatable, Sendable {
    /// Exactly what was typed, kept so it can be shown back and passed along.
    let text: String
    /// The folded form actually matched against.
    let needle: String
    let scope: Testament?

    var isEmpty: Bool { needle.isEmpty }

    init(text: String, scope: Testament? = nil) {
        self.text = text
        self.scope = scope
        needle = Fold.apply(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The pattern for `LIKE ... ESCAPE '\'`.
    ///
    /// `%` and `_` are LIKE wildcards and `\` is the escape character, so a
    /// user typing any of them must have it treated as literal text rather
    /// than as syntax.
    var likePattern: String {
        var escaped = ""
        escaped.reserveCapacity(needle.count + 2)
        for character in needle {
            if character == "%" || character == "_" || character == "\\" {
                escaped.append("\\")
            }
            escaped.append(character)
        }
        return "%\(escaped)%"
    }
}
