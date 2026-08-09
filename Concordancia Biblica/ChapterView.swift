//
//  ChapterView.swift
//  Concordancia Biblica
//

import SwiftUI

struct ChapterView: View {
    let target: ChapterTarget
    let database: BibleDatabase

    @Environment(AppSettings.self) private var settings
    @Environment(FavoritesStore.self) private var favorites

    @State private var verses: [Verse] = []
    @State private var chapter: Int
    @State private var isLoading = true
    @State private var copiedVerse: VerseID?
    /// The verse whose action sheet is open, set by tapping a superscript
    /// number in the flowing layout.
    @State private var selectedVerse: Verse?

    init(target: ChapterTarget, database: BibleDatabase) {
        self.target = target
        self.database = database
        _chapter = State(initialValue: target.chapter)
    }

    private var book: Book? { database.books.book(id: target.bookID) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    switch settings.chapterLayout {
                    case .flowing: flowingText
                    case .verses: verseBlocks
                    }
                    chapterPager
                }
                .padding(.horizontal, Metric.gutter)
                .padding(.top, 8)
                .readingWidth()
            }
            .task(id: chapter) { await load(scrollingWith: proxy) }
        }
        .background(Color(.systemGroupedBackground))
        .brandScreen(title: "\(book?.name ?? "") \(chapter)", style: .inline, leading: {
            BrandBackButton()
        }, trailing: {
            chapterMenu
        })
        .overlay {
            if isLoading && verses.isEmpty { ProgressView() }
        }
        // Superscript verse numbers are links; intercept them rather than
        // letting them leave the app.
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "concordancia", url.host == "verse",
                  let slug = url.path.split(separator: "/").first,
                  let id = VerseID(slug: String(slug), books: database.books),
                  let verse = verses.first(where: { $0.id == id })
            else { return .systemAction }
            selectedVerse = verse
            return .handled
        })
        .confirmationDialog(selectedVerse?.reference ?? "",
                            isPresented: .init(get: { selectedVerse != nil },
                                               set: { if !$0 { selectedVerse = nil } }),
                            titleVisibility: .visible) {
            if let verse = selectedVerse {
                Button("Copiar") {
                    UIPasteboard.general.string = verse.shareText
                    copiedVerse = verse.id
                }
                Button(favorites.isFavorite(verse.id)
                       ? "Quitar de favoritos" : "Añadir a favoritos") {
                    favorites.toggle(verse.id)
                }
            }
            Button("Cancelar", role: .cancel) { }
        }
    }

    // MARK: - Continuo

    /// The whole chapter as one run of prose.
    ///
    /// Verse numbers carry a `link` attribute, which is the one way to get a
    /// tappable region *inside* a wrapped `Text` without dropping to TextKit.
    /// `openURL` above turns that tap into the verse actions.
    @ViewBuilder
    private var flowingText: some View {
        // A single `Text` has no interior scroll anchors, so arriving from a
        // search would strand the reader at verse 1 of a 176-verse chapter.
        // When there is a target verse the chapter is split in two at that
        // point and the second run carries the anchor. The cost is one
        // paragraph break — which reads as deliberate, since printed Bibles
        // break paragraphs anyway — and it only appears when deep-linked.
        let highlight = target.highlight
        let split = highlight.flatMap { id in verses.firstIndex { $0.id == id } }

        VStack(alignment: .leading, spacing: 14) {
            if let split, let highlight {
                if split > 0 {
                    paragraph(Array(verses[..<split]))
                }
                // The anchor must be the same type the scroll uses — a plain
                // VerseID, not Optional<VerseID>, or `scrollTo` finds nothing.
                paragraph(Array(verses[split...]))
                    .id(highlight)
            } else {
                paragraph(verses)
            }
        }
        .padding(.vertical, 8)
    }

    private func paragraph(_ group: [Verse]) -> some View {
        Text(attributedRun(group))
            .font(settings.verseFont)
            .lineSpacing(settings.verseLineSpacing)
            .textSelection(.enabled)
            .tint(Brand.blue)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func attributedRun(_ group: [Verse]) -> AttributedString {
        var result = AttributedString()
        for verse in group {
            var number = AttributedString("\(verse.verse)")
            number.font = settings.verseNumberFont
            number.baselineOffset = settings.textSize.pointSize * 0.34
            number.foregroundColor = Brand.blue
            if let slug = verse.id.slug(using: database.books),
               let url = URL(string: "concordancia://verse/\(slug)") {
                number.link = url
            }
            result.append(number)

            var body = AttributedString("\u{2009}\(verse.text)  ")
            if verse.id == target.highlight {
                body.backgroundColor = Brand.focusTint
            }
            result.append(body)
        }
        return result
    }

    // MARK: - Versículos

    @ViewBuilder
    private var verseBlocks: some View {
        ForEach(verses) { verse in
            verseRow(verse)
                .id(verse.id)
        }
    }

    @ViewBuilder
    private func verseRow(_ verse: Verse) -> some View {
        let isHighlighted = verse.id == target.highlight
        let isFavorite = favorites.isFavorite(verse.id)

        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(verse.verse)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Brand.blue)
                .frame(minWidth: 20, alignment: .trailing)
                .accessibilityHidden(true)

            Text(verse.text)
                .font(settings.verseFont)
                .lineSpacing(settings.verseLineSpacing)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

            if isFavorite {
                Image(systemName: "star.fill")
                    .font(.caption)
                    .foregroundStyle(.yellow)
                    .accessibilityLabel("En favoritos")
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: Metric.chipRadius, style: .continuous)
                .fill(isHighlighted ? Brand.focusTint : .clear)
        )
        // The highlight is otherwise conveyed by colour alone.
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isHighlighted
                            ? "Versículo \(verse.verse), resultado de la búsqueda. \(verse.text)"
                            : "Versículo \(verse.verse). \(verse.text)")
        .contextMenu {
            Button {
                UIPasteboard.general.string = verse.shareText
                copiedVerse = verse.id
            } label: {
                Label("Copiar", systemImage: "doc.on.doc")
            }
            ShareLink(item: verse.shareText) {
                Label("Compartir", systemImage: "square.and.arrow.up")
            }
            Button {
                favorites.toggle(verse.id)
            } label: {
                Label(isFavorite ? "Quitar de favoritos" : "Añadir a favoritos",
                      systemImage: isFavorite ? "star.slash" : "star")
            }
        }
        .sensoryFeedback(.success, trigger: copiedVerse) { _, new in new == verse.id }
    }

    // MARK: - Pager

    @ViewBuilder
    private var chapterMenu: some View {
        Menu {
            Picker("Capítulo", selection: $chapter) {
                ForEach(1...(book?.chapterCount ?? 1), id: \.self) { number in
                    Text("Capítulo \(number)").tag(number)
                }
            }
        } label: {
            Label("Elegir capítulo", systemImage: "list.number")
        }
    }

    @ViewBuilder
    private var chapterPager: some View {
        if let book {
            HStack {
                pagerButton("Anterior", icon: "chevron.left", leading: true) {
                    chapter -= 1
                }
                .disabled(chapter <= 1)
                .opacity(chapter <= 1 ? 0.35 : 1)

                Spacer()

                pagerButton("Siguiente", icon: "chevron.right", leading: false) {
                    chapter += 1
                }
                .disabled(chapter >= book.chapterCount)
                .opacity(chapter >= book.chapterCount ? 0.35 : 1)
            }
            .padding(.top, 24)
            .padding(.bottom, 32)
        }
    }

    private func pagerButton(_ title: String, icon: String,
                             leading: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if leading { Image(systemName: icon) }
                Text(title)
                if !leading { Image(systemName: icon) }
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .overlay(
                RoundedRectangle(cornerRadius: Metric.chipRadius, style: .continuous)
                    .strokeBorder(Brand.blue, lineWidth: 1.5)
            )
        }
        .foregroundStyle(Brand.blue)
    }

    // MARK: - Loading

    private func load(scrollingWith proxy: ScrollViewProxy) async {
        isLoading = true
        defer { isLoading = false }
        do {
            verses = try await database.verses(bookID: target.bookID, chapter: chapter)
        } catch {
            verses = []
            return
        }

        // Land on the verse the user came from rather than at the top of a
        // 176-verse chapter. Both layouts expose an anchor for it: a row in
        // the block layout, the second paragraph run in the flowing one.
        guard let highlight = target.highlight, highlight.chapter == chapter,
              verses.contains(where: { $0.id == highlight })
        else { return }

        // The rows for the verses just assigned don't exist until SwiftUI has
        // laid the list out, and `scrollTo` silently does nothing for an ID it
        // can't find. Yield first so the target row is real.
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(50))
        guard !Task.isCancelled else { return }

        // In the flowing layout the anchor is a whole paragraph run starting
        // at the target verse, so centring it would scroll well past the verse
        // itself. Align to the top instead; a single row can still be centred.
        proxy.scrollTo(highlight,
                       anchor: settings.chapterLayout == .flowing ? .top : .center)
    }
}
