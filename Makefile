SRC  := Concordancia Biblica
DB   := $(SRC)/bible.sqlite
BUILD:= .build

# Non-UI sources, compiled standalone by the verification harness.
CORE := "$(SRC)/BibleData/SQLite.swift" \
        "$(SRC)/BibleData/VerseID.swift" \
        "$(SRC)/BibleData/BibleModels.swift" \
        "$(SRC)/BibleData/BibleDatabase.swift" \
        "$(SRC)/Search/Fold.swift" \
        "$(SRC)/Search/SearchQuery.swift" \
        "$(SRC)/Search/ScriptureReference.swift" \
        "$(SRC)/Favorites/FavoritesStore.swift" \
        "$(SRC)/Favorites/FavoritesMigration.swift"

.PHONY: bible verify app clean

## Regenerate the bundled database from the JSON source.
bible:
	python3 Tools/build_bible_db.py

## Compile and run the logic checks against the generated database.
## No prerequisite on $(DB): make splits paths on spaces, and this one has one.
verify:
	@test -f "$(DB)" || { echo "missing $(DB) — run 'make bible' first"; exit 1; }
	@mkdir -p $(BUILD)
	swiftc -O -o $(BUILD)/verify $(CORE) Tools/verify/main.swift
	@$(BUILD)/verify "$(DB)"

## Build the app for the simulator.
app:
	xcodebuild -project "Concordancia Biblica.xcodeproj" \
	  -scheme "Concordancia Biblica" \
	  -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.5' \
	  build

clean:
	rm -rf $(BUILD)
