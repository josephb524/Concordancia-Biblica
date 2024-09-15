//
//  ChapterView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct ChapterView: View {
    let bookName: String
    let chapterNumber: Int
    let verses: [(key: String, value: Verse)]
    let highlightedVerseId: UUID
    
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        VStack {
            List(0..<verses.count, id: \.self) { index in
                VStack(alignment: .leading) {
                    let verse = verses[index].value
                    if verse.id == highlightedVerseId {
                        Text("\(verses[index].key). \(verse.text)")
                            .background(Color.yellow)
                            .cornerRadius(8)
                    } else {
                        Text("\(verses[index].key). \(verse.text)")
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarItems(leading: Button(action: {
            presentationMode.wrappedValue.dismiss()
        }) {
            Image(systemName: "arrow.left")
                .foregroundColor(.black)
        })
        .navigationTitle("\(bookName.capitalized) \(chapterNumber)")
        .navigationBarTitleDisplayMode(.inline)
    }
}
