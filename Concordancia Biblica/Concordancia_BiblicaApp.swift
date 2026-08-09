//
//  Concordancia_BiblicaApp.swift
//  Concordancia Biblica
//

import SwiftUI

@main
struct Concordancia_BiblicaApp: App {
    /// Opening the database is a memory-mapped `sqlite3_open` — about a
    /// millisecond — so it happens here and there is no loading state
    /// anywhere in the UI.
    private let database: Result<BibleDatabase, Error>

    @State private var settings = AppSettings()
    @State private var router = AppRouter()
    @State private var favorites: FavoritesStore?

    init() {
        database = Result { try BibleDatabase.bundled() }
    }

    var body: some Scene {
        WindowGroup {
            switch database {
            case let .success(database):
                loaded(database)
            case let .failure(error):
                // Previously any data problem was a `fatalError` at launch.
                DatabaseUnavailableView(error: error)
            }
        }
    }

    @ViewBuilder
    private func loaded(_ database: BibleDatabase) -> some View {
        // `favorites` needs the book index, which only exists once the
        // database has opened, so it is created on first appearance.
        if let favorites {
            ContentView(database: database)
                .environment(settings)
                .environment(favorites)
                .environment(router)
        } else {
            Color(.systemBackground)
                .task { favorites = FavoritesStore(books: database.books) }
        }
    }
}

private struct DatabaseUnavailableView: View {
    let error: Error

    var body: some View {
        ContentUnavailableView {
            Label("No se pudo abrir la Biblia", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Vuelve a instalar la aplicación. Si el problema continúa, "
                 + "escríbenos.\n\n\(error.localizedDescription)")
        }
    }
}
