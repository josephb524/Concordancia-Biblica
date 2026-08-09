#!/usr/bin/env python3
"""Minimal editor for this project's .pbxproj.

Xcode's project file is hand-edited rarely enough that pulling in the
`xcodeproj` gem isn't worth it, but often enough during a refactor that doing
it by hand invites mistakes. This covers exactly the operations we need:
adding and removing file references, creating groups, and linking system
libraries.

Usage:
    pbxproj.py add <path> [--group GROUP] [--phase sources|resources|none]
    pbxproj.py remove <name>
    pbxproj.py add-group <name> [--parent PARENT]
    pbxproj.py link <libname.tbd>
    pbxproj.py list

Paths are relative to the repository root. Group names are the display names
shown in Xcode's navigator; a group is created under --parent if missing.
"""

import argparse
import os
import random
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBXPROJ = os.path.join(ROOT, "Concordancia Biblica.xcodeproj", "project.pbxproj")

# Xcode's file-type strings, keyed by extension.
FILE_TYPES = {
    ".swift": "sourcecode.swift",
    ".json": "text.json",
    ".plist": "text.plist",
    ".xcprivacy": "text.plist.xml",
    ".storyboard": "file.storyboard",
    ".xcassets": "folder.assetcatalog",
    ".sqlite": "file",
    ".db": "file",
    ".xcstrings": "text.json.xcstrings",
    ".md": "net.daringfireball.markdown",
    ".entitlements": "text.plist.entitlements",
    ".tbd": "sourcecode.text-based-dylib-definition",
}

# Which build phase a file belongs in when --phase is not given.
DEFAULT_PHASE = {
    ".swift": "sources",
    ".json": "resources",
    ".xcprivacy": "resources",
    ".storyboard": "resources",
    ".xcassets": "resources",
    ".sqlite": "resources",
    ".db": "resources",
    ".xcstrings": "resources",
}


def load():
    with open(PBXPROJ, encoding="utf-8") as f:
        return f.read()


def save(text):
    with open(PBXPROJ, "w", encoding="utf-8") as f:
        f.write(text)


def new_id(text):
    """A 24-hex-char object ID that doesn't collide with an existing one."""
    while True:
        oid = "".join(random.choice("0123456789ABCDEF") for _ in range(24))
        if oid not in text:
            return oid


def section(text, name):
    """Return (start, end) character offsets of a PBX section's body."""
    begin = text.index(f"/* Begin {name} section */") + len(f"/* Begin {name} section */")
    end = text.index(f"/* End {name} section */")
    return begin, end


def insert_into_section(text, name, line):
    begin, end = section(text, name)
    return text[:end] + line + text[end:]


def find_group_id(text, name):
    """Object ID of a PBXGroup by its display name (or the root group)."""
    if name in (None, "", "<root>"):
        m = re.search(r"mainGroup = ([0-9A-F]{24});", text)
        return m.group(1)
    # Groups appear as:  ID /* Name */ = {\n\t\t\tisa = PBXGroup;
    for m in re.finditer(r"([0-9A-F]{24}) /\* (.+?) \*/ = \{\s*\n\s*isa = PBXGroup;", text):
        if m.group(2) == name:
            return m.group(1)
    return None


def definition_offset(text, oid):
    """Offset of an object's *definition*, not its first mention.

    An object ID appears in its parent's children/files list before the object
    itself is defined, so anchoring on the first occurrence appends to the
    wrong list. Definitions are the only place the ID is followed by `= {`.
    """
    m = re.search(re.escape(oid) + r"(?: /\* [^*]*? \*/)? = \{", text)
    if not m:
        raise KeyError(f"no definition for object {oid}")
    return m.start()


def append_to_list(text, oid, list_name, entry):
    """Append `entry` to a named list inside the object defined by `oid`."""
    i = definition_offset(text, oid)
    j = text.index(list_name + " = (", i)
    k = text.index(");", j)
    return text[:k] + f"\t\t\t\t{entry},\n\t\t\t" + text[k:]


def add_to_group(text, group_id, entry):
    return append_to_list(text, group_id, "children", entry)


def phase_id(text, isa):
    m = re.search(r"([0-9A-F]{24}) /\* \w+ \*/ = \{\s*\n\s*isa = " + isa + ";", text)
    return m.group(1) if m else None


def add_to_phase(text, isa, entry):
    return append_to_list(text, phase_id(text, isa), "files", entry)


