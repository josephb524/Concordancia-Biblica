//
//  HighlightHelper.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 7/7/24.
//

import SwiftUI

struct HighlightHelper {
    static func highlightSearchTerm(in text: String, searchTerm: String) -> Text {
            let normalizedSearchTerm = searchTerm.normalized()
            let normalizedText = text.normalized()
            
            var result = Text("")
            var currentIndex = text.startIndex
            var searchRangeStart = normalizedText.startIndex
            
            while let range = normalizedText.range(of: normalizedSearchTerm, options: .caseInsensitive, range: searchRangeStart..<normalizedText.endIndex) {
                // Append text before the match
                let beforeRange = currentIndex..<text.index(currentIndex, offsetBy: range.lowerBound.utf16Offset(in: normalizedText) - searchRangeStart.utf16Offset(in: normalizedText))
                result = result + Text(String(text[beforeRange]))
                
                // Find the corresponding original range
                let matchRange = text.index(currentIndex, offsetBy: range.lowerBound.utf16Offset(in: normalizedText) - searchRangeStart.utf16Offset(in: normalizedText))..<text.index(currentIndex, offsetBy: range.upperBound.utf16Offset(in: normalizedText) - searchRangeStart.utf16Offset(in: normalizedText))
                result = result + Text(String(text[matchRange])).bold()
                
                // Update currentIndex to the end of the current match
                currentIndex = matchRange.upperBound
                searchRangeStart = range.upperBound
            }
            
            // Append any remaining text after the last match
            result = result + Text(String(text[currentIndex..<text.endIndex]))
            
            return result
        }
    
    static func highlightEntireVerse(_ verse: String) -> Text {
        return Text(verse).background(Color.yellow) as! Text
        }
}
