//
//  RouteView.swift
//  Concordancia Biblica
//
//  Single place that turns a `Route` into a screen, so every tab's
//  `navigationDestination` stays one line.
//

import SwiftUI

struct RouteView: View {
    let route: Route
    let database: BibleDatabase

    var body: some View {
        Group {
            switch route {
            case let .chapter(target):
                ChapterView(target: target, database: database)
            case let .verse(target):
                VerseDetailView(target: target, database: database)
            case let .book(bookID):
                ChapterPickerView(bookID: bookID, database: database)
            }
        }
    }
}