def cmd_add(args):
    text = load()
    rel = args.path.replace("\\", "/")
    name = os.path.basename(rel)
    ext = os.path.splitext(name)[1]

    if not os.path.exists(os.path.join(ROOT, rel)):
        sys.exit(f"error: {rel} does not exist on disk")
    if re.search(r"/\* %s \*/ = \{isa = PBXFileReference" % re.escape(name), text):
        print(f"skip: {name} already referenced")
        return

    phase = args.phase or DEFAULT_PHASE.get(ext, "none")
    ftype = FILE_TYPES.get(ext, "file")

    group = args.group or os.path.basename(os.path.dirname(rel)) or None
    gid = find_group_id(text, group)
    if gid is None:
        sys.exit(f"error: no group named {group!r}; create it with add-group first")

    fid = new_id(text)
    text = insert_into_section(
        text, "PBXFileReference",
        f'\t\t{fid} /* {name} */ = {{isa = PBXFileReference; '
        f'lastKnownFileType = {ftype}; path = "{name}"; sourceTree = "<group>"; }};\n')
    text = add_to_group(text, gid, f"{fid} /* {name} */")

    if phase != "none":
        isa = {"sources": "PBXSourcesBuildPhase",
               "resources": "PBXResourcesBuildPhase"}[phase]
        label = {"sources": "Sources", "resources": "Resources"}[phase]
        bid = new_id(text)
        text = insert_into_section(
            text, "PBXBuildFile",
            f'\t\t{bid} /* {name} in {label} */ = {{isa = PBXBuildFile; '
            f'fileRef = {fid} /* {name} */; }};\n')
        text = add_to_phase(text, isa, f"{bid} /* {name} in {label} */")

    save(text)
    print(f"added {rel}  group={group}  phase={phase}")


def cmd_remove(args):
    text = load()
    name = args.name
    ids = set(re.findall(r"([0-9A-F]{24}) /\* %s \*/" % re.escape(name), text))
    ids |= set(re.findall(r"([0-9A-F]{24}) /\* %s in \w+ \*/" % re.escape(name), text))
    if not ids:
        print(f"skip: {name} not referenced")
        return
    kept = []
    for line in text.splitlines(keepends=True):
        if any(i in line for i in ids):
            continue
        kept.append(line)
    save("".join(kept))
    print(f"removed {name} ({len(ids)} object(s))")


def cmd_add_group(args):
    text = load()
    if find_group_id(text, args.name):
        print(f"skip: group {args.name} exists")
        return
    parent = find_group_id(text, args.parent)
    if parent is None:
        sys.exit(f"error: no parent group {args.parent!r}")
    gid = new_id(text)
    text = insert_into_section(
        text, "PBXGroup",
        f"\t\t{gid} /* {args.name} */ = {{\n"
        f"\t\t\tisa = PBXGroup;\n"
        f"\t\t\tchildren = (\n"
        f"\t\t\t);\n"
        f'\t\t\tpath = "{args.name}";\n'
        f'\t\t\tsourceTree = "<group>";\n'
        f"\t\t}};\n")
    text = add_to_group(text, parent, f"{gid} /* {args.name} */")
    save(text)
    print(f"added group {args.name} under {args.parent}")


def cmd_link(args):
    """Add a system library (e.g. libsqlite3.tbd) to Link Binary With Libraries."""
    text = load()
    name = args.lib
    if f"/* {name} */" in text:
        print(f"skip: {name} already linked")
        return
    fid = new_id(text)
    text = insert_into_section(
        text, "PBXFileReference",
        f'\t\t{fid} /* {name} */ = {{isa = PBXFileReference; '
        f'lastKnownFileType = sourcecode.text-based-dylib-definition; '
        f'name = {name}; path = usr/lib/{name}; sourceTree = SDKROOT; }};\n')
    bid = new_id(text)
    text = insert_into_section(
        text, "PBXBuildFile",
        f'\t\t{bid} /* {name} in Frameworks */ = {{isa = PBXBuildFile; '
        f'fileRef = {fid} /* {name} */; }};\n')
    text = add_to_phase(text, "PBXFrameworksBuildPhase", f"{bid} /* {name} in Frameworks */")
    root = find_group_id(text, None)
    text = add_to_group(text, root, f"{fid} /* {name} */")
    save(text)
    print(f"linked {name}")


def cmd_list(args):
    text = load()
    print("Groups:")
    for m in re.finditer(r"([0-9A-F]{24}) /\* (.+?) \*/ = \{\s*\n\s*isa = PBXGroup;", text):
        print(f"  {m.group(2)}")
    for isa, label in (("PBXSourcesBuildPhase", "Sources"),
                       ("PBXResourcesBuildPhase", "Resources"),
                       ("PBXFrameworksBuildPhase", "Frameworks")):
        print(f"{label}:")
        i = definition_offset(text, phase_id(text, isa))
        j = text.index("files = (", i)
        k = text.index(");", j)
        for line in text[j:k].splitlines():
            m = re.search(r"/\* (.+?) in %s \*/" % label, line)
            if m:
                print(f"  {m.group(1)}")


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)

    a = sub.add_parser("add"); a.add_argument("path")
    a.add_argument("--group"); a.add_argument("--phase", choices=["sources", "resources", "none"])
    a.set_defaults(func=cmd_add)

    r = sub.add_parser("remove"); r.add_argument("name"); r.set_defaults(func=cmd_remove)

    g = sub.add_parser("add-group"); g.add_argument("name")
    g.add_argument("--parent", default="Concordancia Biblica"); g.set_defaults(func=cmd_add_group)

    l = sub.add_parser("link"); l.add_argument("lib"); l.set_defaults(func=cmd_link)

    sub.add_parser("list").set_defaults(func=cmd_list)

    args = p.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
