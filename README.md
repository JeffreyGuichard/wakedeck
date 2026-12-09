# WakeDeck

**Work in progress — name TBD.** A free, open iOS app that puts a daily study
item on your lock screen. Learn a little something every time you pick up
your phone — languages, anatomy, geography, and more.

Inspired by paid lock-screen learning apps, but free forever: no subscription,
no account, no ads.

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

Add a pack by dropping a JSON file into `Resources/packs/` and listing it in
`manifest.json`. The engine is domain-neutral — a "term" can be a word, an
organ, or a landmark.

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