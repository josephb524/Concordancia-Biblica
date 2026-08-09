#!/usr/bin/env python3
"""Compile the RVR1960 JSON into the SQLite database the app ships.

Run from the repo root (or via `make bible`):

    python3 Tools/build_bible_db.py

Reads  Tools/data/bible_rvr1960.json
Writes "Concordancia Biblica/bible.sqlite"

Why a database instead of the JSON: the app previously decoded 10.6 MB of
JSON synchronously on the main thread at launch, then linear-scanned all
31,103 verses on every search, re-folding every one. Folding now happens once
here, into `text_norm`, and search is a `LIKE` scan over that column.

The generated file is committed so a fresh clone builds without running this.
"""

import hashlib
import json
import os
import sqlite3
import sys
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "Tools", "data", "bible_rvr1960.json")
DST = os.path.join(ROOT, "Concordancia Biblica", "bible.sqlite")

SCHEMA_VERSION = 2
TRANSLATION = "RVR1960"

# ---------------------------------------------------------------------------
# Search folding.
#
# Search is substring matching, accent- and case-insensitive — the behaviour
# the app has always had. Each verse gets a folded copy in `text_norm`, and a
# query is folded the same way and matched with LIKE.
#
# THE FOLD MUST BE LENGTH-PRESERVING, one character in for one character out.
# That is what lets a match offset in `text_norm` be used directly as a UTF-16
# offset into `text` when highlighting. The original app mixed those two index
# spaces and was one corpus change away from crashing; `validate` below asserts
# the invariant instead of assuming it.
#
# The Swift side must fold identically — see `Fold.swift`. `make verify`
# re-folds every verse and compares against this column, so drift is caught.
# ---------------------------------------------------------------------------
FOLD = {
    "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u", "ñ": "n",
    "Á": "a", "É": "e", "Í": "i", "Ó": "o", "Ú": "u", "Ü": "u", "Ñ": "n",
}


def fold(text):
    """Accent- and case-insensitive, and exactly as long as the input."""
    out = []
    for character in text:
        mapped = FOLD.get(character)
        if mapped is None:
            mapped = character.lower() if "A" <= character <= "Z" else character
        out.append(mapped)
    return "".join(out)

# ---------------------------------------------------------------------------
# Book table: canonical order, stable slug, and a properly accented display
# name. The source JSON stores unaccented names ("Exodo", "Isaias"); the app
# should show "Éxodo" and "Isaías".
#
# SLUGS ARE A WIRE FORMAT. They are persisted in favourites and used in deep
# links, so they must never change once shipped.
# ---------------------------------------------------------------------------
BOOKS = [
    # (source name,        slug,   display name)
    ("Genesis",            "gn",   "Génesis"),
    ("Exodo",              "ex",   "Éxodo"),
    ("Levitico",           "lv",   "Levítico"),
    ("Numeros",            "nm",   "Números"),
    ("Deuteronomio",       "dt",   "Deuteronomio"),
    ("Josue",              "jos",  "Josué"),
    ("Jueces",             "jue",  "Jueces"),
    ("Rut",                "rt",   "Rut"),
    ("1 Samuel",           "1s",   "1 Samuel"),
    ("2 Samuel",           "2s",   "2 Samuel"),
    ("1 Reyes",            "1r",   "1 Reyes"),
    ("2 Reyes",            "2r",   "2 Reyes"),
    ("1 Cronicas",         "1cr",  "1 Crónicas"),
    ("2 Cronicas",         "2cr",  "2 Crónicas"),
    ("Esdras",             "esd",  "Esdras"),
    ("Nehemias",           "neh",  "Nehemías"),
    ("Ester",              "est",  "Ester"),
    ("Job",                "job",  "Job"),
    ("Salmos",             "sal",  "Salmos"),
    ("Proverbios",         "pr",   "Proverbios"),
    ("Eclesiastes",        "ec",   "Eclesiastés"),
    ("Cantares",           "cnt",  "Cantares"),
    ("Isaias",             "is",   "Isaías"),
    ("Jeremias",           "jer",  "Jeremías"),
    ("Lamentaciones",      "lm",   "Lamentaciones"),
    ("Ezequiel",           "ez",   "Ezequiel"),
    ("Daniel",             "dn",   "Daniel"),
    ("Oseas",              "os",   "Oseas"),
    ("Joel",               "jl",   "Joel"),
    ("Amos",               "am",   "Amós"),
    ("Abdias",             "abd",  "Abdías"),
    ("Jonas",              "jon",  "Jonás"),
    ("Miqueas",            "miq",  "Miqueas"),
    ("Nahum",              "nah",  "Nahúm"),
    ("Habacuc",            "hab",  "Habacuc"),
    ("Sofonias",           "sof",  "Sofonías"),
    ("Hageo",              "hag",  "Hageo"),
    ("Zacarias",           "zac",  "Zacarías"),
    ("Malaquias",          "mal",  "Malaquías"),
    ("Mateo",              "mt",   "Mateo"),
    ("Marcos",             "mr",   "Marcos"),
    ("Lucas",              "lc",   "Lucas"),
    ("Juan",               "jn",   "Juan"),
    ("Hechos",             "hch",  "Hechos"),
    ("Romanos",            "ro",   "Romanos"),
    ("1 Corintios",        "1co",  "1 Corintios"),
    ("2 Corintios",        "2co",  "2 Corintios"),
    ("Galatas",            "ga",   "Gálatas"),
    ("Efesios",            "ef",   "Efesios"),
    ("Filipenses",         "fil",  "Filipenses"),
    ("Colosenses",         "col",  "Colosenses"),
    ("1 Tesalonicenses",   "1ts",  "1 Tesalonicenses"),
    ("2 Tesalonicenses",   "2ts",  "2 Tesalonicenses"),
    ("1 Timoteo",          "1ti",  "1 Timoteo"),
    ("2 Timoteo",          "2ti",  "2 Timoteo"),
    ("Tito",               "tit",  "Tito"),
    ("Filemon",            "flm",  "Filemón"),
    ("Hebreos",            "heb",  "Hebreos"),
    ("Santiago",           "stg",  "Santiago"),
    ("1 Pedro",            "1p",   "1 Pedro"),
    ("2 Pedro",            "2p",   "2 Pedro"),
    ("1 Juan",             "1jn",  "1 Juan"),
    ("2 Juan",             "2jn",  "2 Juan"),
    ("3 Juan",             "3jn",  "3 Juan"),
    ("Judas",              "jud",  "Judas"),
    ("Apocalipsis",        "ap",   "Apocalipsis"),
]

