//
//  BibleData.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

class FavoritesManager: ObservableObject {
    @Published var favoriteVerses: [VerseDetail] = [] {
        didSet {
            saveFavorites()
        }
    }

    init() {
        loadFavorites()
    }

    func addToFavorites(verseDetail: VerseDetail) {
        if !favoriteVerses.contains(where: { $0.id == verseDetail.id }) {
            favoriteVerses.append(verseDetail)
        }
    }

    func removeFromFavorites(verseId: String) {
        if let index = favoriteVerses.firstIndex(where: { $0.id == verseId }) {
            favoriteVerses.remove(at: index)
        }
    }

    func isFavorite(verseId: String) -> Bool {
        return favoriteVerses.contains(where: { $0.id == verseId })
    }

    private func saveFavorites() {
        if let data = try? JSONEncoder().encode(favoriteVerses) {
            UserDefaults.standard.set(data, forKey: "favoriteVerses")
        }
    }

    private func loadFavorites() {
        if let data = UserDefaults.standard.data(forKey: "favoriteVerses"),
           let verses = try? JSONDecoder().decode([VerseDetail].self, from: data) {
            favoriteVerses = verses
        }
    }
}
