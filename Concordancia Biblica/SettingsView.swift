//
//  SettingsView.swift
//  Concordancia Biblica
//

import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(FavoritesStore.self) private var favorites

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section("Apariencia") {
                    Picker("Tema", selection: $settings.appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                }

                Section {
                    Picker("Disposición", selection: $settings.chapterLayout) {
                        ForEach(ChapterLayout.allCases) { layout in
                            Text(layout.label).tag(layout)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Tamaño del texto", selection: $settings.textSize) {
                        ForEach(ReadingTextSize.allCases) { size in
                            Text(size.label).tag(size)
                        }
                    }
                    Toggle("Tipografía con serifas", isOn: $settings.useSerifFont)

                    // Rendered with the real verse styling, so the controls
                    // above show their actual effect.
                    layoutPreview
                } header: {
                    Text("Lectura")
                } footer: {
                    Text(settings.chapterLayout == .flowing
                         ? "Los versículos se leen de corrido, con el número en superíndice."
                         : "Cada versículo ocupa su propio bloque.")
                }

                Section("Favoritos") {
                    LabeledContent("Guardados", value: "\(favorites.favorites.count)")
                    Text("Tus favoritos se sincronizan con iCloud en los "
                         + "dispositivos donde uses la misma cuenta.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

//                Section {
//                    LabeledContent("Versión", value: Self.version)
//                    LabeledContent("Traducción", value: "Reina-Valera 1960")
//                } header: {
//                    Text("Acerca de")
//                } footer: {
//                    // Attribution belongs in the app before it goes to review:
//                    // RVR1960 is not public domain.
//                    Text("Reina-Valera 1960 © Sociedades Bíblicas en América "
//                         + "Latina, 1960. Renovado © Sociedades Bíblicas Unidas, 1988. "
//                         + "Usado con permiso.")
//                }
            }
            .brandScreen(title: "Ajustes")
        }
    }

    /// A miniature of the chapter reader using the live settings.
    @ViewBuilder
    private var layoutPreview: some View {
        let sample = [(1, "En el principio creó Dios los cielos y la tierra."),
                      (2, "Y la tierra estaba desordenada y vacía.")]

        Group {
            switch settings.chapterLayout {
            case .flowing:
                Text(flowingSample(sample))
                    .lineSpacing(settings.verseLineSpacing)
            case .verses:
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(sample, id: \.0) { number, text in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(number)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Brand.blue)
                            Text(text)
                                .font(settings.verseFont)
                                .lineSpacing(settings.verseLineSpacing)
                        }
                    }
                }
            }
        }
        .foregroundStyle(.secondary)
        .padding(.vertical, 6)
    }

    private func flowingSample(_ sample: [(Int, String)]) -> AttributedString {
        var result = AttributedString()
        for (number, text) in sample {
            var marker = AttributedString("\(number)")
            marker.font = settings.verseNumberFont
            marker.baselineOffset = settings.textSize.pointSize * 0.34
            marker.foregroundColor = Brand.blue
            result.append(marker)

            var body = AttributedString("\u{2009}\(text)  ")
            body.font = settings.verseFont
            result.append(body)
        }
        return result
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(short) (\(build))"
    }
}
