//
//  VerseDetailView.swift
//  Concordancia Biblica
//

import SwiftUI

struct VerseDetailView: View {
    let target: VerseTarget
    let database: BibleDatabase

    @Environment(AppSettings.self) private var settings
    @Environment(FavoritesStore.self) private var favorites

    @State private var index: Int
    @State private var verse: Verse?
    @State private var matchRanges: [Range<Int>] = []
    /// The verses shown under "En contexto", with their own match ranges.
    @State private var context: [(verse: Verse, ranges: [Range<Int>])] = []
    /// IDs resolved beyond the page the search handed us, so paging back and
    /// forth doesn't re-query.
    @State private var fetchedIDs: [Int: VerseID] = [:]
    @State private var didCopy = false

    /// How many verses either side of the current one to show as context.
    private static let contextRadius = 2

    init(target: VerseTarget, database: BibleDatabase) {
        self.target = target
        self.database = database
        _index = State(initialValue: target.index)
    }

    private var isFavorite: Bool {
        verse.map { favorites.isFavorite($0.id) } ?? false
    }

    private var query: SearchQuery? {
        guard !target.searchText.isEmpty else { return nil }
        let query = SearchQuery(text: target.searchText, scope: target.scope)
        return query.isEmpty ? nil : query
    }

    var body: some View {
        Group {
            if let verse {
                // One scroll for the whole screen, so the panel hugs its
                // content. Giving the panel its own capped ScrollView made it
                // *fill* the cap instead, leaving dead space under the chips;
                // a long verse now simply makes the page longer.
                ScrollView {
                    VStack(spacing: 0) {
                        versePanel(verse)
                        contextSection(verse)
                    }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(.systemGroupedBackground))
        .brandScreen(title: verse?.reference ?? "", style: .inline, leading: {
            BrandBackButton()
        }, trailing: {
            pager
        })
        .task(id: index) { await load() }
    }

    // MARK: - Pager

    /// "‹ 3 de 148 ›" — tells you where you are in the results, which the app
    /// never showed before.
    @ViewBuilder
    private var pager: some View {
        HStack(spacing: 8) {
            pagerButton("chevron.left", label: "Anterior") { index -= 1 }
                .disabled(index == 0)

            Text("\(index + 1) de \(target.count)")
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.85))
                .accessibilityLabel("Resultado \(index + 1) de \(target.count)")

            pagerButton("chevron.right", label: "Siguiente") { index += 1 }
                .disabled(index >= target.count - 1)
        }
    }

