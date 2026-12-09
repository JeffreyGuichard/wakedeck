# AGENTS.md — Context for AI Coding Agents

This file gives AI agents (and newcomers) the context needed to work on
WakeDeck effectively. Read it before making changes. For build instructions
see [DEVELOPERS.md](DEVELOPERS.md).

## What this project is

**WakeDeck** (name TBD) — a free iOS app that shows one daily study item on
the lock screen via a WidgetKit widget. Inspired by paid apps like Daily
Hangul; the differentiator is that it's free, offline, backend-free, and
supports multiple interchangeable "study packs" (languages and knowledge
domains like anatomy/geography).

- Repo: https://github.com/JeffreyGuichard/wakedeck
- Owner: Jeffrey Guichard (GitHub: `JeffreyGuichard`)
- Swift / SwiftUI / WidgetKit, iOS 17+, XcodeGen for project generation
- Two Xcode targets: `WakeDeck` (app) and `WakeDeckWidget` (app extension),
  sharing everything in `Shared/` and `Resources/`

## Golden rules

1. **Never edit `WakeDeck.xcodeproj`** — it is generated. Edit `project.yml`
   and run `xcodegen generate`. The `.xcodeproj` is gitignored.
2. **`Shared/` compiles into both targets.** No UIKit-only or app-lifecycle
   assumptions there. Both targets get their own copy of `Resources/`.
3. **No backend, no network.** Content is bundled JSON; the widget's card is
   a deterministic slot-based pick (`CardEngine`) so widget and app surfaces
   agree independently. Preserve this property when changing `CardEngine`.
4. **Run `python3 tools/pack_tool.py validate` before committing any content
   change.** CI enforces it, but catch it locally first.
5. **Content licensing matters.** Never copy content from Daily Hangul or
   other paid apps. New datasets must be recorded in `Resources/CREDITS.md`
   with their license before use.
6. **One widget, globally configured.** The product is a single
   "WakeDeck Card" widget whose content (pack or all-pack rotation) and
   cadence (Daily/Hourly) are set on the dedicated Widget config screen
   (`App/WidgetConfigView.swift`, Settings → Widget) — not per widget
   instance. The old Study Packs toggles were removed with it. A per-widget App Intents picker and the old "Today" tab/Daily
   Word+Example widget pair were both built and deliberately removed. Don't
   re-add per-instance widget configuration or a Today screen without
   explicit discussion with the maintainer.

## Architecture in 30 seconds

```
Resources/packs/*.json + manifest.json
        │ PackStore (decodes at first access; App Group-free, read-only)
        ▼
CardEngine.currentCard(level:knownIDs:activePackIDs:cadence:)
        │ slot = day (daily) or day*24+hour (hourly);
        │ pack = active[slot % count], item = FNV-1a hash within pack,
        │ skipping known items
        ▼
Widget (CardProvider, single kind "Card")
ProgressStore (UserDefaults in App Group "group.com.jeffreyguichard.wakedeck")
holds: level, knownItemIDs, activePackIDs, showsPronunciation, streak,
widgetPackID, widgetCadence
```

- **Data model** (`Shared/StudyPack.swift`): `StudyPack` (id, title, Subject,
  language?, showsPronunciation) + `StudyItem` (id, term, pronunciation?,
  definition, level 1–4, example? {text, translation?}). Field names are
  domain-neutral on purpose — a "term" can be a word, an organ, or a landmark.
- **Widget** (`Widget/CardWidget.swift`): one kind (`Card`), globally
  configured via Settings (pack or rotation, Daily/Hourly cadence),
  `StaticConfiguration` + boundary reload policy.
  Families: accessoryRectangular / systemSmall / systemMedium.
  App has two tabs only: Study (Browse → PackDetailView → StudyView) and
  Settings — there is no Today screen.
- **Level semantics**: 1–4 map to CEFR for language packs, plain difficulty
  for knowledge packs.

## Environment notes (this machine)

- Xcode 27.x at `/Applications/Xcode.app`; license accepted.
- `xcodegen` installed via Homebrew.
- No `timeout` command on macOS (use `gtimeout` from coreutils or background
  + `sleep`).
- Simulator used for testing: iPhone 18 Pro, UDID
  `152304EA-E720-4113-A1AD-D34090B44DEC` (may change — list with
  `xcrun simctl list devices available`).

## Build / test loops agents should use

```sh
# Regenerate project after ANY change to project.yml or new source files
xcodegen generate

# Build (app scheme also builds+embeds the widget)
xcodebuild -project WakeDeck.xcodeproj -scheme WakeDeck \
  -destination 'generic/platform=iOS Simulator' -configuration Debug \
  CODE_SIGNING_ALLOWED=NO build

# Runtime verification in simulator (see DEVELOPERS.md for full block)
xcrun simctl install <udid> <app.path>
xcrun simctl launch <udid> com.jeffreyguichard.wakedeck
xcrun simctl io <udid> screenshot /tmp/shot.png   # then read the PNG
```

