//
//  ContentView.swift
//  Concordancia Biblica
//

import SwiftUI

struct ContentView: View {
    let database: BibleDatabase

    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router

        TabView(selection: $router.selectedTab) {
            // Search leads: the app is a concordance first, and it's the tab
            // it opens on (see AppRouter.selectedTab).
            SearchView(database: database)
                .tabItem { Label("Buscar", systemImage: "magnifyingglass") }
                .tag(AppRouter.Tab.search)

            BibleBrowserView(database: database)
                .tabItem { Label("Biblia", systemImage: "book") }
                .tag(AppRouter.Tab.browse)

            FavoritesView(database: database)
                .tabItem { Label("Favoritos", systemImage: "star") }
                .tag(AppRouter.Tab.favorites)

            SettingsView()
                .tabItem { Label("Ajustes", systemImage: "gearshape") }
                .tag(AppRouter.Tab.settings)
        }
        .tint(Brand.blue)
        .preferredColorScheme(settings.appearance.colorScheme)
        .onOpenURL { url in
            router.open(url, books: database.books)
        }
        #if DEBUG
        .task { await router.applyLaunchSeeds(books: database.books, database: database) }
        #endif
    }
}
