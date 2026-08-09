//
//  SearchView.swift
//  Concordancia Biblica
//

import SwiftUI

struct SearchView: View {
    let database: BibleDatabase

    @Environment(AppRouter.self) private var router
    @FocusState private var isSearchFocused: Bool
    @State private var model: SearchViewModel
    @State private var path = NavigationPath()

    init(database: BibleDatabase) {
        self.database = database
        _model = State(wrappedValue: SearchViewModel(database: database, books: database.books))
    }

    var body: some View {
        @Bindable var model = model

        NavigationStack(path: $path) {
            content
                .brandScreen(title: "Concordancia", headerChrome: {
                    searchChrome
                    scopePicker
                })
                .background(Color(.systemGroupedBackground))
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route, database: database)
                }
        }
        .onChange(of: router.pendingSearch) { _, query in
            guard let query else { return }
            model.text = query
            router.pendingSearch = nil
        }
    }

    @ViewBuilder
    private var searchChrome: some View {
        @Bindable var model = model

        BrandChromeStrip {
            BrandSearchField(text: $model.text,
                             prompt: "Buscar palabra o cita",
                             focus: $isSearchFocused,
                             onSubmit: { model.rememberCurrentQuery() })

            if isSearchFocused && model.isEmptyQuery && !model.history.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Búsquedas recientes")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, Metric.gutter)
                        .padding(.bottom, 6)
                    ForEach(model.history, id: \.self) { term in
                        Button {
                            model.text = term
                            isSearchFocused = false
                            model.rememberCurrentQuery()
                        } label: {
                            HStack {
                                Image(systemName: "clock.arrow.circlepath")
                                    .foregroundStyle(.secondary)
                                Text(term)
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                            .padding(.horizontal, Metric.gutter)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 6)
            }
        }
    }

    /// Always on screen, rather than SwiftUI's `.searchScopes` bar.
    ///
    /// The scope bar only exists while the search field is *presented*, so the
    /// filter was invisible until you had already started searching — and you
    /// could never set it beforehand. A plain segmented control sits below the
    /// header at all times and can be set before typing a word.
    @ViewBuilder
    private var scopePicker: some View {
        @Bindable var model = model

        Picker("Ámbito de búsqueda", selection: $model.scope) {
            Text("Biblia").tag(Testament?.none)
            Text("AT").tag(Testament?.some(.old))
            Text("NT").tag(Testament?.some(.new))
        }
        .pickerStyle(.segmented)
        .tint(Brand.blue)
        .padding(.horizontal, Metric.gutter)
        .padding(.bottom, 6)
        .background(Color(.systemBackground))
        .accessibilityLabel("Buscar en")
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle:
            idleState

        case .searching:
            // Only shown if a query outlasts the debounce; a substring scan
            // is fast enough that this rarely appears.
            ProgressView().controlSize(.large)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .empty:
            emptyState

        case let .failed(message):
            ContentUnavailableView("No se pudo buscar", systemImage: "exclamationmark.triangle",
                                   description: Text(message))

        case let .results(results):
            resultsList(results)
        }
    }

    @ViewBuilder
    private var idleState: some View {
        if let reference = model.reference {
            ScrollView {
                referenceCard(reference)
                    .padding(.horizontal, Metric.gutter)
                    .padding(.vertical, 12)
                    .readingWidth()
            }
        } else {
            ContentUnavailableView {
                Label {
                    Text("Buscar en la Biblia")
                } icon: {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Brand.blue)
                }
            } description: {
                Text("Escribe una palabra para encontrar todos los versículos "
                     + "donde aparece, o una cita como \u{201C}Juan 3:16\u{201D}.")
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        ScrollView {
            VStack(spacing: Metric.stackGap) {
                if let reference = model.reference {
                    referenceCard(reference)
                }
                ContentUnavailableView {
                    Label {
                        Text("No hay resultados")
                    } icon: {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Brand.blue)
                    }
                } description: {
                    Text("No se encontró \u{201C}\(model.text)\u{201D} "
                         + "\(scopeDescription).")
                } actions: {
                    if model.scope != nil {
                        Button("Buscar en toda la Biblia") { model.scope = nil }
                    }
                }
            }
            .padding(.horizontal, Metric.gutter)
            .padding(.vertical, 12)
            .readingWidth()
        }
    }

    private var scopeDescription: String {
        switch model.scope {
        case .none: return "en la Biblia"
        case .old: return "en el Antiguo Testamento"
        case .new: return "en el Nuevo Testamento"
        }
    }

    @ViewBuilder
    private func resultsList(_ results: SearchViewModel.Results) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Metric.stackGap) {
                if let reference = model.reference {
                    referenceCard(reference)
                        .padding(.bottom, 4)
                }

                SectionLabel(resultCount(results))
                    .padding(.top, 2)

                ForEach(Array(results.hits.enumerated()), id: \.element.id) { index, hit in
                    NavigationLink(value: Route.verse(VerseTarget(
                        ids: results.hits.map(\.id),
                        index: index,
                        // So the detail screen highlights and pages by the
                        // same query.
                        searchText: results.query.text,
                        scope: model.scope,
                        // The true match count, not just the loaded page —
                        // it's what the "3 de 148" pager reports.
                        total: results.total
                    ))) {
                        VerseRow(hit: hit)
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        // Paged rather than materialising every match: a common
                        // word matches tens of thousands of verses.
                        if index == results.hits.count - 5 { model.loadMore() }
                    }
                }

                if results.canLoadMore {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Cargando más…").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .onAppear { model.loadMore() }
                }

            }
            .padding(.horizontal, Metric.gutter)
            .padding(.vertical, 12)
            .readingWidth()
        }
    }

    private func resultCount(_ results: SearchViewModel.Results) -> String {
        let books = model.booksWithMatches(results).count
        let verses = results.total == 1 ? "1 versículo" : "\(results.total) versículos"
        let where_ = books == 1 ? "1 libro" : "\(books) libros"
        return "\(verses) en \(where_)"
    }

    /// The one element that gets the full brand gradient — it is the hero
    /// action on the screen, so it earns the strongest treatment.
    @ViewBuilder
    private func referenceCard(_ reference: ScriptureReference) -> some View {
        NavigationLink(value: referenceRoute(reference)) {
            HStack(spacing: 14) {
                Image(systemName: "book.fill")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ir a \(reference.display)")
                        .font(.headline)
                    Text(reference.verse == nil ? "Abrir el capítulo" : "Abrir el versículo")
                        .font(.caption)
                        .opacity(0.85)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .opacity(0.8)
            }
            .foregroundStyle(.white)
            .padding(Metric.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Solid, not the gradient: white text over the gradient's cyan
            // end measures ~1.98:1, while this blue holds 4.87:1 throughout.
            .background(
                RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                    .fill(Brand.blue)
            )
            .shadow(color: Brand.blue.opacity(0.28), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    private func referenceRoute(_ reference: ScriptureReference) -> Route {
        .chapter(ChapterTarget(bookID: reference.book.id,
                               chapter: reference.chapter ?? 1,
                               highlight: reference.verseID()))
    }
}
