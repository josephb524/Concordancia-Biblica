//
//  BibleData.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import Foundation

class BibleData: ObservableObject {
    static let shared = BibleData()
    
    @Published var bible: Bible?
    @Published var allVerses: [Verse] = []
    @Published var favorites: [UUID] = []

    private init() {
        loadJSON()
        loadFavorites()
    }

    func loadJSON() {
        if let url = Bundle.main.url(forResource: "bible_rvr1960", withExtension: "json") {
            do {
                let data = try Data(contentsOf: url)
                let decoder = JSONDecoder()
                let decodedData = try decoder.decode(Bible.self, from: data)
                DispatchQueue.main.async {
                    self.bible = decodedData
                    self.collectAllVerses()
                }
            } catch {
                print("Error loading JSON: \(error)")
            }
        }
    }

    private func collectAllVerses() {
        guard let bible = bible else { return }
        for book in bible.books {
            for chapter in book.chapters {
                let sortedVerses = chapter.verses.sorted { $0.key < $1.key }
                for verse in sortedVerses {
                    allVerses.append(verse.value)
                }
            }
        }
    }

    func filteredVerses(for searchText: String, selectedTab: Int) -> [VerseDetail] {
        var versesToSearch: [Verse] = []

        switch selectedTab {
        case 1:
            versesToSearch = allVerses.filter { verse in
                bible?.books.contains(where: { $0.testament == .old && $0.chapters.contains(where: { $0.verses.values.contains(where: { $0.id == verse.id }) }) }) ?? false
            }
        case 2:
            versesToSearch = allVerses.filter { verse in
                bible?.books.contains(where: { $0.testament == .new && $0.chapters.contains(where: { $0.verses.values.contains(where: { $0.id == verse.id }) }) }) ?? false
            }
        default:
            versesToSearch = allVerses
        }

        return versesToSearch.compactMap { verse in
            if verse.text.localizedCaseInsensitiveContains(searchText) {
                if let book = bible?.books.first(where: { $0.chapters.contains(where: { $0.verses.values.contains(where: { $0.id == verse.id }) }) }),
                   let chapter = book.chapters.first(where: { $0.verses.values.contains(where: { $0.id == verse.id }) }),
                   let verseNumber = chapter.verses.first(where: { $0.value.id == verse.id })?.key,
                   let verseNumberInt = Int(verseNumber) {
                    return VerseDetail(bookName: book.name, chapterNumber: chapter.chapter, verseNumber: verseNumberInt, verseText: verse.text)
                }
            }
            return nil
        }
    }
    
    func getVerseTitle(verse: UUID) -> String {
        if let verseDetail = getVerseDetail(for: verse) {
            return "\(verseDetail.bookName.capitalized) \(verseDetail.chapterNumber):\(verseDetail.verseNumber)"
        }
        return ""
    }

    func getVerseDetail(for verseId: UUID) -> VerseDetail? {
        for book in bible?.books ?? [] {
            for chapter in book.chapters {
                if let verseNumber = chapter.verses.keys.first(where: { chapter.verses[$0]?.id == verseId }) {
                    if let verseNumberInt = Int(verseNumber) {
                        let verseDetail = VerseDetail(id: verseId, bookName: book.name, chapterNumber: chapter.chapter, verseNumber: verseNumberInt, verseText: chapter.verses[verseNumber]?.text ?? "")
                        return verseDetail
                    }
                }
            }
        }
        return nil
    }

    func addToFavorites(verseId: UUID) {
        if !favorites.contains(verseId) {
            favorites.append(verseId)
            saveFavorites()
        }
    }

    func removeFromFavorites(verseId: UUID) {
        if let index = favorites.firstIndex(of: verseId) {
            favorites.remove(at: index)
            saveFavorites()
        }
    }

    func isFavorite(verseId: UUID) -> Bool {
        return favorites.contains(verseId)
    }

    func saveFavorites() {
        if let encoded = try? JSONEncoder().encode(favorites) {
            UserDefaults.standard.set(encoded, forKey: "favorites")
        }
    }

    func loadFavorites() {
        if let savedFavorites = UserDefaults.standard.object(forKey: "favorites") as? Data {
            if let loadedFavorites = try? JSONDecoder().decode([UUID].self, from: savedFavorites) {
                self.favorites = loadedFavorites
            }
        }
    }
}

