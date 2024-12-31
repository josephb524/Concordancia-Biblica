//
//  FavoritesView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct FavoritesView: View {
    
    @EnvironmentObject var favoritesManager: FavoritesManager
    
    let bible: Bible

    var body: some View {
        NavigationView {
            VStack {
                if favoritesManager.favoriteVerses.isEmpty {
                    Text("Aún no hay favoritos.")
                        .foregroundColor(.gray)
                        .padding()
                } else {
                    List {
                        ForEach(favoritesManager.favoriteVerses) { favorite in
                            NavigationLink {
                                VerseDetailView(
                                    searchText: "",
                                    searchResults: favoritesManager.favoriteVerses,
                                    index: favoritesManager.favoriteVerses.firstIndex(where: { $0.id == favorite.id }) ?? 0,
                                    bible: bible
                                )
                            } label: {
                                VStack(alignment: .leading) {
                                    Text("\(favorite.bookName.capitalized) \(favorite.chapterNumber):\(favorite.verseNumber)")
                                        .font(.headline)
                                    Text(favorite.verseText)
                                        .lineLimit(2)
                                        .truncationMode(.tail)
                                        .font(.body)
                                }
                            }
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("Favoritos")
            .toolbarBackground(Colors.shared.navigationBarGradient, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationBarItems(trailing: EditButton())
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            let verseId = favoritesManager.favoriteVerses[index].id
            favoritesManager.removeFromFavorites(verseId: verseId)
        }
    }
}
