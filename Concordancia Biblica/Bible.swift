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
    
    struct Book: Codable {
        let name: String
        let chapters: [Chapter]
        let testament: Testament
        
//        enum CodingKeys: String, CodingKey {
//            case name, chapters, testament
//        }
        
        struct Chapter: Codable, Identifiable {
            let id: UUID
            let chapter: Int
            let verses: [String: Verse]
            
//            enum CodingKeys: String, CodingKey {
//                case chapter, verses
//            }
            
            struct Verse: Codable, Identifiable {
                let id: UUID
                let text: String
            }
        }
    }
}

struct VerseDetail: Identifiable, Codable {
    var id = UUID()
    let bookName: String
    let chapterNumber: Int
    let verseNumber: Int
    let verseText: String
}

