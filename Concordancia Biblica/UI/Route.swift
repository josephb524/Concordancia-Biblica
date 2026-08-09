//
//  Route.swift
//  Concordancia Biblica
//
//  Value-based navigation destinations, shared by every tab.
//

import Foundation

/// A chapter to read, optionally scrolled to a particular verse.
struct ChapterTarget: Hashable {
    let bookID: Int
    let chapter: Int
    var highlight: VerseID?
}

/// A verse to show in detail, plus the list it belongs to so the previous and
/// next controls can page through it.
struct VerseTarget: Hashable {
    /// Only the loaded page — search returns 100 results at a time.
    let ids: [VerseID]
    let index: Int
    var searchText: String = ""
    /// Needed to re-run the query when paging past `ids`.
    var scope: Testament?
    /// True match count. Nil means the list is complete, so `ids.count` is it.
    var total: Int?

    /// How many results there are in total, for the "3 de 148" pager.
    var count: Int { max(total ?? ids.count, ids.count) }

    init(ids: [VerseID],
         index: Int,
         searchText: String = "",
         scope: Testament? = nil,
         total: Int? = nil) {
        self.ids = ids
        self.searchText = searchText
        self.scope = scope
        self.total = total
        self.index = max(0, min(index, max(0, (total ?? ids.count) - 1)))
    }

    init(single id: VerseID) {
        self.init(ids: [id], index: 0)
    }
}

enum Route: Hashable {
    case chapter(ChapterTarget)
    case verse(VerseTarget)
    case book(Int)
}