# ---------------------------------------------------------------------------
# Corrections to the source data, applied at build time so the original JSON
# stays as received and every edit is auditable here.
#
# Genesis 33:12 is absent from the source file: chapter 33 holds 19 verses
# numbered 1-11 and 13-20. The RVR1960 text below restores it, and it reads
# correctly in context (Esaú proposes they travel on; Jacob answers in v13
# that the children are tender).
# ---------------------------------------------------------------------------
PATCHES = [
    {
        "book": "Genesis", "chapter": 33, "verse": 12,
        "text": "Y Esaú dijo: Anda, vamos; y yo iré delante de ti.",
        "note": "missing from source JSON",
    },
]

SCHEMA = """
PRAGMA page_size = 4096;

CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE books (
  id            INTEGER PRIMARY KEY,   -- 0..65, canonical order
  slug          TEXT    NOT NULL UNIQUE,
  name          TEXT    NOT NULL,      -- display name, accented
  testament     TEXT    NOT NULL,      -- 'OT' | 'NT'
  chapter_count INTEGER NOT NULL,
  verse_count   INTEGER NOT NULL
);

CREATE TABLE chapters (
  book_id     INTEGER NOT NULL REFERENCES books(id),
  chapter     INTEGER NOT NULL,
  verse_count INTEGER NOT NULL,
  PRIMARY KEY (book_id, chapter)
) WITHOUT ROWID;

CREATE TABLE verses (
  id        INTEGER PRIMARY KEY,   -- book<<24 | chapter<<12 | verse
  book_id   INTEGER NOT NULL REFERENCES books(id),
  chapter   INTEGER NOT NULL,
  verse     INTEGER NOT NULL,
  text      TEXT    NOT NULL,
  -- Folded copy for substring search; same length as `text`, so a match
  -- offset here is a valid UTF-16 offset into `text`.
  text_norm TEXT    NOT NULL
);
CREATE INDEX idx_verses_loc ON verses(book_id, chapter, verse);

-- No FTS index. Search is `text_norm LIKE '%needle%'`, which no index can
-- serve anyway, and which measures 1.5-7 ms across the whole corpus — quicker
-- than the FTS lookup it replaces for most queries. Dropping the index also
-- takes about 2 MB off the bundle.
"""


def pack(book_id, chapter, verse):
    """Verse ID: sorts in canonical order and doubles as the FTS rowid."""
    assert 0 <= book_id < 256, book_id
    assert 0 < chapter < 4096, chapter
    assert 0 < verse < 4096, verse
    return (book_id << 24) | (chapter << 12) | verse


def fail(msg):
    print(f"  FATAL: {msg}", file=sys.stderr)
    fail.count += 1


fail.count = 0


