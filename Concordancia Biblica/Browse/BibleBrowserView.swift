//
//  BibleBrowserView.swift
//  Concordancia Biblica
//
//  Browsing the Bible directly. Previously a chapter could only be reached by
//  first finding a verse through search — there was no way to simply read.
//

import SwiftUI

struct BibleBrowserView: View {
    let database: BibleDatabase

    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @State private var path = NavigationPath()
    @AppStorage("reading.lastChapter") private var lastChapterSlug = ""

    private var books: BookIndex { database.books }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let resume = resumeTarget {
                    Section {
                        // A plain Button rather than a NavigationLink: a link
                        // in a List draws its own disclosure chevron, which
                        // would sit outside the card next to the card's own.
                        Button {
                            path.append(Route.chapter(resume.target))
                        } label: {
                            resumeCard(resume.label)
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(EdgeInsets(top: 6, leading: Metric.gutter,
                                                  bottom: 6, trailing: Metric.gutter))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }

                ForEach(Testament.allCases, id: \.self) { testament in
                    Section {
                        ForEach(books.books(in: testament)) { book in
                            NavigationLink(value: Route.book(book.id)) {
                                HStack {
                                    Text(book.name)
                                    Spacer()
                                    Text("\(book.chapterCount)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Brand.blue)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(
                                            RoundedRectangle(
                                                cornerRadius: Metric.chipRadius,
                                                style: .continuous
                                            ).fill(Brand.subtleFill)
                                        )
                                        .accessibilityLabel("\(book.chapterCount) capítulos")
                                }
                            }
                        }
                    } header: {
                        SectionLabel(testament.displayName)
                    }
                }
            }
            .brandScreen(title: "Biblia")
            .navigationDestination(for: Route.self) { route in
                RouteView(route: route, database: database)
                    .onAppear { remember(route) }
            }
        }
        .onChange(of: router.pendingRoute) { _, route in
            guard let route else { return }
            path.append(route)
            router.pendingRoute = nil
        }
    }

    /// Full-gradient hero: the one thing most people open the app to do.
    private func resumeCard(_ label: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "bookmark.fill")
                .font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text("Seguir leyendo").font(.headline)
                Text(label).font(.subheadline).opacity(0.9)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .opacity(0.8)
        }
        .foregroundStyle(.white)
        .padding(Metric.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Solid, not the gradient — see the reference card in SearchView.
        .background(
            RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                .fill(Brand.blue)
        )
        .shadow(color: Brand.blue.opacity(0.28), radius: 8, y: 3)
    }

    private var resumeTarget: (target: ChapterTarget, label: String)? {
        let parts = lastChapterSlug.split(separator: ".")
        guard parts.count == 2,
              let book = books.book(slug: String(parts[0])),
              let chapter = Int(parts[1])
        else { return nil }
        return (ChapterTarget(bookID: book.id, chapter: chapter),
                "\(book.name) \(chapter)")
    }

    private func remember(_ route: Route) {
        guard case let .chapter(target) = route,
              let book = books.book(id: target.bookID) else { return }
        lastChapterSlug = "\(book.slug).\(target.chapter)"
    }
}

/// The chapter grid for one book.
struct ChapterPickerView: View {
    let bookID: Int
    let database: BibleDatabase

    @AppStorage("reading.lastChapter") private var lastChapterSlug = ""

    private var book: Book? { database.books.book(id: bookID) }

    private let columns = [GridItem(.adaptive(minimum: 56), spacing: 12)]

    var body: some View {
        ScrollView {
            if let book {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(1...book.chapterCount, id: \.self) { chapter in
                        NavigationLink(value: Route.chapter(
                            ChapterTarget(bookID: bookID, chapter: chapter)
                        )) {
                            chip(chapter, isCurrent: chapter == lastReadChapter)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Capítulo \(chapter)")
                    }
                }
                .padding(Metric.gutter)
                .readingWidth()
            }
        }
        .background(Color(.systemGroupedBackground))
        .brandScreen(title: book?.name ?? "", style: .inline, leading: {
            BrandBackButton()
        })
    }

    /// The chapter you were last reading is filled with the gradient, so
    /// returning to a book shows you where you left off at a glance.
    @ViewBuilder
    private func chip(_ chapter: Int, isCurrent: Bool) -> some View {
        Text("\(chapter)")
            .font(.body.weight(.medium))
            .foregroundStyle(isCurrent ? AnyShapeStyle(.white) : AnyShapeStyle(Brand.blue))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background {
                RoundedRectangle(cornerRadius: Metric.chipRadius, style: .continuous)
                    .fill(isCurrent ? AnyShapeStyle(Brand.blue)
                                    : AnyShapeStyle(Brand.subtleFill))
            }
    }

    private var lastReadChapter: Int? {
        let parts = lastChapterSlug.split(separator: ".")
        guard parts.count == 2, book?.slug == String(parts[0]) else { return nil }
        return Int(parts[1])
    }
}
