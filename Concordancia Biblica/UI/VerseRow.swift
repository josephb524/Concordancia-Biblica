//
//  VerseRow.swift
//  Concordancia Biblica
//
//  The app's main visual unit: an elevated card carrying one verse.
//  Used by both search results and favourites.
//

import SwiftUI

struct VerseRow: View {
    let id: VerseID
    let reference: String
    let text: AttributedString
    var lineLimit: Int? = 4

    @Environment(AppSettings.self) private var settings
    @Environment(FavoritesStore.self) private var favorites

    private var isFavorite: Bool { favorites.isFavorite(id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                ReferenceLabel(text: reference)
                Spacer(minLength: 8)
                star
            }

            Text(text)
                .font(settings.verseFont)
                .lineSpacing(settings.verseLineSpacing)
                .lineLimit(lineLimit)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .verseCard()
        // Read as one element, with the star exposed as a separate action.
        .accessibilityElement(children: .contain)
    }

    private var star: some View {
        Button {
            favorites.toggle(id)
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isFavorite ? AnyShapeStyle(.yellow)
                                            : AnyShapeStyle(Color.secondary.opacity(0.5)))
                .padding(6)
                .contentShape(Rectangle())
        }
        // Without this the whole card would activate when the star is tapped
        // inside a NavigationLink.
        .buttonStyle(.plain)
        .accessibilityLabel(isFavorite ? "Quitar de favoritos" : "Añadir a favoritos")
        .sensoryFeedback(.impact, trigger: isFavorite)
    }

    init(verse: Verse, lineLimit: Int? = 4) {
        id = verse.id
        reference = verse.reference
        text = AttributedString(verse.text)
        self.lineLimit = lineLimit
    }

    init(hit: SearchHit, lineLimit: Int? = 4) {
        id = hit.verse.id
        reference = hit.verse.reference
        text = VerseHighlighter.attributed(hit.verse.text, ranges: hit.matchRanges)
        self.lineLimit = lineLimit
    }
}
