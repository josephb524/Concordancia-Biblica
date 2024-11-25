//
//  SearchBar.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct SearchView: View {
    //@EnvironmentObject var bibleData: BibleData
    
    let bible: Bible = Bundle.main.decode("bible_rvr1960.json")
    
    //    var searchResult: [VerseDetail] {
    //        if searchActivated && !searchText.isEmpty {
    //            return bibleSearch(for: searchText, selectedTab: selectedTab)
    //        } else {
    //            return []
    //        }
    //    }
    
    @State private var searchText = ""
    @State private var lastSearchText: String = ""
    @State private var selectedTab = 0
    @State private var searchResult: [VerseDetail] = []
    @State private var searchActivated = false
    @FocusState private var isSearchFieldFocused: Bool
    
    func bibleSearch(for searchText: String, selectedTab: Int) -> [VerseDetail] {
        // Step 1: Filter the books according to selectedTab
        let booksToSearch: [Book]
        switch selectedTab {
            case 1: // Old Testament
                booksToSearch = bible.books.filter { $0.testament == .old }
            case 2: // New Testament
                booksToSearch = bible.books.filter { $0.testament == .new }
            default: // Whole Bible
                booksToSearch = bible.books
        }
        
        let normalizedSearchText = searchText.normalized()
        
        // Step 2: Collect all verses from the selected books
        let versesToSearch = booksToSearch.flatMap { book in
            book.chapters.flatMap { chapter in
                chapter.verses.compactMap { verse -> VerseDetail? in
                    let normalizedVerseText = verse.text.normalized()
                    
                    if normalizedVerseText.contains(normalizedSearchText) {
                        return VerseDetail(
                            id: verse.id,
                            bookName: book.name,
                            chapterNumber: chapter.chapter,
                            verseNumber: verse.verseNumber,
                            verseText: verse.text
                        )
                    }
                    return nil
                }
            }
        }
        
        return versesToSearch
    }
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(
                    text: $searchText,
                    onCommit: {
                        // Perform search when the user taps the search button
                        searchResult = bibleSearch(for: searchText, selectedTab: selectedTab)
                        lastSearchText = searchText
                        // Dismiss the keyboard
                        isSearchFieldFocused = false
                    },
                    onClear: {
                        // Clear search results when the search bar is cleared
                        //                        searchText = ""
                        //                        searchResult = []
                        //                        searchActivated = false
                    }
                )
                .padding(.horizontal)
                .focused($isSearchFieldFocused)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") {
                            isSearchFieldFocused = false
                        }
                    }
                }
                
                Picker("", selection: $selectedTab) {
                    Text("Biblia").tag(0)
                    Text("AT").tag(1)
                    Text("NT").tag(2)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()
                
                //if !searchResult.isEmpty  {
                List {
                    ForEach(searchResult) { verseDetail in
                        NavigationLink {
                            VerseDetailView(verseDetails: verseDetail, searchText: lastSearchText, bible: bible)
                        } label: {
                            VStack(alignment: .leading) {
                                Text("\(verseDetail.bookName.capitalized) \(verseDetail.chapterNumber):\(verseDetail.verseNumber)")
                                    .font(.headline)
                                Text(verseDetail.verseText)
                            }
                        }
                    }
                }
                
                //                } else {
                //
                //                    Image(systemName: "magnifyingglass")
                //                        .font(.title)
                //                        .foregroundColor(.secondary)
                //                }
            }
            .navigationTitle("Concordancia")
        }
    }
}

//create a preview
#Preview {
    Text("Hello, World!")
}
