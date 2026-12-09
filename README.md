# Hangul Lockscreen

A free, open iOS app that puts Korean vocabulary on your lock screen — learn a
little Korean every time you pick up your phone.

Inspired by paid lock-screen learning apps, but free forever: no subscription,
no account, no ads.

## Concept

- **Word of the day** on your iOS lock screen widget: Hangul, romanization, and meaning
- **Daily example sentences** tailored to your level
- **Light spaced repetition** — mark words as known and the rotation adapts
- **Streaks & progress** to build the habit
- **100% offline** — content ships in the app bundle; no backend required

## Project Structure

```
.
├── App/                    # Main SwiftUI app
├── Widget/                 # WidgetKit lock screen / home screen extension
├── Shared/                 # Content models, daily-word engine, storage
├── Resources/              # Vocabulary JSON content packs
└── project.yml             # XcodeGen project spec
```

## Building

Requires Xcode 15+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
open HangulLockscreen.xcodeproj
```

## Content Licensing

Vocabulary content is curated from open datasets and original material.
See `Resources/CREDITS.md`.

## License

TBD