//
//  VerseHighlighter.swift
//  Concordancia Biblica
//
//  Builds the highlighted verse text from ranges the database already
//  computed. The view does no searching and no index arithmetic of its own.
//

import SwiftUI

enum VerseHighlighter {
    /// Applies match highlighting to `text`.
    ///
    /// `ranges` are UTF-16 offsets produced by `Fold.ranges(of:in:)`.
    /// `String.Index(utf16Offset:in:)` is the documented bridge from that
    /// offset space, so there is no mixing of Character and UTF-16 indices —
    /// the bug that made the old highlighter fragile on accented text.
    /// Matches are marked with weight and colour rather than a background.
    ///
    /// `AttributedString` can only paint a full-line-height rectangle with
    /// square corners and no horizontal padding, which hugs the glyphs and
    /// reads as a text-selection artifact. Padding or rounding it inline needs
    /// `TextRenderer` (iOS 18); the deployment target is 17.5.
    ///
    /// - Parameter color: the match colour. Defaults to the brand blue, for
    ///   neutral surfaces; pass a dark value when the text sits on the gradient.
    static func attributed(_ text: String,
                           ranges: [Range<Int>],
                           color: Color = Brand.blue) -> AttributedString {
        guard !ranges.isEmpty else { return AttributedString(text) }

        var result = AttributedString()
        var cursor = text.startIndex

        for range in ranges {
            let lower = String.Index(utf16Offset: range.lowerBound, in: text)
            let upper = String.Index(utf16Offset: range.upperBound, in: text)
            // Defensive: unreachable given the ranges come from the same
            // string, but degrade to unhighlighted rather than trap.
            guard lower >= cursor, upper <= text.endIndex, lower < upper else { continue }

            result.append(AttributedString(text[cursor..<lower]))

            var match = AttributedString(text[lower..<upper])
            match.inlinePresentationIntent = .stronglyEmphasized
            match.foregroundColor = color
            result.append(match)

            cursor = upper
        }

        result.append(AttributedString(text[cursor...]))
        return result
    }
}
