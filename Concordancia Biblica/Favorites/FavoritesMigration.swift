//
//  FavoritesMigration.swift
//  Concordancia Biblica
//
//  Carries favourites forward from the original UUID-keyed format.
//
//  Delete this file once no installed build still writes `favoriteVerses`
//  (roughly three releases after the SQLite cutover ships).
//

import Foundation

@MainActor
enum FavoritesMigration {
    private enum Keys {
        static let legacy = "favoriteVerses"
        static let completed = "favorites.migratedToV2"
    }

    /// The old record. Kept private and deliberately lenient: every field
    /// except the location is optional, because the only thing we need is
    /// enough to identify the verse.
    private struct LegacyFavorite: Decodable {
        let bookName: String
        let chapterNumber: Int
        let verseNumber: Int
    }

    /// Rebuilds favourites from the legacy blob, if it hasn't been done.
    ///
    /// The legacy records already carry `bookName`, `chapterNumber` and
    /// `verseNumber`, so IDs can be re-derived without ever touching the old
    /// random UUIDs. The legacy key is never deleted — it stays as a backup.
    static func runIfNeeded(books: BookIndex,
                            store: FavoritesStore,
                            defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: Keys.completed) else { return }
        guard let data = defaults.data(forKey: Keys.legacy) else {
            defaults.set(true, forKey: Keys.completed)
            return
        }

        let records = (try? JSONDecoder().decode([LegacyFavorite].self, from: data)) ?? []
        var migrated: [Favorite] = []
        var unresolved = 0

        // Preserve the original order; the old format had no timestamps, so
        // date them in sequence ending "now" to keep relative recency.
        let now = Date()
        for (offset, record) in records.enumerated() {
            guard let book = books.book(matchingName: record.bookName),
                  record.chapterNumber > 0, record.chapterNumber <= book.chapterCount,
                  record.verseNumber > 0
            else {
                unresolved += 1
                continue
            }
            let id = VerseID(book: book.id,
                             chapter: record.chapterNumber,
                             verse: record.verseNumber)
            guard let slug = id.slug(using: books) else {
                unresolved += 1
                continue
            }
            migrated.append(Favorite(
                slug: slug,
                addedAt: now.addingTimeInterval(Double(offset - records.count))))
        }

        store.merge(migrated)

        // Written last, so an interrupted run simply repeats next launch
        // instead of half-migrating.
        defaults.set(true, forKey: Keys.completed)

        #if DEBUG
        print("[favorites] migrated \(migrated.count)/\(records.count) "
              + "legacy favourites, \(unresolved) unresolved")
        #endif
    }
}
