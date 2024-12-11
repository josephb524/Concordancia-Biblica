//
//  ChapterView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct ChapterView: View {
    let chapter: Book.Chapter
    let bookName: String
    //    let chapterNumber: Int
    //let verses: String
    let highlightedVerseId: String
    // Computed property to get the sorted verse numbers
    //    var sortedVerseNumbers: [String] {
    //        chapter.verses.keys.sorted { Int($0)! < Int($1)! }
    //    }
    
    
    @Environment(\.presentationMode) var presentationMode
    
    
    var body: some View {
        NavigationStack {
            VStack {
                List {
                    ForEach(chapter.verses) { verse in
                        VStack(alignment: .leading) {
                            Text("\(String(verse.verseNumber)). \(verse.text)")
                                .background(verse.id == highlightedVerseId ? Color.yellow : Color.clear)
                                .foregroundStyle(verse.id == highlightedVerseId ? .black : .primary)
                                .cornerRadius(8)
                        }
                        
                    }
                }
            }
            .toolbarBackground(Colors.shared.navigationBarGradient, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
            .navigationBarItems(leading: Button(action: {
                presentationMode.wrappedValue.dismiss()
            }) {
                Image(systemName: "arrow.left")
                    .foregroundColor(Color.primary)
            })
            .navigationTitle("\(bookName.capitalized) \(chapter.chapter)")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

