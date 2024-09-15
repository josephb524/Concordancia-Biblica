//
//  SearchBar.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct SearchView: View {
    @EnvironmentObject var bibleData: BibleData
    @State private var searchText = ""
    @State private var selectedTab = 0
    @State private var searchActivated = false

    var filteredVerses: [VerseDetail] {
        let trimmedSearchText = searchText.trimmingCharacters(in: .whitespaces).normalized()
        guard searchActivated, !trimmedSearchText.isEmpty else { return [] }

        let selectedBooks: [Book]
        switch selectedTab {
        case 1:
            selectedBooks = bibleData.bible?.books.filter { $0.testament == .old } ?? []
        case 2:
            selectedBooks = bibleData.bible?.books.filter { $0.testament == .new } ?? []
        default:
            selectedBooks = bibleData.bible?.books ?? []
        }

        var verseDetails: [VerseDetail] = []

        for book in selectedBooks {
            for chapter in book.chapters {
                for (verseNumber, verse) in chapter.verses.sorted(by: { $0.key < $1.key }) {
                    if verse.text.normalized().contains(trimmedSearchText) {
                        if let verseNumberInt = Int(verseNumber) {
                            let verseDetail = VerseDetail(id: verse.id, bookName: book.name, chapterNumber: chapter.chapter, verseNumber: verseNumberInt, verseText: verse.text)
                            verseDetails.append(verseDetail)
                        }
                    }
                }
            }
        }

        return verseDetails
    }

    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText, onCommit: {
                    searchActivated = true
                }, onClear: {
                    searchActivated = false
                })
                .padding(.horizontal)
                Picker("", selection: $selectedTab) {
                    Text("Biblia").tag(0)
                    Text("AT").tag(1)
                    Text("NT").tag(2)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()

                List(filteredVerses) { verseDetail in
                    NavigationLink(destination: VerseDetailView(verse: Verse(id: verseDetail.id, text: verseDetail.verseText), searchText: searchText)) {
                        VStack(alignment: .leading) {
                            Text("\(verseDetail.bookName.capitalized) \(verseDetail.chapterNumber):\(verseDetail.verseNumber)")
                                .font(.headline)
                            Text(verseDetail.verseText)
                        }
                    }
                }
            }
            .navigationTitle("Concordancia")
            
        }
    }
}


