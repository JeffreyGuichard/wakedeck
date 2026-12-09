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
App/                         # Main SwiftUI app (Study / Settings)
Widget/                      # WidgetKit extension (one configurable card widget)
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
  - level, knownItemIDs,   ──►  CardEngine.currentCard(level:knownIDs:
  - activePackIDs,             activePackIDs:cadence:) — slot-based
  - widgetPackIDs, cadence           │
                                      ▼
                        Widget (CardProvider) renders the current card;
                        the app's study flow is independent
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
- `Shared/CardEngine.swift` — slot-based resolver replacing the old
  word-of-the-day engine. A slot is the day number (daily cadence) or
  day*24+hour (hourly); the slot picks a pack (rotation across active packs)
  and an item within it via FNV-1a hash. Known items are skipped; falls back
  to review mode when a pack is fully known.
- `Shared/ProgressStore.swift` — all user state, in
  `UserDefaults(suiteName: "group.com.jeffreyguichard.wakedeck")`. Both
  targets share it via the App Group entitlement.

### Widgets

`Widget/CardWidget.swift` defines a **single widget kind** (`"Card"`, display
name "WakeDeck Card"). It is configured **globally in the app** on the
dedicated `App/WidgetConfigView.swift` screen (Settings → Widget), backed by
ProgressStore `widgetPackIDs` / `widgetCadence` — not per widget instance.
The old Study Packs enable/disable toggles were removed with this screen:
rotation means all packs. `WidgetPreviewCard` in the app mirrors the
widget's small layout for the live preview (deliberate duplication; keep the
two in sync):

- Content: a specific pack, or rotation across all packs
- Cadence: Daily (local midnight), Hourly, or every 5, 10, 15, or 30 minutes

The provider uses plain `StaticConfiguration` + `TimelineProvider` with a
`.after(nextBoundary)` reload policy (`CardEngine.nextBoundary`). Families:
`accessoryRectangular` (lock screen), `systemSmall`, `systemMedium`.

History notes: (1) a per-widget App Intents pack picker was built, then
removed; (2) the "Today" tab and the Daily Word/Daily Example widget pair
were removed in favor of this single configurable widget. Don't re-add
per-instance widget configuration or a Today screen without discussing it.

### Known limitations / deliberate choices

