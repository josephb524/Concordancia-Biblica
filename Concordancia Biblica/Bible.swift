//
//  Bible.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import Foundation

enum Testament: String, Codable {
    case old = "OT"
    case new = "NT"
}

struct Bible: Codable {
    let books: [Book]
}

struct Book: Codable {
    let name: String
    let testament: Testament
    let chapters: [Chapter]
    
    struct Chapter: Codable {
        let chapter: Int
        let verses: [Verse]
        
        struct Verse: Codable, Identifiable {
            let id: String
            let verseNumber: Int
            let text: String
            
        }
    }
}

struct VerseDetail: Identifiable, Codable, Equatable {
    let id: String
    let bookName: String
    let chapterNumber: Int
    let verseNumber: Int     
    let verseText: String
}

