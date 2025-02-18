//
//  VerseDetailView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI
import Social       // For SLComposeViewController (Twitter/X and Facebook)
import MessageUI    // For MFMessageComposeViewController (SMS)

struct VerseDetailView: View {
    @EnvironmentObject var favoritesManager: FavoritesManager
    
    let searchText: String
    let searchResults: [VerseDetail]
    let bible: Bible
    @State private var index: Int
    @State private var isFavorite: Bool = false
    @State private var showActionSheet = false
    
    var verseDetails: VerseDetail {
        searchResults[index]
    }
    
    init(searchText: String, searchResults: [VerseDetail], index: Int, bible: Bible) {
        self.searchText = searchText
        self.bible = bible
        self.searchResults = searchResults
        _index = State(initialValue: index)
    }
    
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        NavigationStack {
            ZStack {
                VStack {
                    HStack {
                        Spacer()
                        Button(action: toggleFavorite) {
                            Image(systemName: isFavorite ? "star.fill" : "star")
                                .foregroundColor(Color.yellow)
                                .font(.largeTitle)
                                .padding()
                        }
                    }
                    
                    VStack(alignment: .leading) {
                        HighlightHelper.highlightSearchTerm(in: verseDetails.verseText, searchTerm: searchText)
                            .padding(.horizontal, 10)
                            .onTapGesture {
                                showActionSheet = true
                            }
                            .transition(.move(edge: .bottom))
                    }
                    
                    Spacer()
                    
                    HStack {
                        Button(action: previousVerse) {
                            Image(systemName: "arrow.left")
                                .padding()
                                .foregroundColor(Color.primary)
                                .background(Circle().stroke(Color.gray, lineWidth: 2))
                                .clipShape(Circle())
                                .opacity(index == 0 ? 0.2 : 1.0)
                            
                        }
                        .disabled(index == 0)
                        
                        Spacer()
                        
                        Button(action: nextVerse) {
                            Image(systemName: "arrow.right")
                                .padding()
                                .foregroundColor(Color.primary)
                                .background(Circle().stroke(Color.gray, lineWidth: 2))
                                .clipShape(Circle())
                                .opacity(index >= searchResults.count - 1 ? 0.2 : 1.0)
                        }
                        .disabled(index >= searchResults.count - 1)
                    }
                    .padding()
                    
                    Spacer()
                }
                .navigationBarItems(leading: backButton, trailing: navigationButtons)
                .navigationBarBackButtonHidden(true)
                .toolbarBackground(Colors.shared.navigationBarGradient, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .navigationTitle("\(verseDetails.bookName) \(verseDetails.chapterNumber):\(verseDetails.verseNumber)")
                .navigationBarTitleDisplayMode(.inline)
                .onAppear(perform: checkIfFavorite)
                .onChange(of: index) { _ in
                    checkIfFavorite()
                }.actionSheet(isPresented: $showActionSheet) {
                    ActionSheet(
                        title: Text("Opciones"),
                        message: Text(""),
                        buttons: [
                            .default(Text("Copiar")) {
                                UIPasteboard.general.string = shareVerse()
                            },
                            .default(Text("Twitter")) {
                                // Attempt to use SLComposeViewController for Twitter (now “X”)
                                if let composeVC = SLComposeViewController(forServiceType: SLServiceTypeTwitter) {
                                    composeVC.setInitialText(shareVerse())
                                    if let rootVC = UIApplication.shared.windows.first?.rootViewController {
                                        rootVC.present(composeVC, animated: true, completion: nil)
                                    }
                                }
                                // If that fails, try opening Twitter via its URL scheme.
                                else if let urlEncodedText = shareVerse().addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                                        let url = URL(string: "twitter://post?message=\(urlEncodedText)"),
                                        UIApplication.shared.canOpenURL(url) {
                                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                                }
                            },
                            .default(Text("Favorito")) {
                                toggleFavorite()
                            },
                            .destructive(Text("Cancelar"))
                        ]
                    )
                }
            }
        }
    }
    
    private func shareVerse() -> String {
        "\(verseDetails.bookName) \(verseDetails.chapterNumber):\(verseDetails.verseNumber)\n\(verseDetails.verseText)"
    }
    
    private var backButton: some View {
        Button(action: {
            presentationMode.wrappedValue.dismiss()
        }) {
            Image(systemName: "arrow.left")
                .foregroundColor(Color.primary)
        }
    }
    
    private var navigationButtons: some View {
        HStack {
            NavigationLink {
                ChapterView(
                    chapter: getChapter(bookName: verseDetails.bookName, chapterNumber: verseDetails.chapterNumber),
                    bookName: verseDetails.bookName,
                    highlightedVerseId: verseDetails.id
                )
            } label: {
                Image(systemName: "book.pages")
                    .foregroundStyle(Color.primary)
            }
            
            Button(action: shareVerse) {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(Color.primary)
            }
        }
    }
    
    private func toggleFavorite() {
        if isFavorite {
            favoritesManager.removeFromFavorites(verseId: verseDetails.id)
        } else {
            favoritesManager.addToFavorites(verseDetail: verseDetails)
        }
        isFavorite.toggle()
    }
    
    private func checkIfFavorite() {
        isFavorite = favoritesManager.isFavorite(verseId: verseDetails.id)
    }
    
    private func shareVerse() {
        showActionSheet = true
    }
    
    private func getChapter(bookName: String, chapterNumber: Int) -> Book.Chapter {
        for book in bible.books {
            if book.name == bookName {
                for chapter in book.chapters {
                    if chapter.chapter == chapterNumber {
                        return chapter
                    }
                }
            }
        }
        return Book.Chapter(chapter: 0, verses: [])
    }
    
    private func previousVerse() {
        if index > 0 {
            index -= 1
        }
    }
    
    private func nextVerse() {
        if index < searchResults.count - 1 {
            index += 1
        }
    }
}

#Preview {
    
    let favoritesManager = FavoritesManager()
    let bible: Bible = Bundle.main.decode("bible_rvr1960.json")
    let verseDetails = [VerseDetail(id: bible.books[0].chapters[0].verses[0].id, bookName: bible.books[0].name, chapterNumber: 1, verseNumber: 1, verseText: String(bible.books[0].chapters[0].verses[0].text)), VerseDetail(id: bible.books[0].chapters[0].verses[1].id, bookName: bible.books[0].name, chapterNumber: 1, verseNumber: 2, verseText: String(bible.books[0].chapters[0].verses[1].text))]
    
    VerseDetailView(searchText: "", searchResults: verseDetails, index: 0, bible: bible)
        .environmentObject(favoritesManager)
    
}



