#!/usr/bin/env python3
"""
pack_tool.py — content pipeline for WakeDeck study packs.

Usage:
    pack_tool.py validate              Validate all packs (schema, IDs, manifest)
    pack_tool.py stats                 Show item counts per pack / level / subject
    pack_tool.py new <pack-id> ...     Scaffold a new pack and register it
    pack_tool.py add-item <pack-id>    Append an item (reads JSON from stdin)
    pack_tool.py list                  List packs and their subjects

Exit code is non-zero if validation fails, so this is CI-friendly.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PACKS_DIR = REPO_ROOT / "Resources" / "packs"
MANIFEST_PATH = PACKS_DIR / "manifest.json"

SUBJECTS = {"language", "anatomy", "geography", "general"}
LEVELS = {1, 2, 3, 4}
PACK_ID_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
LANGUAGE_RE = re.compile(r"^[a-z]{2}(-[A-Z]{2,4})?$")

# Fields that must be present and of the right type on every item.
ITEM_REQUIRED = {
    "id": str,
    "term": str,
    "definition": str,
    "level": int,
}
ITEM_OPTIONAL = {
    "pronunciation": str,
    "example": dict,
}
PACK_REQUIRED = {
    "id": str,
    "title": str,
    "subject": str,
    "showsPronunciation": bool,
}
PACK_OPTIONAL = {
    "language": str,
}


class Report:
    def __init__(self):
        self.errors: list[str] = []
        self.warnings: list[str] = []

    def error(self, msg: str):
        self.errors.append(msg)

    def warn(self, msg: str):
        self.warnings.append(msg)

    @property
    def ok(self) -> bool:
        return not self.errors


def load_manifest() -> list[str]:
    if not MANIFEST_PATH.exists():
        raise SystemExit(f"error: manifest not found at {MANIFEST_PATH}")
    with open(MANIFEST_PATH) as f:
        manifest = json.load(f)
    if not isinstance(manifest, list) or not all(isinstance(x, str) for x in manifest):
        raise SystemExit("error: manifest.json must be a list of file names")
    return manifest


def validate_pack_file(file_name: str, report: Report) -> dict | None:
    """Validate one pack file. Returns the parsed pack dict, or None on failure."""
    path = PACKS_DIR / file_name
    if not path.exists():
        report.error(f"{file_name}: file listed in manifest but missing")
        return None

    try:
        with open(path) as f:
            data = json.load(f)
    except json.JSONDecodeError as e:
        report.error(f"{file_name}: invalid JSON ({e})")
        return None

    # Top-level shape
    if not isinstance(data, dict) or set(data.keys()) != {"pack", "items"}:
        report.error(f"{file_name}: must contain exactly 'pack' and 'items' keys")
        return None
    pack, items = data["pack"], data["items"]
    if not isinstance(items, list) or not items:
        report.error(f"{file_name}: 'items' must be a non-empty list")
        return None

    # Pack metadata
    for key, typ in PACK_REQUIRED.items():
        if key not in pack:
            report.error(f"{file_name}: pack missing required key '{key}'")
        elif not isinstance(pack[key], typ) or isinstance(pack[key], bool) != (typ is bool):
            report.error(f"{file_name}: pack '{key}' must be {typ.__name__}")
    for key in pack:
        if key not in PACK_REQUIRED and key not in PACK_OPTIONAL:
            report.warn(f"{file_name}: unknown pack key '{key}' (ignored by the app)")

    pack_id = pack.get("id", "")
    if pack_id and not PACK_ID_RE.match(pack_id):
        report.error(f"{file_name}: pack id '{pack_id}' must be lowercase "
                     "alphanumerics with dashes (e.g. 'ko-a1')")

    subject = pack.get("subject")
    if subject is not None and subject not in SUBJECTS:
        report.error(f"{file_name}: unknown subject '{subject}' "
                     f"(must be one of {sorted(SUBJECTS)})")

    language = pack.get("language")
    if language is not None:
        if subject != "language":
            report.warn(f"{file_name}: 'language' set on a non-language pack")
        if not LANGUAGE_RE.match(language):
            report.error(f"{file_name}: language '{language}' should be an ISO 639 "
                         "code like 'es' or 'ko'")
    if subject == "language" and language is None:
        report.error(f"{file_name}: language packs must set 'language'")

    # File name should match pack id
    if pack_id and path.stem != pack_id:
        report.warn(f"{file_name}: file name does not match pack id '{pack_id}' "
                    f"(expected '{pack_id}.json')")

    # Items
    seen_ids: set[str] = set()
    for n, item in enumerate(items, start=1):
        where = f"{file_name} item #{n}"
        if not isinstance(item, dict):
            report.error(f"{where}: not an object")
            continue
        item_id = item.get("id", "?")
        where = f"{file_name}:{item_id}"

        for key, typ in ITEM_REQUIRED.items():
            if key not in item:
                report.error(f"{where}: missing required key '{key}'")
            elif not isinstance(item[key], typ) or (typ is int and isinstance(item[key], bool)):
                report.error(f"{where}: '{key}' must be {typ.__name__}")
        for key in item:
            if key not in ITEM_REQUIRED and key not in ITEM_OPTIONAL:
                report.warn(f"{where}: unknown item key '{key}' (ignored by the app)")

        if "id" in item:
            if not isinstance(item["id"], str) or not item["id"]:
                report.error(f"{where}: 'id' must be a non-empty string")
            elif item["id"] in seen_ids:
                report.error(f"{where}: duplicate item id within pack")
            seen_ids.add(item["id"])
            if pack_id and not item["id"].startswith(pack_id + "-"):
                report.error(f"{where}: item id should start with '{pack_id}-' "
                             "(prefix with the pack id to avoid collisions)")

        if "term" in item and isinstance(item["term"], str):
            if not item["term"].strip():
                report.error(f"{where}: 'term' must not be blank")
            elif item["term"].strip().upper() == "TODO":
                report.error(f"{where}: placeholder content ('TODO') — replace before committing")
            if len(item["term"]) > 60:
                report.warn(f"{where}: very long term ({len(item['term'])} chars) — "
                            "may not fit the lock screen widget")

        if "definition" in item and isinstance(item["definition"], str):
            if not item["definition"].strip():
                report.error(f"{where}: 'definition' must not be blank")
            elif item["definition"].strip().upper() == "TODO":
                report.error(f"{where}: placeholder content ('TODO') — replace before committing")
            if len(item["definition"]) > 120:
                report.warn(f"{where}: very long definition ({len(item['definition'])} chars)")

        if "level" in item and item["level"] not in LEVELS:
            report.error(f"{where}: level must be one of {sorted(LEVELS)}")

        if "pronunciation" in item and item["pronunciation"] is None:
            report.warn(f"{where}: 'pronunciation' is null — omit the key entirely "
                        "instead (null is allowed but noisy)")

        if "example" in item and item["example"] is not None:
            ex = item["example"]
            if not isinstance(ex, dict) or not {"text", "translation"} <= set(ex.keys()):
                report.error(f"{where}: 'example' must have 'text' and 'translation'")

        # Pack-level consistency
        shows = pack.get("showsPronunciation")
        if shows is False and item.get("pronunciation"):
            report.warn(f"{where}: pack says showsPronunciation=false but item "
                        "has a pronunciation")

    return data


def cmd_validate(_args) -> int:
    report = Report()
    manifest = load_manifest()

    # Every pack file on disk must be in the manifest, and vice versa.
    on_disk = {p.name for p in PACKS_DIR.glob("*.json") if p.name != "manifest.json"}
    for name in sorted(on_disk - set(manifest)):
        report.error(f"{name}: exists on disk but is not listed in manifest.json")
    for name in manifest:
        if name not in on_disk:
            report.error(f"{name}: listed in manifest but missing on disk")

    seen_pack_ids: set[str] = set()
    seen_item_ids: dict[str, str] = {}
    total = 0
    for name in manifest:
        data = validate_pack_file(name, report)
        if data is None:
            continue
        pack_id = data["pack"]["id"]
        if pack_id in seen_pack_ids:
            report.error(f"{name}: duplicate pack id '{pack_id}'")
        seen_pack_ids.add(pack_id)
        for item in data["items"]:
            item_id = item.get("id")
            if item_id in seen_item_ids:
                report.error(f"{name}:{item_id}: duplicate item id "
                             f"(also in {seen_item_ids[item_id]})")
            else:
                seen_item_ids[item_id] = name
            total += 1

    for w in report.warnings:
        print(f"warning: {w}")
    for e in report.errors:
        print(f"error: {e}")

    if report.ok:
        print(f"✓ {len(seen_pack_ids)} packs, {total} items — all valid")
        return 0
    print(f"✗ {len(report.errors)} error(s), {len(report.warnings)} warning(s)")
    return 1


def cmd_stats(_args) -> int:
    manifest = load_manifest()
    print(f"{'PACK':<22} {'SUBJECT':<10} {'ITEMS':>5}  LEVELS")
    grand_total = 0
    for name in manifest:
        with open(PACKS_DIR / name) as f:
            data = json.load(f)
        items = data["items"]
        grand_total += len(items)
        levels = {}
        for item in items:
            levels[item["level"]] = levels.get(item["level"], 0) + 1
        level_str = " ".join(f"L{l}:{c}" for l, c in sorted(levels.items()))
        print(f"{data['pack']['id']:<22} {data['pack']['subject']:<10} "
              f"{len(items):>5}  {level_str}")
    print(f"\nTotal: {grand_total} items across {len(manifest)} packs")
    return 0


def cmd_new(args) -> int:
    report = Report()
    if not PACK_ID_RE.match(args.pack_id):
        print(f"error: pack id '{args.pack_id}' must be lowercase alphanumerics "
              "with dashes (e.g. 'ko-a1')")
        return 1

    file_name = f"{args.pack_id}.json"
    path = PACKS_DIR / file_name
    if path.exists():
        print(f"error: {file_name} already exists")
        return 1

    manifest = load_manifest()
    if file_name in manifest:
        print(f"error: {file_name} already in manifest")
        return 1

    pack = {
        "pack": {
            "id": args.pack_id,
            "title": args.title,
            "subject": args.subject,
            "language": args.language,
            "showsPronunciation": args.subject == "language",
        },
        "items": [
            {
                "id": f"{args.pack_id}-001",
                "term": "TODO",
                "definition": "TODO",
                "level": 1,
                **({"example": {"text": "TODO", "translation": "TODO"}}
                   if args.subject == "language" else {}),
            }
        ],
    }
    if args.subject != "language":
        pack["pack"]["language"] = None

    with open(path, "w") as f:
        json.dump(pack, f, indent=2, ensure_ascii=False)
        f.write("\n")

    manifest.append(file_name)
    with open(MANIFEST_PATH, "w") as f:
        json.dump(manifest, f, indent=2)
        f.write("\n")

    print(f"Created {path.relative_to(REPO_ROOT)} and added it to the manifest.")
    print("Run 'pack_tool.py validate' after filling in real content "
          "(the TODO placeholder will fail validation).")
    return 0


def cmd_add_item(args) -> int:
    path = PACKS_DIR / f"{args.pack_id}.json"
    if not path.exists():
        print(f"error: pack '{args.pack_id}' not found")
        return 1

    try:
        item = json.load(sys.stdin)
    except json.JSONDecodeError as e:
        print(f"error: stdin is not valid JSON ({e})")
        return 1

    with open(path) as f:
        data = json.load(f)

    pack_id = data["pack"]["id"]
    if not str(item.get("id", "")).startswith(pack_id + "-"):
        print(f"error: item id must start with '{pack_id}-'")
        return 1
    if any(i["id"] == item["id"] for i in data["items"]):
        print(f"error: item id '{item['id']}' already exists in this pack")
        return 1

    # Insert after the last item with the same numeric suffix order: just append.
    data["items"].append(item)
    with open(path, "w") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")

    print(f"Added '{item['id']}' to {args.pack_id}.")
    return cmd_validate(args)


GENERATED_INTENTS_PATH = REPO_ROOT / "Shared" / "PackChoices.generated.swift"


def swift_case_name(pack_id: str) -> str:
    """'es-a1' -> 'esA1', 'anatomy-basics' -> 'anatomyBasics'."""
    parts = pack_id.split("-")
    return parts[0] + "".join(p.title() for p in parts[1:])


def cmd_gen_intents(_args) -> int:
    """Generate the AppEnum + WidgetConfigurationIntent used by the widget's
    per-instance pack picker. Re-run after adding/removing packs."""
    manifest = load_manifest()
    cases = []  # (swift_case, pack_id, title)
    seen: dict[str, str] = {}
    for name in manifest:
        with open(PACKS_DIR / name) as f:
            data = json.load(f)
        pack = data["pack"]
        case = swift_case_name(pack["id"])
        if case in seen:
            print(f"error: pack ids '{seen[case]}' and '{pack['id']}' both map to "
                  f"Swift case '{case}'")
            return 1
        seen[case] = pack["id"]
        cases.append((case, pack["id"], pack["title"]))

    case_decls = "    case all\n" + "".join(
        f'    case {case} = {json.dumps(pack_id)}\n' for case, pack_id, _ in cases
    )
    display_entries = '        .all: "All packs (daily rotation)",\n' + "".join(
        f"        .{case}: {json.dumps(title)},\n" for case, _, title in cases
    )

    source = f"""// GENERATED FILE — do not edit.
