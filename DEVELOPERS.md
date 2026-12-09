# WakeDeck — Developer Guide

This document covers how to build, run, and extend WakeDeck. For the product
concept, see [README.md](README.md). For AI-assisted development context, see
[AGENTS.md](AGENTS.md).

## Requirements

| Tool | Version | Notes |
|---|---|---|
| Xcode | 15+ (developed on 27.x) | Must have accepted the license: `sudo xcodebuild -license accept` |
| XcodeGen | 2.x (`brew install xcodegen`) | The `.xcodeproj` is generated, never edited |
| Python | 3.9+ | Content tooling only, stdlib only — no pip installs |
| iOS | 17.0+ | Deployment target; required for `containerBackground(for: .widget)` |

## First build

```sh
git clone https://github.com/JeffreyGuichard/wakedeck.git
cd wakedeck
xcodegen generate
open WakeDeck.xcodeproj
```

Set your signing team under each target (WakeDeck and WakeDeckWidget), then
run on a simulator or device. **The app must be launched at least once** before
the widget extension registers with iOS.

### CLI-only build (no Xcode GUI)

```sh
xcodegen generate
xcodebuild -project WakeDeck.xcodeproj -scheme WakeDeck \
  -destination 'generic/platform=iOS Simulator' -configuration Debug \
  CODE_SIGNING_ALLOWED=NO build
```

Building the `WakeDeck` scheme builds and embeds the widget extension too, so
you rarely need to build the `WakeDeckWidget` scheme separately.

## Project layout

```
project.yml                  # XcodeGen spec — source of truth for targets
WakeDeck.entitlements        # App group (app target)
Widget.entitlements          # App group (widget target)
App/                         # Main SwiftUI app (Today / Browse / Settings)
Widget/                      # WidgetKit extension (two widget kinds)
Shared/                      # Compiled into BOTH targets — no app-only APIs
Resources/
  packs/                     # Study pack JSON + manifest.json
  CREDITS.md                 # Content licensing tracker
tools/pack_tool.py           # Content pipeline CLI (validate, new, add-item…)
.github/workflows/validate.yml  # CI: validates packs on changes to packs/
```

### Targets

- **WakeDeck** (application) — sources: `App/`, `Shared/`, `Resources/`
- **WakeDeckWidget** (app-extension) — sources: `Widget/`, `Shared/`,
  `Resources/`. Embedded into the app via the app target's
  `dependencies: [{target: WakeDeckWidget, embed: true}]` in `project.yml`.
  **If the widget doesn't appear in the gallery, check `PlugIns/` inside the
  built `.app` — this embedding is the usual culprit.**

After adding/removing/renaming any source file or target config:

```sh
xcodegen generate
```

## Architecture

### Core principle: no backend

Content ships as JSON in the bundle. The "word of the day" is a deterministic
hash of (pack contents, day-of-year), so the app and the widget extension —
separate processes — independently compute the same item without a server.

### Data flow

```
Resources/packs/*.json  ──►  PackStore (singleton, decodes at first access)
                                   │
ProgressStore (App Group)          ▼
  - level, knownItemIDs,   ──►  DailyItemEngine.todayItem(level:knownIDs:activePackIDs:)
  - activePackIDs, streak             │
                                      ▼
                        App (TodayView) and Widget (ItemProvider)
                        both render the same DailyItem
```

Key files:

- `Shared/StudyPack.swift` — models: `StudyPack`, `StudyItem`, `Level`,
  `Subject`, `PackFile` (on-disk shape). **Field names are deliberately
  domain-neutral** (`term`/`pronunciation`/`definition`/`example`) so packs can
  be languages, anatomy, geography, or anything else.
- `Shared/PackStore.swift` — loads `manifest.json`, then each pack file.
  Note: Xcode flattens `Resources/packs/` into the bundle root, and manifest
  entries are full filenames — `load()` strips the extension before the
  Bundle lookup (double-extension bug, fixed once, don't reintroduce).
- `Shared/DailyItemEngine.swift` — picks today's pack (rotation across active
  packs: `activePacks[dayOfYear % count]`), then today's item within it via
  FNV-1a hash. Known items are skipped; falls back to review mode when a pack
  is fully known.
- `Shared/ProgressStore.swift` — all user state, in
  `UserDefaults(suiteName: "group.com.jeffreyguichard.wakedeck")`. Both
  targets share it via the App Group entitlement.