- **Widget refresh budget.** Timelines are batched: `TimelineScheduler`
  builds a "now" entry plus 12 future entries per timeline (≈1 hour at 5
  minutes, half a day hourly, twelve midnights daily), and the next batch is
  requested at the *penultimate* entry so one card buffers deferred reloads.
  The app calls `WidgetRefresh.reloadCard()` on any change that affects the
  card (config, cadence, level, known items, studying). Known gap: sub-hourly
  slot math is wall-clock arithmetic, so during a fall-back repeated hour the
  same slot (and card) covers both occurrences; calendar-anchored slot
  identity (milestone 1's DST clause) is still open.
- **"Known" state is global across packs** — marking an item known in Browse
  affects the daily rotation everywhere. Per-pack progress is a possible
  future change.
- `example.translation` is optional by design (see StudyPack.swift).

## Product direction — Short bursts of exposure

WakeDeck is a companion to what someone is already learning in a class, a
book, or everyday life. Each pack should answer a small need a learner can
name, such as “I learned these Hangul letters yesterday and want to recognize
them more easily.” A few seconds with one widget card is a complete use of
the app. Opening a pack gives the learner a chance to practice a little longer.

Design each card to make sense on its own, including a phrase taken from a
longer exchange. Keep the prompt and answer short enough for the Lock Screen
and put supporting examples in the app. Let learners choose a relevant pack,
stop after any card, and return to familiar material. In a pilot, ask learners
which card they recognized later while reading, listening, or speaking.

## Feature plan — Timed rotation, Reveal, and Next on the Lock Screen

**Status.** Settings → Widget already controls the pack selection and cadence
for WakeDeck Card. The next milestone is to schedule cards in advance. Reveal
and Next can ship separately once that schedule is in place.

### Learner experience

Choose Daily (the default), Hourly, or every 5, 10, 15, or 30 minutes.
Daily rotates at local midnight. The other cadences follow the local clock.
For example, selecting 15 minutes at 9:07 shows the card for the 9:00 slot,
with cards scheduled for 9:15, 9:30, and 9:45. Those cards are available
offline even if the learner keeps the app closed. WidgetKit controls the
exact time each entry appears.
[Apple’s widget timeline guide](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)

**Tap to reveal** defaults to off and works with every cadence.

| Setting | When a card appears | When the learner taps |
|---|---|---|
| Tap to reveal off | Show *hola* and *hello* together. Reading takes zero taps. | **Next** advances immediately to another term and its meaning. |
| Tap to reveal on | Show *hola* and **Reveal**. | **Reveal** shows *hello* on the same card. **Next** then advances to a fresh prompt. |

A revealed answer stays visible through refreshes until Next or the next
scheduled card. Manual taps keep the clock schedule. For example, if Next
advances from card A to B at 9:55, the 10:00 entry advances from B to C
when there are at least three eligible cards. A quick second pickup before
10:00 still shows B. All families of WakeDeck Card share that schedule.

Both actions operate in place after device authentication. A learner can
read the prompt while the phone is locked. **I know this** in the app remains
the explicit way to mark a card known. Reveal and Next only change the study
session. [Apple’s interactive widget guide](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities)

### Implementation milestones

1. **Resolve the slot for each entry date.** Use `Shared/CardEngine.swift`
   for both the widget and the Settings preview. Anchor each slot to its
   local calendar boundary, down to zero seconds. Include the hour in
   sub-hourly slot calculations so 9:05 and 10:05 have distinct slots.
   Identify a repeated hour by its start instant and skip nonexistent local
   times during daylight-saving changes. Preserve the selected pack rotation,
   level filter, unfamiliar-item preference, and all-known review fallback.
2. **Give WidgetKit a batch of cards.** ✅ **Shipped** via
   `Shared/TimelineScheduler.swift` + `CardProvider.buildTimeline()`:
   now-entry + 12 future entries, reload requested at the penultimate entry,
   late reloads resolve the slot containing the actual time, and
   `WidgetRefresh.reloadCard()` fires on every settings/content change.
   Remaining from this milestone: the DST-anchored slot identity from
   milestone 1. Original plan text:
   In `Widget/CardWidget.swift`, take
   one snapshot of the shared settings and eligible content. Return an entry
   for now and resolve each future entry using its own boundary date. Start
   with 12 future entries per timeline. At five minutes that covers about an
   hour, at hourly about half a day, and at daily twelve local midnights.
   Request the next batch when the penultimate entry is due so one scheduled
   card remains if iOS defers the reload. On a late reload, start with the
   slot that contains the actual time. After a cadence, pack, level, known
   item, or pronunciation change, persist the choice and request a new
   timeline for the `Card` kind so the next batch uses the updated settings.
3. **Add Reveal and Next to the scheduled cards.** ✅ **Shipped.**
   `Shared/WidgetIntents.swift` provides `RevealCardIntent` and
   `AdvanceCardIntent` (App Intents buttons on the existing
   `StaticConfiguration`); session state lives in `ProgressStore`
   (`revealsEnabled`, day-scoped manual advance count, reveal bound to
   slot+card). `CardEngine.currentCard(manualAdvance:)` walks the eligible
   pool in bundled order with wrap-around; future-day timeline entries reset
   the advance. The Reveal toggle is on the Widget config screen
   (Interaction section). Not yet validated: the full acceptance checklist
   below (fixed-clock cadence matrix, lock-screen VoiceOver, DST) — needs a
   real device pass.
   Original plan text:
   Put the Reveal setting on
   the Widget configuration screen and store the shared session in
   `ProgressStore`. Use App Intent buttons with the existing
   `StaticConfiguration`. Bind Reveal to the current slot and card. Keep a
   manual advance count for the day and eligible pool, and walk the eligible
   items in bundled order from the scheduled pick when advancing through a
   pack. Wrap after a complete pass. A single eligible card supports Reveal
   alone. An empty pool uses the existing empty state. Validate each tap
   against the slot, session revision, and expected phase before saving it.
   Rebuild the timeline after a tap, preserving future boundary dates.
   Changing cadence or invalidating the pool starts a fresh session.
   Switching Reveal changes the presentation of the current item.

### Acceptance checks

- [ ] With a fixed clock at 9:07:42, generate timelines for all six cadences.
      Each starts with the current card. For 15 minutes the next entries
      start at 9:15:00 and 9:30:00. Compare each entry to an independent
      lookup for its date. Verify distinct sub-hourly slots across an hour
      boundary, midnight rollover, and both daylight-saving transitions.
- [ ] Switch from 15 to 5 minutes at 9:22. The replacement timeline starts
      with the current five-minute slot and schedules 9:25 and 9:30. Simulate
      a reload after the batch expires and verify its first card is current.
- [ ] On an iPhone in airplane mode, select five minutes and close the app.
      Check that several scheduled cards appear from the same timeline on
      the Lock Screen. Record observed timing separately from entry dates.
- [ ] With Reveal enabled, read the prompt while locked, authenticate, and
      reveal the answer in place. Verify VoiceOver reads the definition only
      after Reveal and the button fits with a long term. With either Reveal
      setting, tap Next through a small pack and verify one pass covers each
      eligible card. Check that known counts and the app-visit streak are
      unaffected. Verify the 9:55 Next example across a reload and reject an
      old Reveal tap delivered after 10:00.
- [ ] Exercise duplicate taps, two widget instances, a widget process
      restart, a deferred refresh, midnight, and both daylight-saving
      transitions. A revealed answer survives a same-slot reload. A new slot
      uses the selected answer visibility.
- [ ] Change the active pack, lower the level, and mark the current item
      known in the app. Verify that each surface resolves an eligible item.
      Cover empty, single-item, and fully known pools in selection tests.
- [ ] Check fresh install, upgrade with existing progress, switching cadence
      mid-hour, and toggling Reveal on the current item. Build the app and
      embedded extension using the developer build loop above.

## Feature plan — Work through a pack at your own pace

**Status: planned.** Give every pack a beginning, an end, and a place to
resume. A learner can spend a few minutes studying a whole lesson in the
app, then use Daily Word for quick recall throughout the day.

### First learning path: Korean

Offer Basic Hangul as a free pack. Group these packs together so someone
studying Korean can go straight to the letters, words, or situation they
want to revisit that day.

| Proposed pack | What the learner practices | Example reveal |
|---|---|---|
| Basic Hangul | Recognize letters, combine them into syllable blocks, then read a short sequence. | Show **마**. Reveal the reading **ma** and its parts **ㅁ + ㅏ**. |
| First Korean Words | Learn one useful word per card, grouped into short lessons such as food or people. Draw on the existing free Korean A1 vocabulary. | Show **물**. Reveal **water**. The app can also show the example sentence. |
| Korean at the Café | Work through a short exchange in order, from greeting the server to ordering and thanking them. Each card also makes sense on its own on the widget. | Show **물 주세요**. Reveal **Water, please**. In the app, show where the line fits in the exchange. |

Keep the existing starter content free. A complete introductory conversation
lesson lets learners try all three formats. Longer themed packs could later
be inexpensive one-time purchases with the same study and widget controls.

### App study and widget recall

From Browse, open a pack to see its lessons, the next card, and progress such
as “4 of 10 studied.” **Start** opens the first card in the chosen study
order. **Continue** resumes the current pass at its saved card.
**Reveal** shows its answer. **Next** records that card as studied and moves
on immediately. On the last card, **Finish** records it and offers review.
Learners can stop after any card and resume later. The count measures
exposure to the pack. Learners decide for themselves when to mark a card known.

For example, someone can finish five Hangul cards over breakfast, close the
app, and continue at card six after lunch. Their Lock Screen still follows
their chosen Daily or Hourly rotation. Studying a pack in Browse does not
enable it for the widget. A pack detail action lets the learner add it to
their existing rotation. Today and both widgets share one current item.
Widget Reveal and Next operate on that item independently of each pack’s
saved in-app lesson position.

### Study order and shuffled review

Offer **In order** and **Shuffle** when starting or replaying a pack or
lesson. Default the first pass to authored order so a beginner can follow
the Hangul progression. Remember the learner’s choice for the next pass.
Shuffle deals each selected card once per pass. Starting another shuffled
pass gives it a fresh order whenever at least two units can move.

For vocabulary, each word is a unit. For a conversation, treat each complete
exchange as a unit and keep its lines in speaking order. For example, a café
review can present paying before ordering, while each question still precedes
its reply. Authors can group dependent Hangul exercises the same way. Offer
Shuffle only when the selected material contains at least two movable units.
The widget and Today continue using their shared rotation while the learner
reviews in Browse.

### Implementation and acceptance

1. **Pilot the reader with existing data.** Add pack detail and study views
   to Browse. Use bundled item order and show a single lesson for packs
   without lesson metadata. In-app study includes every card in the chosen
   lesson so a global widget difficulty setting cannot truncate an exchange.
2. **Save progress by stable ID.** In `Shared/ProgressStore.swift`, track
   studied item IDs and a resume item ID per pack. Reveal alone leaves the
   bookmark on the current card. Count distinct completed cards so replaying
   a lesson preserves its completion count. On a content update, intersect
   progress with current IDs. For a shuffled pass, generate a permutation of
   units once using Swift’s shuffle, then save the resulting list of card IDs
   with the bookmark. If a new draw exactly matches the previous pass for
   that selection, swap two distinct units before saving. On resume, skip
   removed IDs and resume at the next surviving card if the bookmarked card
   disappeared. Finish the pass if none remain. Include newly added cards on
   the next pass.
3. **Author the Korean path.** Add optional ordered lessons referencing
   existing item IDs in `Shared/StudyPack.swift` and `tools/pack_tool.py`.
   Validate that each item in a sectioned pack belongs to one lesson and
   every reference resolves. Let authors mark a lesson as one ordered unit
   for shuffle (for example, one dialogue per lesson). Other lessons allow
   individual cards to move. Keep the existing Korean pack and item IDs.
   Have a fluent reviewer check readings, translations and conversational
   register, record sources in `Resources/CREDITS.md`, and run pack validation.
4. **Verify both study speeds offline.** Start a lesson, reveal a card, quit,
   and resume on that card. Finish multiple cards in one widget interval and
   check the bookmark and count after relaunch. Advance the widget and verify
   that returning to the lesson resumes at the saved card. Finish and revisit
   a pack, switch between two packs, and open a legacy pack without lessons.
5. **Verify shuffle and resume.** Use a fixed random generator in tests to
   exercise identical consecutive draws. With two or more movable units,
   consecutive shuffled passes must differ and each must contain every
   selected ID exactly once. Quit midway and verify the same current card
   and remaining order after relaunch. Cover a single word, a single
   dialogue, multiple dialogues, and a pack update during a pass. Replaying
   cards must preserve the distinct studied count and the widget’s current card.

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

## Running unit tests

Study-pass logic lives in `Shared/StudyProgress.swift` (pure functions, no
storage/UI) and is covered by `WakeDeckTests` (XCTest, runs inside the app
host on the simulator):

```sh
xcodebuild test -project WakeDeck.xcodeproj -scheme WakeDeck \
  -destination 'platform=iOS Simulator,id=<udid>'
```

Conventions:

- New study/rotation logic goes in `Shared/` as **pure functions** (inject the
  RNG via `generator: inout G` so tests can seed `SplitMix64`) — keep views
  thin.
- `ProgressStore` persistence tests use unique pack-id prefixes (`pp1-…`)
  per test to avoid cross-talk through the shared App Group defaults.
- The test target is defined in `project.yml` (`WakeDeckTests`, hosted by the
  app via `TEST_HOST`) and wired into the `WakeDeck` scheme's test action.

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