def warn(msg):
    print(f"  warning: {msg}")
    warn.count += 1


warn.count = 0


def apply_patches(data):
    by_name = {b["name"]: b for b in data["books"]}
    for p in PATCHES:
        book = by_name.get(p["book"])
        if book is None:
            fail(f"patch targets unknown book {p['book']!r}")
            continue
        chapter = next((c for c in book["chapters"] if c["chapter"] == p["chapter"]), None)
        if chapter is None:
            fail(f"patch targets unknown chapter {p['book']} {p['chapter']}")
            continue
        nums = [v["verseNumber"] for v in chapter["verses"]]
        if p["verse"] in nums:
            warn(f"patch for {p['book']} {p['chapter']}:{p['verse']} is now "
                 f"redundant - the source already has it; remove it from PATCHES")
            continue
        pos = next((i for i, n in enumerate(nums) if n > p["verse"]), len(nums))
        chapter["verses"].insert(pos, {
            "id": f"patch-{p['book']}-{p['chapter']}-{p['verse']}",
            "verseNumber": p["verse"],
            "text": p["text"],
        })
        print(f"  patched {p['book']} {p['chapter']}:{p['verse']} ({p['note']})")


def validate(data):
    """Structural checks. Anything that would corrupt IDs or lookups is fatal."""
    names = [b["name"] for b in data["books"]]
    expected = [b[0] for b in BOOKS]

    if len(data["books"]) != 66:
        fail(f"expected 66 books, found {len(data['books'])}")
    if names != expected:
        for i, (got, want) in enumerate(zip(names, expected)):
            if got != want:
                fail(f"book {i}: source has {got!r}, BOOKS table expects {want!r}")
                break
        else:
            fail("book list length differs from BOOKS table")

    slugs = [b[1] for b in BOOKS]
    if len(set(slugs)) != len(slugs):
        dupes = {s for s in slugs if slugs.count(s) > 1}
        fail(f"duplicate slugs: {sorted(dupes)}")

    # Testaments must be contiguous (OT then NT) so a scope is an ID range.
    testaments = [b["testament"] for b in data["books"]]
    if testaments != ["OT"] * 39 + ["NT"] * 27:
        fail("testaments are not 39 OT followed by 27 NT")

    for bi, book in enumerate(data["books"]):
        chapters = [c["chapter"] for c in book["chapters"]]
        if chapters != list(range(1, len(chapters) + 1)):
            fail(f"{book['name']}: chapters are not 1..n ({chapters[:5]}...)")
        for ch in book["chapters"]:
            nums = [v["verseNumber"] for v in ch["verses"]]
            if nums != sorted(nums):
                fail(f"{book['name']} {ch['chapter']}: verse numbers out of order")
            if len(set(nums)) != len(nums):
                fail(f"{book['name']} {ch['chapter']}: duplicate verse numbers")
            # A gap means a verse is missing from the source (see PATCHES).
            if nums and nums != list(range(1, len(nums) + 1)):
                missing = sorted(set(range(1, max(nums) + 1)) - set(nums))
                warn(f"{book['name']} {ch['chapter']}: missing verse(s) {missing}")
            for v in ch["verses"]:
                if not v["text"].strip():
                    warn(f"{book['name']} {ch['chapter']}:{v['verseNumber']} is empty")
                if pack(bi, ch["chapter"], v["verseNumber"]) < 0:
                    fail(f"{book['name']} {ch['chapter']}:{v['verseNumber']} unpackable")

                # Highlighting reads match offsets out of `text_norm` and
                # applies them to `text`, so the two must stay in step.
                text = unicodedata.normalize("NFC", v["text"])
                if len(fold(text)) != len(text):
                    fail(f"{book['name']} {ch['chapter']}:{v['verseNumber']}: "
                         f"fold changes length")
                if len(text.encode("utf-16-le")) // 2 != len(text):
                    fail(f"{book['name']} {ch['chapter']}:{v['verseNumber']}: "
                         f"contains a surrogate pair; UTF-16 offsets would shift")