### Widgets

`Widget/DailyItemWidget.swift` defines **two widget kinds** that always show
the same daily item:

- `DailyWordWidget` (kind `"DailyWord"`) — term + pronunciation + meaning
- `DailyExampleWidget` (kind `"DailyExample"`) — the term used in a sentence
  (example.translation is optional; language packs have it, knowledge packs
  don't)

Both use plain `StaticConfiguration` + `TimelineProvider` with a
`.after(nextMidnight)` reload policy. Families: `accessoryRectangular`
(lock screen), `systemSmall`, `systemMedium`.

History note: a per-widget pack picker was built and then removed — the
product decision is **one active word globally**, with the example widget as a
companion. Don't re-add per-instance configuration without discussing it.

### Known limitations / deliberate choices

- **Widget refresh budget**: widgets are told to reload at midnight, but
  iOS may defer widget reloads. Opening the app reloads its own views but not
  the widget timeline. This is normal WidgetKit behavior.
- **"Known" state is global across packs** — marking an item known in Browse
  affects the daily rotation everywhere. Per-pack progress is a possible
  future change.
- `example.translation` is optional by design (see StudyPack.swift).

## Feature plan — Tap to reveal on the Lock Screen

**Status: planned.** Give learners a chance to recall a term, check the answer,
and study another card during the same day. The first release targets the
rectangular **Daily Word** Lock Screen widget on iOS 17+. The feature works
offline with any bundled pack.

### Learner experience

Add a **Tap to reveal** toggle in Settings, off by default. When off, Daily
Word shows the term and definition together. When on, start each local day
with the item WakeDeck already selects for that day.

| What the learner sees | Action | Result |
|---|---|---|
| A term such as *hola* and a **Reveal** button | Recall the meaning and tap **Reveal** | Show *hola* and *hello* together on the widget. |
| The revealed card and a **Next** button | Leave it there | The answer stays visible across widget refreshes for that card and day. |
| The revealed card and a **Next** button | Tap **Next** | Switch to another eligible term with its definition hidden. Today and Daily Example follow the new item. |

Both actions operate in place after device authentication. A learner can
read the prompt while the phone is locked. **I know this** in the app remains
the explicit way to mark a card known. Reveal and Next only change the study
session. [Apple’s interactive widget guide](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities)

### Implementation milestones

1. **Resolve the current card in shared code.** Extend
   `Shared/DailyItemEngine.swift` so the first card comes from the existing
   daily selection. For Next, walk the eligible items in today's pack in
   bundled order from that starting card, wrapping after a full pass. Reuse
   the level filter, preference for unfamiliar items, and all-known review
   fallback. With one eligible item, show its revealed answer without Next.
   With none, show the existing empty state.
2. **Persist the mode and session.** Add the toggle in `App/SettingsView.swift`
   and store it with the shared preferences in `Shared/ProgressStore.swift`.
   Save one App Group session for all widget instances, identifying the full
   local date, pack, current item, and whether the answer is revealed. Start a
   fresh prompt on a new day, when the current item becomes ineligible, or
   when the learner re-enables the mode. Disabling it returns to the daily
   selection. Existing installs with no session or preference start in the
   current term-and-definition view.
3. **Wire the widgets and app to the same item.** Add Reveal and Next buttons
   backed by App Intents in `Widget/DailyItemWidget.swift`. Keep the existing
   `StaticConfiguration` and widget kinds. Validate actions against the
   session revision and expected phase so duplicate or delayed taps cannot
   skip a card or reveal tomorrow’s answer. Persist the transition before
   requesting timeline updates. Reload both widget kinds on item changes and
   refresh `App/TodayView.swift` on foreground entry. Daily Example and the
   Home Screen layouts display the current item in their existing formats.

### Acceptance checks

- [ ] On a real iPhone, add Daily Word and Daily Example side by side. Read
      the prompt while locked, authenticate, and reveal the answer without
      opening the app. Check that VoiceOver announces the definition only
      after Reveal on Daily Word and that the button fits with a long term.
- [ ] With airplane mode enabled, tap Next through a small pack. Each
      eligible card appears once per pass. Compare item IDs in Today and
      both widget kinds after refresh. Verify that the known count and
      app-visit streak are unaffected by widget taps.
- [ ] Exercise duplicate taps, two widget instances, a widget process
      restart, and a stale button from before local midnight. A revealed
      answer survives a same-day reload. The next day starts on its own prompt.
- [ ] Change the active pack, lower the level, and mark the current item
      known in the app. Verify that each surface resolves an eligible item.
      Cover empty, single-item, and fully known pools in selection tests.
- [ ] Check fresh install, upgrade with existing progress, and toggling the
      mode off and back on. Build the app and embedded extension using the
      developer build loop above.

## Study packs (content)

Schema and rules are enforced by `tools/pack_tool.py`; see its `--help` and
the README's "Content Pipeline" section. Quick reference:

```sh
python3 tools/pack_tool.py validate          # always run before committing content
python3 tools/pack_tool.py stats
python3 tools/pack_tool.py list
python3 tools/pack_tool.py new my-pack --title "My Pack" --subject general
echo '{"id":"my-pack-001","term":"...","definition":"...","level":1}' \
  | python3 tools/pack_tool.py add-item my-pack
```

Rules enforced by the validator (also enforced by the Swift decoder, which is
strict):

- Pack id: lowercase, dashes; file name must match pack id
- Item ids must be prefixed with the pack id (`es-a1-001`), globally unique
- `level` ∈ 1–4; `term`/`definition` non-blank, not `TODO`
- `example` requires `text`; `translation` optional
- Language packs must set `language` (ISO 639); `showsPronunciation` should
  match whether items carry pronunciation
- Manifest ↔ disk consistency (every file listed, every file present)

After adding packs, run `xcodegen generate` is **not** needed (Resources are
already a target source folder), but rebuild to pick up the new JSON.

CI (`.github/workflows/validate.yml`) runs `validate` + `stats` on any push or
PR touching `Resources/packs/` or `tools/pack_tool.py`.

## Testing in the simulator (CLI workflow)

Useful when iterating without the Xcode GUI:

```sh
UDID=<simulator udid>          # xcrun simctl list devices available
APP=$(find ~/Library/Developer/Xcode/DerivedData/WakeDeck-*/Build/Products/Debug-iphonesimulator -maxdepth 1 -name WakeDeck.app)

xcrun simctl boot $UDID && xcrun simctl bootstatus $UDID -b
xcrun simctl install $UDID "$APP"
xcrun simctl launch $UDID com.jeffreyguichard.wakedeck
xcrun simctl io $UDID screenshot /tmp/shot.png

# Debug logs (print() does NOT appear; use NSLog in code):
xcrun simctl spawn $UDID log show --last 30s \
  --predicate 'eventMessage CONTAINS "PackStore"' --style compact

# Clean reinstall when changing widget kinds or entitlements:
xcrun simctl uninstall $UDID com.jeffreyguichard.wakedeck
```

## Gotchas learned the hard way

1. **`Button { } { }`** — the second trailing closure needs `label:`.
2. **Caseless `enum` namespaces can't have stored properties** — singletons
   like `PackStore` must be `final class`.
3. **Bundle lookup double-extension** — manifest entries include `.json`;
   strip it before `Bundle.url(forResource:withExtension:)` or you search for
   `es-a1.json.json` and silently load zero packs.
4. **Widget embedding** — the *app* target must depend on the widget target
   with `embed: true`; the reverse direction produces a build that silently
   has no `PlugIns/` and no gallery entry.
5. **Three similar WidgetKit configuration APIs** — `StaticConfiguration`
   (no config), `IntentConfiguration` (old Intents framework, `INIntent`),
   `AppIntentConfiguration` (App Intents, `WidgetConfigurationIntent`).
   We use `StaticConfiguration`. Its buttons can run App Intents independently
   of how the widget is configured.
6. **`print()` is invisible in simulator logs** — use `NSLog`.
7. **Xcode license** — a fresh Xcode install blocks `/usr/bin/git` until
   `sudo xcodebuild -license accept`. Workaround:
   `DEVELOPER_DIR=/Library/Developer/CommandLineTools git …`.

## Release checklist (rough)

- [ ] `python3 tools/pack_tool.py validate` passes
- [ ] Both schemes build for `generic/iOS Device`
- [ ] App + both widgets verified on a real device (lock screen widgets need
      a real device for full fidelity)
- [ ] Bundle IDs / signing confirmed (`com.jeffreyguichard.wakedeck`,
      `…wakedeck.widget`)
- [ ] App Store name decided (working title: WakeDeck)
