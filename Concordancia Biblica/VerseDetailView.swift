//
//  VerseDetailView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct VerseDetailView: View {
    let verseDetails: VerseDetail
    let searchText: String
    @State private var isFavorite: Bool = false
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        VStack {
            
            HStack {
                Spacer()
                Button(action: toggleFavorite) {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundColor(Color.yellow)
                        .font(.largeTitle)
                        .padding()
    //                    .background(isFavorite ? Color.yellow : Color.white)
    //                    .foregroundColor(.white)
    //                    .clipShape(Circle())
                }
            }
            
            //ScrollView {
                VStack(alignment: .leading) {
                    HighlightHelper.highlightSearchTerm(in: verseDetails.text, searchTerm: searchText)
                        .padding()
                }
            //}
            
            Spacer()
            
            HStack {
                Button(action: {
                    // Implement previous verse navigation
                }) {
                    Image(systemName: "arrow.left")
                        .padding()
                        .background(Color.gray)
                        .foregroundColor(.white)
                        .clipShape(Circle())
                }
                
                Spacer()
                
                Button(action: {
                    // Implement next verse navigation
                }) {
                    Image(systemName: "arrow.right")
                        .padding()
                        .background(Color.gray)
                        .foregroundColor(.white)
                        .clipShape(Circle())
                }
            }
            .padding()
            
            Spacer()
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarItems(leading: Button(action: {
            presentationMode.wrappedValue.dismiss()
        }) {
            Image(systemName: "arrow.left")
                .foregroundColor(.black)
        },trailing: HStack {
            NavigationLink(
                destination: getChapterView(),
                label: {
                    Image(systemName: "book.fill")
//                        .padding()
//                        .background(Color.green)
//                        .foregroundColor(.white)
//                        .clipShape(Circle())
                }
            )
            
            Button(action: {
                shareVerse()
            }) {
                Image(systemName: "square.and.arrow.up")
//                    .padding()
//                    .background(Color.blue)
//                    .foregroundColor(.white)
//                    .clipShape(Circle())
            }
        })
        .navigationTitle(BibleData.shared.getVerseTitle(verse: verseDetails.id))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: checkIfFavorite)
    }
    
    private func toggleFavorite() {
        if isFavorite {
            BibleData.shared.removeFromFavorites(verseId: verseDetails.id)
        } else {
            BibleData.shared.addToFavorites(verseId: verseDetails.id)
        }
        isFavorite.toggle()
    }
    
    private func checkIfFavorite() {
        isFavorite = BibleData.shared.isFavorite(verseId: verseDetails.id)
    }
    
    private func shareVerse() {
        // Implement share functionality
    }
    
    private func getChapter(for verseId: UUID) -> (bookName: String, chapterNumber: Int, verses: [(key: String, value: Verse)])? {
        for book in BibleData.shared.bible?.books ?? [] {
            for chapter in book.chapters {
                if chapter.verses.values.contains(where: { $0.id == verseId }) {
                    let sortedVerses = chapter.verses.sorted { Int($0.key)! < Int($1.key)! }
                    return (book.name, chapter.chapter, sortedVerses)
                }
            }
        }
        return nil
    }
    
    private func getChapterView() -> some View {
        if let chapter = getChapter(for: verse.id) {
            return AnyView(ChapterView(
                bookName: chapter.bookName,
                chapterNumber: chapter.chapterNumber,
                verses: chapter.verses,
                highlightedVerseId: verse.id
            ))
        } else {
            return AnyView(Text("Chapter not found"))
        }
    }
}
