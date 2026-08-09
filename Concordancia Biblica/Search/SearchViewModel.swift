//
//  SearchViewModel.swift
//  Concordancia Biblica
//
//  Drives the search tab: debouncing, cancellation, paging and state.
//

import Foundation
import Observation

@MainActor
@Observable
final class SearchViewModel {
    struct Results {
        var hits: [SearchHit]
        var total: Int
        var countsByBook: [Int: Int]
        /// The query these results came from; paging reuses it.
        var query: SearchQuery
        var canLoadMore: Bool { hits.count < total }
    }

    enum State {
        case idle
        case searching
        case results(Results)
        case empty
        case failed(String)
    }

    /// How many results are fetched per page. A one-word query can match tens
    /// of thousands of verses; the old implementation put every one into an
    /// array held in view state.
    private static let pageSize = 100
    private static let debounce = Duration.milliseconds(200)
    /// One character is enough: matching is substring, so every keystroke
    /// narrows a real result set, and the worst case costs about 7 ms.
    private static let minimumQueryLength = 1
    private static let historyLimit = 8
    private static let historyKey = "search.history"

    var text: String = "" {
        didSet { guard text != oldValue else { return }; scheduleSearch() }
    }

    var scope: Testament? = nil {
        didSet { guard scope != oldValue else { return }; scheduleSearch() }
    }

    private(set) var state: State = .idle
    /// A reference card shown above the results when the query looks like one.
    private(set) var reference: ScriptureReference?
    private(set) var history: [String] = []

    private let database: BibleDatabase
    private let books: BookIndex
    private var searchTask: Task<Void, Never>?
    private var loadMoreTask: Task<Void, Never>?

    init(database: BibleDatabase, books: BookIndex) {
        self.database = database
        self.books = books
        history = UserDefaults.standard.stringArray(forKey: Self.historyKey) ?? []
    }

    var isEmptyQuery: Bool {
        text.trimmingCharacters(in: .whitespaces).count < Self.minimumQueryLength
    }

    // MARK: - Searching

    private func scheduleSearch() {
        searchTask?.cancel()
        loadMoreTask?.cancel()

        // Reference parsing is cheap and local, so it updates immediately.
        reference = ScriptureReferenceParser.parse(text, books: books)

        guard !isEmptyQuery else {
            state = .idle
            return
        }

        let query = SearchQuery(text: text, scope: scope)
        guard !query.isEmpty else {
            state = .idle
            return
        }

        state = .searching
        searchTask = Task { [database] in
            // Sleeping inside the cancellable task *is* the debounce: a fast
            // typist produces a series of cancelled sleeps and one real query.
            try? await Task.sleep(for: Self.debounce)
            guard !Task.isCancelled else { return }

            do {
                let hits = try await database.search(query, limit: Self.pageSize)
                let total = try await database.matchCount(query)
                let counts = try await database.matchCountsByBook(query)
                guard !Task.isCancelled else { return }

                if hits.isEmpty {
                    state = .empty
                } else {
                    state = .results(Results(hits: hits, total: total,
                                             countsByBook: counts,
                                             query: query))
                }
            } catch {
                guard !Task.isCancelled else { return }
                state = .failed(error.localizedDescription)
            }
        }
    }

    func loadMore() {
        guard case let .results(results) = state, results.canLoadMore,
              loadMoreTask == nil || loadMoreTask?.isCancelled == true
        else { return }

        let query = results.query
        let offset = results.hits.count

        loadMoreTask = Task { [database] in
            do {
                let more = try await database.search(query, limit: Self.pageSize, offset: offset)
                guard !Task.isCancelled, case var .results(current) = state,
                      current.hits.count == offset
                else { return }
                current.hits.append(contentsOf: more)
                state = .results(current)
            } catch {
                // A failed page leaves what's already shown intact.
            }
            loadMoreTask = nil
        }
    }

    func clear() {
        searchTask?.cancel()
        loadMoreTask?.cancel()
        text = ""
        state = .idle
        reference = nil
    }

    // MARK: - History

    /// Called when the user commits a search, not on every keystroke.
    func rememberCurrentQuery() {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= Self.minimumQueryLength else { return }
        history.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        history.insert(trimmed, at: 0)
        if history.count > Self.historyLimit {
            history.removeLast(history.count - Self.historyLimit)
        }
        UserDefaults.standard.set(history, forKey: Self.historyKey)
    }

    func clearHistory() {
        history = []
        UserDefaults.standard.removeObject(forKey: Self.historyKey)
    }

    /// Books that have matches, in canonical order, for grouping the results.
    func booksWithMatches(_ results: Results) -> [(book: Book, count: Int)] {
        results.countsByBook
            .compactMap { id, count in books.book(id: id).map { ($0, count) } }
            .sorted { $0.0.id < $1.0.id }
    }
}
