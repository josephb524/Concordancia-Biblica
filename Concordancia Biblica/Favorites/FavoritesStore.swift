//
//  FavoritesStore.swift
//  Concordancia Biblica
//
//  Favourites, stored as verse IDs and synced through iCloud.
//

import Foundation
import Observation

/// One saved verse. Only the ID and the date are stored — the text is resolved
/// from the database at display time, so a correction to the corpus is picked
/// up instead of leaving a stale snapshot behind.
struct Favorite: Codable, Hashable, Sendable {
    let slug: String
    let addedAt: Date
}

/// The persisted document. Carries `updatedAt` so two devices can resolve a
/// conflict without a merge algorithm.
private struct FavoritesDocument: Codable {
    var version: Int = 2
    var updatedAt: Date
    var favorites: [Favorite]
}

@MainActor
@Observable
final class FavoritesStore {
    private(set) var favorites: [Favorite] = []

    /// Sort order for the favourites list.
    enum Order: String, CaseIterable, Identifiable {
        case canonical, recent
        var id: String { rawValue }
        var label: String {
            switch self {
            case .canonical: return "Orden bíblico"
            case .recent: return "Recientes"
            }
        }
    }

    var order: Order = .canonical {
        didSet { defaults.set(order.rawValue, forKey: Keys.order) }
    }

    private let books: BookIndex
    private let cloud: NSUbiquitousKeyValueStore?
    private let fileURL: URL
    private let defaults: UserDefaults
    private var slugs: Set<String> = []

    private enum Keys {
        static let document = "favorites.v2"
        static let order = "favorites.order"
    }

    init(books: BookIndex,
         cloud: NSUbiquitousKeyValueStore? = .default,
         defaults: UserDefaults = .standard,
         fileURL: URL? = nil) {
        self.books = books
        self.cloud = cloud
        self.defaults = defaults
        self.fileURL = fileURL
            ?? URL.applicationSupportDirectory.appending(path: "favorites.json")

        order = defaults.string(forKey: Keys.order)
            .flatMap(Order.init(rawValue:)) ?? .canonical

        load()
        FavoritesMigration.runIfNeeded(books: books, store: self, defaults: defaults)
        observeCloudChanges()
        cloud?.synchronize()
    }

    // MARK: - Queries

    func isFavorite(_ id: VerseID) -> Bool {
        guard let slug = id.slug(using: books) else { return false }
        return slugs.contains(slug)
    }

    /// Verse IDs in the currently selected order.
    var orderedIDs: [VerseID] {
        let sorted: [Favorite]
        switch order {
        case .recent:
            sorted = favorites.sorted { $0.addedAt > $1.addedAt }
        case .canonical:
            sorted = favorites.sorted {
                (VerseID(slug: $0.slug, books: books)?.raw ?? 0)
                    < (VerseID(slug: $1.slug, books: books)?.raw ?? 0)
            }
        }
        return sorted.compactMap { VerseID(slug: $0.slug, books: books) }
    }

    var isEmpty: Bool { favorites.isEmpty }

    // MARK: - Mutation

    func add(_ id: VerseID) {
        guard let slug = id.slug(using: books), !slugs.contains(slug) else { return }
        favorites.append(Favorite(slug: slug, addedAt: Date()))
        slugs.insert(slug)
        persist()
    }

    func remove(_ id: VerseID) {
        guard let slug = id.slug(using: books) else { return }
        favorites.removeAll { $0.slug == slug }
        slugs.remove(slug)
        persist()
    }

    func remove(slugs removed: [String]) {
        guard !removed.isEmpty else { return }
        let set = Set(removed)
        favorites.removeAll { set.contains($0.slug) }
        slugs.subtract(set)
        persist()
    }

    @discardableResult
    func toggle(_ id: VerseID) -> Bool {
        if isFavorite(id) {
            remove(id)
            return false
        }
        add(id)
        return true
    }

    /// Used by the migration to seed entries without overwriting newer ones.
    func merge(_ incoming: [Favorite]) {
        var changed = false
        for favorite in incoming where !slugs.contains(favorite.slug) {
            favorites.append(favorite)
            slugs.insert(favorite.slug)
            changed = true
        }
        if changed { persist() }
    }

    // MARK: - Persistence

    private func load() {
        // Prefer whichever copy is newer: the local file or iCloud.
        let local = decode(try? Data(contentsOf: fileURL))
        let remote = decode(cloud?.data(forKey: Keys.document))

        let chosen: FavoritesDocument?
        switch (local, remote) {
        case let (l?, r?): chosen = l.updatedAt >= r.updatedAt ? l : r
        case let (l?, nil): chosen = l
        case let (nil, r?): chosen = r
        case (nil, nil): chosen = nil
        }

        favorites = chosen?.favorites ?? []
        slugs = Set(favorites.map(\.slug))
    }

    private func decode(_ data: Data?) -> FavoritesDocument? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(FavoritesDocument.self, from: data)
    }

    private func persist() {
        let document = FavoritesDocument(updatedAt: Date(), favorites: favorites)
        guard let data = try? JSONEncoder().encode(document) else {
            assertionFailure("no se pudo codificar favoritos")
            return
        }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            assertionFailure("no se pudo guardar favoritos: \(error)")
        }
        cloud?.set(data, forKey: Keys.document)
    }

    // MARK: - iCloud

    private func observeCloudChanges() {
        guard let cloud else { return }
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: cloud,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.adoptCloudChangesIfNewer()
            }
        }
    }

    /// Last-writer-wins on the whole list.
    ///
    /// A field-level merge would resurrect verses the user deleted on another
    /// device, because a deletion is indistinguishable from "not yet added"
    /// without tombstones. Whole-document LWW is predictable and adequate for
    /// a list of favourites.
    private func adoptCloudChangesIfNewer() {
        guard let remote = decode(cloud?.data(forKey: Keys.document)) else { return }
        let localDate = decode(try? Data(contentsOf: fileURL))?.updatedAt ?? .distantPast
        guard remote.updatedAt > localDate else { return }
        favorites = remote.favorites
        slugs = Set(favorites.map(\.slug))
        if let data = try? JSONEncoder().encode(remote) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
