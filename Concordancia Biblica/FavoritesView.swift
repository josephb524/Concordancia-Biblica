//
//  FavoritesView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//
//refactore
import SwiftUI

struct FavoritesView: View {
    //@EnvironmentObject var bibleData: BibleData

    var body: some View {
        NavigationView {
            VStack {
//                List {
//                    ForEach(bibleData.favorites, id: \.self) { favoriteId in
//                        if let favorite = bibleData.getVerseDetail(for: favoriteId) {
//                            NavigationLink(destination: VerseDetailView(verse: Verse(id: favorite.id, text: favorite.verseText), searchText: "")) {
//                                VStack(alignment: .leading) {
//                                    Text("\(favorite.bookName.capitalized) \(favorite.chapterNumber):\(favorite.verseNumber)")
//                                        .font(.headline)
//                                    Text(favorite.verseText)                                                                    .font(.body)
//
//                                }
//                            }
//                        }
//                    }
//                    .onDelete(perform: delete)
//                }
            }
            .navigationTitle("Favorites")
            .navigationBarItems(trailing: EditButton())
        }
    }

//    private func delete(at offsets: IndexSet) {
//        bibleData.favorites.remove(atOffsets: offsets)
//        bibleData.saveFavorites()
//    }
}
