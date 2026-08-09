//
//  FavoritesView.swift
//  Concordancia Biblica
//

import SwiftUI

struct FavoritesView: View {
    let database: BibleDatabase

    @Environment(FavoritesStore.self) private var favorites

    @State private var verses: [Verse] = []
    @State private var filter = ""
    @State private var path = NavigationPath()

    var body: some View {
        @Bindable var favorites = favorites

        NavigationStack(path: $path) {
            screen
                .brandScreen(title: "Favoritos",
                             headerChrome: { filterBar },
                             trailing: { sortMenu })
                .background(Color(.systemGroupedBackground))
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route, database: database)
                }
        }
        .task(id: favorites.favorites) { await reload() }
    }

    @ViewBuilder
    private var screen: some View {
        if favorites.isEmpty {
            ContentUnavailableView {
                Label {
                    Text("Aún no hay favoritos")
                } icon: {
                    Image(systemName: "star")
                        .foregroundStyle(Brand.blue)
                }
            } description: {
                Text("Toca la estrella en un versículo para guardarlo aquí.")
            }
        } else {
            list
        }
    }

    @ViewBuilder
    private var filterBar: some View {
        if !favorites.isEmpty {
            BrandChromeStrip {
                BrandSearchField(text: $filter, prompt: "Filtrar favoritos")
            }
        }
    }

    @ViewBuilder
    private var sortMenu: some View {
        @Bindable var favorites = favorites

        if !favorites.isEmpty {
            Menu {
                Picker("Ordenar", selection: $favorites.order) {
                    ForEach(FavoritesStore.Order.allCases) { order in
                        Text(order.label).tag(order)
                    }
                }
            } label: {
                Label("Ordenar", systemImage: "arrow.up.arrow.down")
            }
        }
    }

    private var filtered: [Verse] {
        guard !filter.isEmpty else { return verses }
        let needle = filter.folding(options: [.diacriticInsensitive, .caseInsensitive],
                                    locale: nil)
        return verses.filter {
            $0.text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                .contains(needle)
                || $0.reference.folding(options: [.diacriticInsensitive, .caseInsensitive],
                                        locale: nil).contains(needle)
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Metric.stackGap) {
                ForEach(Array(filtered.enumerated()), id: \.element.id) { index, verse in
                    NavigationLink(value: Route.verse(
                        VerseTarget(ids: filtered.map(\.id), index: index)
                    )) {
                        VerseRow(verse: verse)
                    }
                    .buttonStyle(.plain)
                    // The card layout has no swipe-to-delete, so removal is a
                    // swipe action's natural replacement: a context menu.
                    .contextMenu {
                        Button(role: .destructive) {
                            favorites.remove(verse.id)
                        } label: {
                            Label("Quitar de favoritos", systemImage: "star.slash")
                        }
                    }
                }
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.vertical, 12)
            .readingWidth()
        }
        .overlay {
            if filtered.isEmpty && !filter.isEmpty {
                ContentUnavailableView.search(text: filter)
            }
        }
    }

    private func reload() async {
        verses = (try? await database.verses(ids: favorites.orderedIDs)) ?? []
    }
}
