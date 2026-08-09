//
//  AppSettings.swift
//  Concordancia Biblica
//
//  User preferences, in one place.
//

import SwiftUI

/// How the app picks light or dark.
///
/// Previously the app stored a single `isDarkMode` bool and forced
/// `.preferredColorScheme` from it, so someone running iOS in dark mode got a
/// white app until they found the toggle. "Sistema" is now the default.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Sistema"
        case .light: return "Claro"
        case .dark: return "Oscuro"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Reading text size, applied on top of the user's Dynamic Type setting.
enum ReadingTextSize: String, CaseIterable, Identifiable {
    case small, medium, large, extraLarge

    var id: String { rawValue }

    var label: String {
        switch self {
        case .small: return "Pequeño"
        case .medium: return "Mediano"
        case .large: return "Grande"
        case .extraLarge: return "Muy grande"
        }
    }

    /// Point size for verse body text.
    var pointSize: CGFloat {
        switch self {
        case .small: return 15
        case .medium: return 17
        case .large: return 20
        case .extraLarge: return 24
        }
    }
}

/// How verses are arranged in the chapter reader.
enum ChapterLayout: String, CaseIterable, Identifiable {
    /// Verses run together as continuous prose with superscript numbers, the
    /// way a printed Bible sets text. The default — it reads best.
    case flowing
    /// One verse per block, number in the margin. Easier to scan and to act on
    /// a single verse.
    case verses

    var id: String { rawValue }

    var label: String {
        switch self {
        case .flowing: return "Continuo"
        case .verses: return "Versículos"
        }
    }
}

@Observable
final class AppSettings {
    var appearance: AppearanceMode {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    var textSize: ReadingTextSize {
        didSet { defaults.set(textSize.rawValue, forKey: Keys.textSize) }
    }

    var useSerifFont: Bool {
        didSet { defaults.set(useSerifFont, forKey: Keys.useSerifFont) }
    }

    var chapterLayout: ChapterLayout {
        didSet { defaults.set(chapterLayout.rawValue, forKey: Keys.chapterLayout) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let appearance = "appearance"
        static let textSize = "readingTextSize"
        static let useSerifFont = "useSerifFont"
        static let chapterLayout = "reading.chapterLayout"
        /// Pre-existing key, read once so the old toggle carries over.
        static let legacyDarkMode = "isDarkMode"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let stored = defaults.string(forKey: Keys.appearance),
           let mode = AppearanceMode(rawValue: stored) {
            appearance = mode
        } else if defaults.bool(forKey: Keys.legacyDarkMode) {
            // Someone who had explicitly turned dark mode on keeps it.
            appearance = .dark
        } else {
            appearance = .system
        }

        textSize = defaults.string(forKey: Keys.textSize)
            .flatMap(ReadingTextSize.init(rawValue:)) ?? .medium
        useSerifFont = defaults.bool(forKey: Keys.useSerifFont)
        chapterLayout = defaults.string(forKey: Keys.chapterLayout)
            .flatMap(ChapterLayout.init(rawValue:)) ?? .flowing
    }

    /// The font used for verse text throughout the app.
    var verseFont: Font {
        .system(size: textSize.pointSize, design: useSerifFont ? .serif : .default)
    }

    /// Extra leading between lines of verse text.
    ///
    /// SwiftUI's default line spacing is tight enough to be tiring over a long
    /// chapter. Roughly 0.45× the point size gives a ~1.5 line height, which is
    /// the usual comfortable range for sustained reading.
    var verseLineSpacing: CGFloat {
        (textSize.pointSize * 0.45).rounded()
    }

    /// One step up from the reading size, for the verse detail screen where a
    /// single verse is the whole content.
    var featuredVerseFont: Font {
        .system(size: textSize.pointSize + 4, design: useSerifFont ? .serif : .default)
    }

    var featuredVerseLineSpacing: CGFloat {
        ((textSize.pointSize + 4) * 0.45).rounded()
    }

    /// Superscript verse numbers in the flowing chapter layout.
    var verseNumberFont: Font {
        .system(size: max(9, textSize.pointSize * 0.62),
                weight: .semibold,
                design: useSerifFont ? .serif : .default)
    }
}