def build(data):
    if os.path.exists(DST):
        os.remove(DST)
    db = sqlite3.connect(DST)
    db.executescript(SCHEMA)

    slug_of = {src: slug for src, slug, _ in BOOKS}
    display_of = {src: name for src, _, name in BOOKS}

    total = 0
    for bi, book in enumerate(data["books"]):
        vcount = sum(len(c["verses"]) for c in book["chapters"])
        db.execute(
            "INSERT INTO books (id, slug, name, testament, chapter_count, verse_count) "
            "VALUES (?,?,?,?,?,?)",
            (bi, slug_of[book["name"]], display_of[book["name"]],
             book["testament"], len(book["chapters"]), vcount))
        for ch in book["chapters"]:
            db.execute(
                "INSERT INTO chapters (book_id, chapter, verse_count) VALUES (?,?,?)",
                (bi, ch["chapter"], len(ch["verses"])))
            rows = []
            for v in ch["verses"]:
                text = unicodedata.normalize("NFC", v["text"])
                rows.append((pack(bi, ch["chapter"], v["verseNumber"]), bi,
                             ch["chapter"], v["verseNumber"], text, fold(text)))
            db.executemany(
                "INSERT INTO verses (id, book_id, chapter, verse, text, text_norm) "
                "VALUES (?,?,?,?,?,?)", rows)
            total += len(ch["verses"])

    src_hash = hashlib.sha256(open(SRC, "rb").read()).hexdigest()[:16]
    for k, v in [("schema_version", SCHEMA_VERSION), ("translation", TRANSLATION),
                 ("verse_count", total), ("book_count", len(data["books"])),
                 ("source_sha256", src_hash), ("patches", len(PATCHES))]:
        db.execute("INSERT INTO meta (key, value) VALUES (?,?)", (k, str(v)))

    db.commit()
    # A bundled database is opened read-only, so it must not want a WAL
    # sidecar it has no permission to create.
    db.execute("PRAGMA journal_mode = DELETE")
    db.execute("VACUUM")
    db.execute("PRAGMA optimize")
    db.commit()
    db.close()
    return total


def report():
    db = sqlite3.connect(f"file:{DST}?mode=ro", uri=True)
    q = lambda s, *a: db.execute(s, a).fetchone()[0]
    print("\nVerification")
    print(f"  books    {q('SELECT count(*) FROM books')}")
    print(f"  chapters {q('SELECT count(*) FROM chapters')}")
    print(f"  verses   {q('SELECT count(*) FROM verses')}")

    checks = [
        ("Génesis 1:1 present",
         q("SELECT count(*) FROM verses WHERE id=?", pack(0, 1, 1)) == 1),
        ("Génesis 33:12 restored",
         q("SELECT count(*) FROM verses WHERE id=?", pack(0, 33, 12)) == 1),
        ("Salmos 119 has 176 verses",
         q("SELECT verse_count FROM chapters WHERE book_id=18 AND chapter=119") == 176),
        ("fold is length-preserving for every verse",
         q("SELECT count(*) FROM verses WHERE length(text) != length(text_norm)") == 0),
        ("'amor' is a substring match (includes 'clamor')",
         q("SELECT count(*) FROM verses WHERE text_norm LIKE '%amor%' "
           "AND text_norm LIKE '%clamor%'") > 0),
        ("'creo' matches accented 'creó'",
         q("SELECT count(*) FROM verses WHERE text_norm LIKE '%creo%'") > 0),
        ("'senor' matches 'Señor'",
         q("SELECT count(*) FROM verses WHERE text_norm LIKE '%senor%'") > 0),
        ("partial word 'jesu' matches",
         q("SELECT count(*) FROM verses WHERE text_norm LIKE '%jesu%'") > 0),
        ("phrase 'en el principio' finds Génesis 1:1",
         q("SELECT count(*) FROM verses WHERE id=? AND text_norm LIKE "
           "'%en el principio%'", pack(0, 1, 1)) == 1),
    ]
    ok = True
    for label, passed in checks:
        print(f"  [{'ok' if passed else 'FAIL'}] {label}")
        ok &= passed

    print("\nSample counts (substring)")
    for term in ["amor", "clamor", "jesus", "jesu", "misericordia", "senor", "j"]:
        n = q("SELECT count(*) FROM verses WHERE text_norm LIKE ?", f"%{term}%")
        print(f"  {term:14s} {n:6d}")
    db.close()
    return ok


def main():
    print(f"sqlite {sqlite3.sqlite_version}")

    print(f"\nReading {os.path.relpath(SRC, ROOT)}")
    with open(SRC, encoding="utf-8") as f:
        data = json.load(f)

    print("Applying patches")
    apply_patches(data)

    print("Validating")
    validate(data)
    if fail.count:
        sys.exit(f"\n{fail.count} fatal problem(s); not writing a database.")
    print(f"  {warn.count} warning(s)")

    print("Building")
    total = build(data)
    size = os.path.getsize(DST)
    print(f"  wrote {os.path.relpath(DST, ROOT)}  "
          f"{total} verses, {size/1e6:.2f} MB "
          f"(JSON source was {os.path.getsize(SRC)/1e6:.2f} MB)")

    if not report():
        sys.exit("\nverification FAILED")
    print("\nOK")


if __name__ == "__main__":
    main()