    private func pagerButton(_ systemImage: String, label: String,
                             action: @escaping () -> Void) -> some View {
        // No custom circle or colour: on iOS 26 the system draws a glass
        // background for bar controls, and on 17.5 a plain tinted glyph is
        // the convention.
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
        }
        .accessibilityLabel(label)
    }

    // MARK: - Verse panel

    /// The brand surface: solid blue, white text, inset like every other card.
    @ViewBuilder
    private func versePanel(_ verse: Verse) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            ReferenceLabel(text: verse.reference, style: .onBrand)

            // The body sits slightly back from full white so the match, which
            // is pure white and semibold, reads as emphasis without a box.
            Text(VerseHighlighter.attributed(verse.text,
                                             ranges: matchRanges,
                                             color: .white))
                .font(settings.featuredVerseFont)
                .lineSpacing(settings.featuredVerseLineSpacing)
                .foregroundStyle(.white.opacity(0.85))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

            actionChips(verse)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                .fill(Brand.blue)
        )
        .padding(.horizontal, Metric.gutter)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .readingWidth()
    }

    @ViewBuilder
    private func actionChips(_ verse: Verse) -> some View {
        HStack(spacing: 10) {
            chip("Copiar", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = verse.shareText
                didCopy.toggle()
            }
            .sensoryFeedback(.success, trigger: didCopy)

            chip(isFavorite ? "Guardado" : "Guardar",
                 systemImage: isFavorite ? "star.fill" : "star") {
                favorites.toggle(verse.id)
            }
            .sensoryFeedback(.impact, trigger: isFavorite)

            ShareLink(item: verse.shareText) {
                chipLabel("Compartir", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
        }
    }

    private func chip(_ title: String, systemImage: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            chipLabel(title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
    }

    private func chipLabel(_ title: String, systemImage: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
            Text(title)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: Metric.chipRadius, style: .continuous)
                .fill(.white.opacity(0.22))
        )
        .contentShape(Rectangle())
        .accessibilityLabel(title)
    }

    // MARK: - Context

    @ViewBuilder
    private func contextSection(_ verse: Verse) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                    SectionLabel("En contexto · \(verse.bookName) \(verse.chapter)")

                    Spacer(minLength: 8)

                    NavigationLink(value: Route.chapter(ChapterTarget(
                        bookID: verse.id.book,
                        chapter: verse.chapter,
                        highlight: verse.id
                    ))) {
                        Text("Abrir capítulo")
                            .font(.footnote.weight(.medium))
                    }
                }
                .padding(.top, 16)

            ForEach(context, id: \.verse.id) { entry in
                contextRow(entry, isCurrent: entry.verse.id == verse.id)
            }
        }
        .padding(.horizontal, Metric.gutter)
        .padding(.bottom, 32)
        .readingWidth()
    }

    @ViewBuilder
    private func contextRow(_ entry: (verse: Verse, ranges: [Range<Int>]),
                            isCurrent: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(entry.verse.verse)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isCurrent ? AnyShapeStyle(Brand.blue)
                                           : AnyShapeStyle(Color.secondary))
                .frame(minWidth: 20, alignment: .trailing)
                .accessibilityHidden(true)

            Text(VerseHighlighter.attributed(entry.verse.text, ranges: entry.ranges))
                .font(settings.verseFont)
                .lineSpacing(settings.verseLineSpacing)
                .foregroundStyle(isCurrent ? .primary : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, isCurrent ? 12 : 2)
        .padding(.horizontal, isCurrent ? 12 : 0)
        .background(
            RoundedRectangle(cornerRadius: Metric.chipRadius, style: .continuous)
                .fill(isCurrent ? Brand.focusTint : .clear)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Versículo \(entry.verse.verse). \(entry.verse.text)")
    }

    // MARK: - Loading

    /// The ID at `index`, fetching it if it lies past the page search gave us.
    private func currentID() async -> VerseID? {
        if target.ids.indices.contains(index) { return target.ids[index] }
        if let cached = fetchedIDs[index] { return cached }
        // Results are ordered by verse ID and the query is deterministic, so
        // offset `index` is stable across calls.
        guard let query else { return nil }
        guard let hit = try? await database.search(query, limit: 1, offset: index).first
        else { return nil }
        fetchedIDs[index] = hit.id
        return hit.id
    }

    private func load() async {
        guard let id = await currentID() else { return }
        guard let loaded = try? await database.verse(id) else { return }
        verse = loaded

        matchRanges = await ranges(for: id)
        context = await loadContext(around: loaded)
    }

    private func ranges(for id: VerseID) async -> [Range<Int>] {
        guard let query else { return [] }
        return (try? await database.matchRanges(for: id, query: query)) ?? []
    }

    /// The verses either side of `verse`, clipped to the chapter.
    private func loadContext(around verse: Verse) async -> [(Verse, [Range<Int>])] {
        guard let chapter = try? await database.verses(bookID: verse.id.book,
                                                       chapter: verse.chapter),
              let position = chapter.firstIndex(where: { $0.id == verse.id })
        else { return [] }

        let lower = max(0, position - Self.contextRadius)
        let upper = min(chapter.count - 1, position + Self.contextRadius)

        var result: [(Verse, [Range<Int>])] = []
        for neighbour in chapter[lower...upper] {
            result.append((neighbour, await ranges(for: neighbour.id)))
        }
        return result
    }
}
