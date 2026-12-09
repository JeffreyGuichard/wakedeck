# WakeDeck

**Work in progress — name TBD.** A free, open iOS app that puts a daily study
item on your lock screen. Learn a little something every time you pick up
your phone — languages, anatomy, geography, and more.

Inspired by paid lock-screen learning apps, but free forever: no subscription,
no account, no ads.

- **[DEVELOPERS.md](DEVELOPERS.md)** — build, run, and extend guide
- **[AGENTS.md](AGENTS.md)** — context for AI coding agents

## Concept

- **Daily study item** on your iOS lock screen widget — one glance, one lesson
- **Study packs**: language packs (Spanish, Korean, ...) and knowledge packs
  (Basic Anatomy, Geography Basics, ...)
- **Combine packs**: enable several and the daily item rotates across them
- **Light spaced repetition** — mark items as known and the rotation adapts
- **Streaks & progress** to build the habit
- **100% offline** — content ships in the app bundle; no backend required

## Project Structure

```
.
├── App/                    # Main SwiftUI app
├── Widget/                 # WidgetKit lock screen / home screen extension
├── Shared/                 # Pack models, daily-item engine, storage
├── Resources/packs/        # Study pack JSON files + manifest
└── project.yml             # XcodeGen project spec
```

## Study Packs

Each pack is a JSON file with metadata and items:

```json
{
  "pack": { "id": "es-a1", "title": "Spanish A1", "subject": "language",
            "language": "es", "showsPronunciation": true },
  "items": [
    { "id": "es-a1-001", "term": "hola", "pronunciation": "[ˈola]",
      "definition": "hello", "level": 1,
      "example": { "text": "¡Hola!", "translation": "Hello!" } }
  ]
}
```

Add a pack with the content tool (it creates the file and registers it in
`manifest.json`). The engine is domain-neutral — a "term" can be a word, an
organ, or a landmark.

## Content Pipeline

`tools/pack_tool.py` validates and manages study packs (stdlib Python only):

```sh
python3 tools/pack_tool.py validate   # schema, IDs, manifest consistency
python3 tools/pack_tool.py stats      # item counts per pack/level
python3 tools/pack_tool.py list       # list packs

# Scaffold a new pack:
python3 tools/pack_tool.py new chemistry-101 --title "Chemistry 101" --subject general

# Append an item (JSON on stdin), then it re-validates automatically:
echo '{"id":"es-a1-011","term":"camino","pronunciation":"[kaˈmino]",
       "definition":"road; way","level":2}' | python3 tools/pack_tool.py add-item es-a1
```

Validation rules enforced: required fields and types, unique item ids prefixed
with the pack id, levels 1–4, manifest/disk consistency, no placeholder
content, and widget-friendly length warnings. A GitHub Action runs
`validate` on every push that touches `Resources/packs/`.

## Building

Requires Xcode 15+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
open WakeDeck.xcodeproj
```

## Content Licensing

Vocabulary content is curated from open datasets and original material.
See `Resources/CREDITS.md`.

## License

TBD