//
//  SearchBar.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct SearchView: View {
    //@EnvironmentObject var bibleData: BibleData
    
    let bible = Bundle.main.decode("bible_rvr1960.json")
    
    
    @State private var searchText = ""
    @State private var selectedTab = 0
    @State private var searchActivated = false
    
    func bibleSearch(for searchText: String, selectedTab: Int) -> [VerseDetail] {
        // Step 1: Filter the books according to selectedTab
        let booksToSearch: [Bible.Book]
        switch selectedTab {
        case 1: // Old Testament
            booksToSearch = bible.books.filter { $0.testament == .old }
        case 2: // New Testament
            booksToSearch = bible.books.filter { $0.testament == .new }
        default: // Whole Bible
            booksToSearch = bible.books
        }

        // Step 2: Collect all verses from the selected books
        let versesToSearch = booksToSearch.flatMap { book in
            book.chapters.flatMap { chapter in
                chapter.verses.compactMap { (verseNumber, verse) -> VerseDetail? in
                    // Step 3: Filter verses that contain the searchText
                    if verse.text.localizedCaseInsensitiveContains(searchText) {
                        if let verseNumberInt = Int(verseNumber) {
                            return VerseDetail(
                                bookName: book.name,
                                chapterNumber: chapter.chapter,
                                verseNumber: verseNumberInt,
                                verseText: verse.text
                            )
                        }
                    }
                    return nil
                }
            }
        }

        return versesToSearch
    }

//    var filteredVerses: [VerseDetail] {
//        let trimmedSearchText = searchText.trimmingCharacters(in: .whitespaces).normalized()
//        guard searchActivated, !trimmedSearchText.isEmpty else { return [] }
//
//        let selectedBooks: Bible
//        switch selectedTab {
//        case 1:
//                selectedBooks = oldTestament
//        case 2:
//                selectedBooks = newTestament
//        default:
//                selectedBooks = bible
//        }
//
//        var verseDetails: [VerseDetail] = []
//
////        for book in selectedBooks {
////            for chapter in book.chapters {
////                for (verseNumber, verse) in chapter.verses.sorted(by: { $0.key < $1.key }) {
////                    if verse.text.normalized().contains(trimmedSearchText) {
////                        if let verseNumberInt = Int(verseNumber) {
////                            let verseDetail = VerseDetail(id: verse.id, bookName: book.name, chapterNumber: chapter.chapter, verseNumber: verseNumberInt, verseText: verse.text)
////                            verseDetails.append(verseDetail)
////                        }
////                    }
////                }
////            }
////        }
//
//        return verseDetails
//    }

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
                
                var searchResult = bibleSearch(for: searchText, selectedTab: selectedTab)
                
                List(searchResult) { verse in
                    NavigationLink {
                        VerseDetailView(verseDetails: verse, searchText: searchText)
                    } label: {
                        VStack(alignment: .leading) {
                            Text("\(verse.bookName.capitalized) \(verse.chapterNumber):\(verse.verseNumber)")
                                .font(.headline)
                            Text(verse.verseText)
                        }
                    }
                }
            }
            .navigationTitle("Concordancia")
            
        }
    }
}


