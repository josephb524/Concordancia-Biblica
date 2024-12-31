//
//  SearchBar.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct SearchView: View {
    let bible: Bible
    @AppStorage("isDarkMode") private var isDarkMode = false
    @State private var lastSearchText: String = ""
    @State private var searchText: String = ""
    @State private var selectedTab = 0
    @State private var searchResult: [VerseDetail] = []
    @FocusState private var isSearchFieldFocused: Bool
    
    func bibleSearch(for searchText: String, selectedTab: Int) -> [VerseDetail] {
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
        
        let versesResult = booksToSearch.flatMap { book in
            book.chapters.flatMap { chapter in
                chapter.verses.compactMap { verse -> VerseDetail? in
                    if verse.text.normalized().contains(normalizedSearchText) {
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
                        searchResult = bibleSearch(for: searchText, selectedTab: selectedTab)
                        lastSearchText = searchText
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
                .pickerStyle(.segmented)
                .padding()
                
                VStack {
                    if lastSearchText == "" {
                        Color(white: isDarkMode ? 0.08 : 0.93)
                        Spacer()
                    } else if lastSearchText != "" && searchResult.isEmpty {
                        Spacer()
                        ZStack {
                            Color(white: isDarkMode ? 0.08 : 0.93)
                            VStack {
                                Image(systemName: "magnifyingglass")
                                    .font(.largeTitle)
                                    .foregroundColor(.secondary)
                                Text("No hay resultados")
                            }
                        }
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
                                            .lineLimit(2)
                                            .truncationMode(.tail)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Concordancia")
            .toolbarBackground(Colors.shared.navigationBarGradient, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationBarBackButtonHidden()
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}

//create a preview
#Preview {
    let bible: Bible = Bundle.main.decode("bible_rvr1960.json")
    
    SearchView(bible: bible)
        .preferredColorScheme(.dark)
}