Always verify content changes with `python3 tools/pack_tool.py validate`.

## Known pitfalls (read before debugging weirdness)

1. **Zero packs loaded / "Nothing to Study"**: check the manifest-extension
   handling in `PackStore.load()` — manifest entries are full filenames
   (`"es-a1.json"`); the extension must be stripped before Bundle lookup.
   Use `NSLog` + `xcrun simctl spawn <udid> log show` to debug (`print()`
   doesn't reach simulator logs).
2. **Widget missing from gallery**: confirm `PlugIns/WakeDeckWidget.appex`
   exists inside the built `.app` (app target needs
   `dependencies: [{target: WakeDeckWidget, embed: true}]`), then do a clean
   `simctl uninstall` + reinstall + one app launch.
3. **WidgetKit config APIs**: `StaticConfiguration` (ours), `IntentConfiguration`
   (legacy Intents/INIntent — do not use), `AppIntentConfiguration` (App
   Intents). Mixing them produces confusing conformance errors.
4. **Swift gotchas already hit once**: `Button { } { }` needs `label:`;
   caseless enums can't hold stored properties (use `final class` for
   singletons); `.onAppear(refresh)` needs `.onAppear { refresh() }`.
5. **Swift Codable is strict**: `StudyItem.level` is a non-optional enum —
   a missing/invalid level in JSON fails the whole pack decode, and
   `PackStore` silently skips failed packs (`try?`). If a pack stops
   appearing, validate its JSON first.
6. **Xcode license blocks git** after Xcode installs/updates:
   `sudo xcodebuild -license accept`, or use
   `DEVELOPER_DIR=/Library/Developer/CommandLineTools git …` as a stopgap.

## Content pipeline

`tools/pack_tool.py` (stdlib-only Python, single file):

- `validate` — schema, unique pack-prefixed item ids, levels, manifest
  consistency, TODO placeholders, length warnings. Non-zero exit = fail.
- `stats`, `list` — reporting.
- `new <pack-id> --title … --subject … [--language xx]` — scaffold + manifest.
- `add-item <pack-id>` — item JSON on stdin; auto-validates after adding.

Pack ids are kebab-case; item ids must start with `<pack-id>-`. Subjects:
`language`, `anatomy`, `geography`, `general` (extend `Subject` in Swift AND
`SUBJECTS` in pack_tool.py together when adding one).

CI: `.github/workflows/validate.yml` runs validate+stats on changes to
`Resources/packs/**` and `tools/pack_tool.py`.

## Current state (as of this writing)

- 4 packs / 40 items: `es-a1`, `ko-a1`, `anatomy-basics`, `geography-basics`
  — every item has an example sentence; language packs also have translations.
- Self-paced study shipped: Browse → pack detail → StudyView with Reveal/
  Next/Finish, per-pack bookmarks, studied counts, in-order/shuffle passes
  (21+ tests in WakeDeckTests).
- Single configurable widget shipped: `CardEngine` (Daily/Hourly/5–30 min
  cadences, multi-select pack rotation), configured on the dedicated Widget
  screen with live preview (`App/WidgetConfigView.swift`); Today tab, the
  Daily Word/Example widget pair, and the Settings pack toggles removed
  (48 tests total). Widget timelines are BATCHED (TimelineScheduler +
  WidgetRefresh.reloadCard()) so fast cadences don't hammer the provider.
- Widget Reveal/Next shipped: App Intent buttons (Shared/WidgetIntents.swift),
  tap-to-reveal setting, day-scoped manual advance walking the eligible pool
  in bundled order, reveal bound to slot+card. Real-device acceptance checks
  (VoiceOver, DST, fixed-clock matrix) still pending.
- Not yet done: widget Reveal/Next buttons (plan: "Timed rotation" doc),
  Korean path content/lessons, daily local notification, onboarding, audio
  pronunciation, App Store assets/name, Android.

## Conventions

- Commits: imperative mood, explain the *why* in the body; the repo history
  is fairly verbose and intentionally so (bugs are recorded with fixes).
- Branch: work on `main` (solo project). Push after each verified change.
- Never commit generated `.xcodeproj`, `DerivedData`, or screenshots.
- Study logic belongs in `Shared/StudyProgress.swift`-style pure functions
  (RNG injected); cover new logic with XCTest in `WakeDeckTests/` and run
  `xcodebuild test -scheme WakeDeck -destination 'platform=iOS Simulator,…'`
  before committing.
- In-app study (Browse → pack detail → StudyView) uses per-pack
  `PackProgress` (studiedIDs, bookmark, passOrder) — separate from the global
  `knownItemIDs` and from the widget's daily rotation. Studying a pack does
  NOT add it to the widget rotation.
- Keep `Shared/` dependency-free (Foundation only + SwiftUI where needed).