//
//  AppRouter.swift
//  Concordancia Biblica
//
//  Cross-tab navigation, driven by deep links.
//
//  Stable verse slugs make this possible at all: the app previously keyed
//  verses by random UUID, so nothing outside the app could name one.
//

import SwiftUI

@MainActor
@Observable
final class AppRouter {
    enum Tab: Hashable {
        case browse, search, favorites, settings

        #if DEBUG
        init?(name: String) {
            switch name {
            case "browse": self = .browse
            case "search": self = .search
            case "favorites": self = .favorites
            case "settings": self = .settings
            default: return nil
            }
        }
        #endif
    }

    /// Buscar is the first tab, so it's also where the app opens.
    var selectedTab: Tab = .search

    /// Set by a deep link; consumed by `BibleBrowserView`.
    var pendingRoute: Route?
    /// Set by a deep link; consumed by `SearchView`.
    var pendingSearch: String?

    #if DEBUG
    /// Applies `-seedSearch <term>`, `-seedVerse <slug>`,
    /// `-seedVerseDetail <slug>` and `-seedTab <name>` launch arguments.
    ///
    /// Lets the simulator be driven to a given screen for screenshots and
    /// smoke checks without needing UI-automation permissions. Arguments
    /// beginning with `-` land in `UserDefaults` automatically.
    func applyLaunchSeeds(books: BookIndex, database: BibleDatabase) async {
        let defaults = UserDefaults.standard

        if let name = defaults.string(forKey: "seedTab"),
           let tab = Tab(name: name) {
            selectedTab = tab
        }

        // `-seedDetailQuery <term> [-seedDetailIndex <n>]` opens the verse
        // detail backed by a real search, so the pager, the match highlight and
        // the context section can all be seen. A single-verse target can't
        // exercise any of them.
        if let term = defaults.string(forKey: "seedDetailQuery"), !term.isEmpty {
            let position = max(0, defaults.integer(forKey: "seedDetailIndex"))
            let query = SearchQuery(text: term)
            if let hits = try? await database.search(query, limit: 100),
               let total = try? await database.matchCount(query),
               !hits.isEmpty {
                pendingRoute = .verse(VerseTarget(ids: hits.map(\.id),
                                                  index: position,
                                                  searchText: term,
                                                  total: total))
                selectedTab = .browse
            }
            return
        }

        if let term = defaults.string(forKey: "seedSearch"), !term.isEmpty {
            pendingSearch = term
            selectedTab = .search
        } else if let slug = defaults.string(forKey: "seedVerseDetail"),
                  let id = VerseID(slug: slug, books: books) {
            pendingRoute = .verse(VerseTarget(single: id))
            selectedTab = .browse
        } else if let slug = defaults.string(forKey: "seedVerse"),
                  let id = VerseID(slug: slug, books: books) {
            pendingRoute = .chapter(ChapterTarget(bookID: id.book,
                                                  chapter: id.chapter,
                                                  highlight: id))
            selectedTab = .browse
        }
    }
    #endif

    /// Handles `concordancia://` URLs.
    ///
    ///   concordancia://verse/jn.3.16
    ///   concordancia://chapter/jn.3
    ///   concordancia://search?q=amor
    func open(_ url: URL, books: BookIndex) {
        guard url.scheme == "concordancia" else { return }
        let path = url.path.split(separator: "/").map(String.init)

        switch url.host {
        case "verse":
            guard let slug = path.first,
                  let id = VerseID(slug: slug, books: books) else { return }
            pendingRoute = .chapter(ChapterTarget(bookID: id.book,
                                                  chapter: id.chapter,
                                                  highlight: id))
            selectedTab = .browse

        case "chapter":
            // "jn.3" — a book slug and a chapter.
            guard let target = path.first else { return }
            let parts = target.split(separator: ".")
            guard parts.count == 2,
                  let book = books.book(slug: String(parts[0])),
                  let chapter = Int(parts[1]),
                  (1...book.chapterCount).contains(chapter) else { return }
            pendingRoute = .chapter(ChapterTarget(bookID: book.id, chapter: chapter))
            selectedTab = .browse

        case "search":
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "q" }?.value
            guard let query, !query.isEmpty else { return }
            pendingSearch = query
            selectedTab = .search

        default:
            break
        }
    }
}
