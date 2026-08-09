# Concordancia Bíblica

A SwiftUI iPhone/iPad app for reading and searching the Reina-Valera 1960 Spanish Bible —
66 books, 1,189 chapters, 31,104 verses.

## Requirements

- Xcode 16+, iOS 17.5 deployment target
- Python 3 (stdlib only) to regenerate the bundled database
- No third-party dependencies — no SPM packages, no CocoaPods

## Building

```
open "Concordancia Biblica.xcodeproj"
```

`⌘R` builds and runs. The Bible database (`Concordancia Biblica/bible.sqlite`) is committed, so a
fresh clone builds with no extra setup.

### Regenerating the database

Only needed if `Tools/data/bible_rvr1960.json` changes:

```
make bible
```

Runs `Tools/build_bible_db.py`, which validates the source data (66 books, contiguous testaments,
sequential chapters, no unmapped characters) and fails the build on anything it can't guarantee.
It also applies `Tools/build_bible_db.py`'s `PATCHES` list — currently one entry restoring
Genesis 33:12, which is absent from the source JSON.

### Running the checks

```
make verify
```

Compiles the data/search/favourites logic standalone (`Tools/verify/main.swift`) and runs it
against the real generated database — 111 checks covering the search fold, LIKE-query escaping,
scripture-reference parsing, verse ID round-tripping, and the favourites migration path,
including corrupted-data recovery. There is no XCTest target; this is the test suite.

## Architecture

```
Concordancia Biblica/
  BibleData/     SQLite access layer — BibleDatabase (actor), VerseID, BookIndex, models
  Search/        Fold (accent/case folding), SearchQuery, SearchViewModel, reference parsing
  Favorites/     FavoritesStore (iCloud-synced), migration from the legacy UUID-keyed format
  Browse/        Book/chapter index
  UI/            Theme (design tokens), Route (navigation), shared components
  *.swift        One file per screen: Search, Chapter, VerseDetail, Favorites, Settings
Tools/
  build_bible_db.py   JSON -> SQLite compiler, with validation and data patches
  data/               Source JSON (kept as received; corrections happen in code, not here)
  verify/             The logic test suite
  pbxproj.py          Small helper for scripted edits to the .xcodeproj file
```

### Data layer

Verse text ships as a SQLite database, not JSON. Each verse has a folded `text_norm` column
(accents and case removed, length-preserving) used for substring search — matching is
accent-insensitive and matches inside words (`amor` finds `clamor`), which is the app's original
search behaviour. `Search/Fold.swift` and the Python `fold()` in `build_bible_db.py` must stay
identical; `make verify` re-folds the whole corpus in Swift and diffs it against the column to
catch drift.

Verse IDs are a packed `book<<24 | chapter<<12 | verse` integer (`BibleData/VerseID.swift`),
persisted as a slug (`"jn.3.16"`) so favourites and deep links survive a data regeneration. This
replaced an earlier random-UUID scheme.

### Design system

`UI/Theme.swift` defines the whole visual vocabulary: three surfaces (Brand / Card / Page), two
corner radii, one accent hue, and the shared `BrandHeader` / `ReferenceLabel` / `SectionLabel`
components every screen uses instead of hand-rolling styles. The file's header comment documents
the rules; `Brand.gradient`, `Capsule()`, and hand-rolled section labels should never reappear
outside it.

### Concurrency

`BibleDatabase` is an actor opened once at launch (`Concordancia_BiblicaApp.swift`) and injected
by reference. `FavoritesStore` and `AppSettings` are `@MainActor @Observable` and injected via
`.environment(_:)`.

## Deep links

`concordancia://verse/jn.3.16`, `concordancia://chapter/jn.3`, `concordancia://search?q=amor`.
Handled in `UI/AppRouter.swift`.

## Known gaps

- **RVR1960 attribution/licensing**: the translation is copyrighted (Sociedades Bíblicas Unidas).
  An attribution section exists in `SettingsView.swift` but is commented out pending a license
  agreement — resolve before App Store submission.
- **No test target**: logic is covered by `make verify`; no XCTest/UI test target exists.
- Not yet implemented: notes, CoreSpotlight indexing, App Intents/Siri, WidgetKit,
  `NavigationSplitView` for iPad, a full accessibility audit, and String Catalog localization
  (all Spanish strings are currently hardcoded literals).
- The app icon has no iOS 18 dark/tinted variants.