// Regenerate with: python3 tools/pack_tool.py gen-intents

import AppIntents
import Foundation

/// Widget configuration choices, one per study pack (plus \"all packs\").
enum PackChoice: String, AppEnum, CaseIterable, Identifiable {{
{case_decls}
    var id: String {{ rawValue }}

    /// The study pack id this choice maps to, or nil for \"all packs\".
    var packID: String? {{
        self == .all ? nil : rawValue
    }}

    static var typeDisplayRepresentation: TypeDisplayRepresentation = \"Study Pack\"

    static var caseDisplayRepresentations: [PackChoice: DisplayRepresentation] = [
{display_entries}    ]
}}

/// Per-widget configuration: choose which pack this widget instance shows.
struct PackSelectionIntent: WidgetConfigurationIntent {{
    static var title: LocalizedStringResource = \"Study Pack\"
    static var description = IntentDescription(\"Pick the study pack for this widget.\")

    @Parameter(title: \"Study Pack\", default: .all)
    var pack: PackChoice
}}
"""

    with open(GENERATED_INTENTS_PATH, "w") as f:
        f.write(source)
    print(f"Wrote {GENERATED_INTENTS_PATH.relative_to(REPO_ROOT)} "
          f"({len(cases)} packs + 'all')")
    return 0


def cmd_list(_args) -> int:
    manifest = load_manifest()
    for name in manifest:
        with open(PACKS_DIR / name) as f:
            data = json.load(f)
        p = data["pack"]
        lang = f" [{p['language']}]" if p.get("language") else ""
        print(f"{p['id']:<22} {p['subject']:<10}{lang:<6} {p['title']} "
              f"({len(data['items'])} items)")
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("validate", help="validate all packs").set_defaults(fn=cmd_validate)
    sub.add_parser("stats", help="show pack/item statistics").set_defaults(fn=cmd_stats)
    sub.add_parser("list", help="list packs").set_defaults(fn=cmd_list)
    sub.add_parser("gen-intents",
                   help="regenerate Shared/PackChoices.generated.swift for the "
                        "widget pack picker").set_defaults(fn=cmd_gen_intents)

    p_new = sub.add_parser("new", help="scaffold a new pack")
    p_new.add_argument("pack_id", help="e.g. ko-a1, chemistry-101")
    p_new.add_argument("--title", required=True)
    p_new.add_argument("--subject", required=True, choices=sorted(SUBJECTS))
    p_new.add_argument("--language", help="ISO 639 code (language packs only)")
    p_new.set_defaults(fn=cmd_new)

    p_add = sub.add_parser("add-item", help="append an item (JSON on stdin)")
    p_add.add_argument("pack_id")
    p_add.set_defaults(fn=cmd_add_item)

    args = parser.parse_args()
    sys.exit(args.fn(args))


if __name__ == "__main__":
    main()