//
//  Fold.swift
//  Concordancia Biblica
//
//  Accent- and case-insensitive folding for substring search.
//

import Foundation

enum Fold {
    /// Folds `text` for searching: accents removed, ASCII letters lowercased.
    ///
    /// **This must stay identical to `fold()` in `Tools/build_bible_db.py`**,
    /// which produces the `text_norm` column queries run against. `make verify`
    /// re-folds every verse with this function and compares, so drift fails
    /// loudly rather than silently returning wrong results.
    ///
    /// It is also **length-preserving** — one character in, one out. That is
    /// what lets a match offset found in the folded text be used directly as a
    /// UTF-16 offset into the original when highlighting. The build script
    /// asserts the invariant over the whole corpus.
    static func apply(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "á", "Á": result.append("a")
            case "é", "É": result.append("e")
            case "í", "Í": result.append("i")
            case "ó", "Ó": result.append("o")
            case "ú", "Ú", "ü", "Ü": result.append("u")
            case "ñ", "Ñ": result.append("n")
            case "A"..."Z":
                // Safe: the range guarantees an ASCII scalar.
                result.append(Character(UnicodeScalar(character.asciiValue! + 32)))
            default:
                result.append(character)
            }
        }
        return result
    }

    /// Every occurrence of `needle` in `haystack`, as UTF-16 offsets.
    ///
    /// Both strings must already be folded. Because folding preserves length,
    /// these offsets are equally valid against the *unfolded* verse text —
    /// which is how highlighting avoids the index-space mixing that made the
    /// original implementation fragile on accented text.
    static func ranges(of needle: String, in haystack: String) -> [Range<Int>] {
        guard !needle.isEmpty else { return [] }
        var result: [Range<Int>] = []
        var from = haystack.startIndex
        while let found = haystack.range(of: needle, range: from..<haystack.endIndex) {
            result.append(found.lowerBound.utf16Offset(in: haystack)
                          ..< found.upperBound.utf16Offset(in: haystack))
            from = found.upperBound
        }
        return result
    }
}
