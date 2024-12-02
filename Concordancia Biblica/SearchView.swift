//
//  SearchBar.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct SearchView: View {
    
    let bible: Bible
    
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
        let versesResult = booksToSearch.flatMap { book in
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
        
        return versesResult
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
                    }
                )
                .padding(.horizontal)
                .focused($isSearchFieldFocused)
                
                
                Picker("", selection: $selectedTab) {
                    Text("Biblia").tag(0)
                    Text("AT").tag(1)
                    Text("NT").tag(2)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()
                
                VStack {
                    if searchResult.isEmpty {
                        //                        Spacer()
                        //                        Image(systemName: "magnifyingglass")
                        //                            .font(.largeTitle)
                        //                            .foregroundColor(.secondary)
                        Spacer()
                        //fix this later
                    } else if lastSearchText != "" && searchResult.count == 0 {
                        Spacer()
                        Image(systemName: "magnifyingglass")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Spacer()
                    } else {
                        List {
                            ForEach(Array(searchResult.enumerated()), id: \.element.id) { index, verseDetail in
                                NavigationLink {
                                    VerseDetailView(
                                        searchText: lastSearchText,
                                        searchResults: searchResult,
                                        index: index,
                                        bible: bible
                                    )
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text("\(verseDetail.bookName.capitalized) \(verseDetail.chapterNumber):\(verseDetail.verseNumber)")
                                            .font(.headline)
                                        Text(verseDetail.verseText)
                                    }
                                }
                            }
                        }
                        .toolbar {
                            ToolbarItem(placement: .keyboard) {
                                Button("Done") {
                                    isSearchFieldFocused = false // Dismiss the keyboard
                                }
                            }
                        }
                    }
                }
                
            }
            .navigationTitle("Concordancia")
            .toolbarBackground(Colors.shared.navigationBarGradient, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
    }
}

//create a preview
#Preview {
    let bible: Bible = Bundle.main.decode("bible_rvr1960.json")
    
    SearchView(bible: bible)
}
