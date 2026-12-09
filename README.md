# WakeDeck

WakeDeck is an iOS 17+ study companion for short bursts of practice. A word
you heard in class can turn up on your Lock Screen later that day. A glance
may be all you want. When you have a few minutes, the goal is to let you open
a pack, work through several cards, and pick up where you left off.

## Working today

The app includes 40 free items across Spanish, Korean, anatomy, and geography.
The app has two screens: **Study** (pack list → pack detail → self-paced
study sessions with Reveal/Next, bookmarks, and an in-order or shuffled
review) and **Settings**. One widget — **WakeDeck Card** — is configured on a
dedicated Widget screen (Settings → Widget) with a live preview: select any
combination of packs (the card rotates through them), and choose a cadence
from **Daily, Hourly, or every 5/10/15/30 minutes**. The widget supports
**Reveal** and **Next** buttons — optionally hide the answer first
(Tap to reveal) and check yourself at a glance. The widget shows that card on your
lock screen or home screen. All four packs ship with the app and work
offline on first launch. The store and the features below are planned.

## Planned study experience

- **Lock Screen recall.** WakeDeck will schedule cards in advance at the
  cadence selected in Settings → Widget. **Tap to reveal** will work at any
  cadence. Read the term and meaning together, or try to recall the
  meaning and tap **Reveal** to check. **Next** advances one card and keeps
  the clock schedule. A pickup shows the current scheduled card. WidgetKit
  controls update timing.
- **Study at your own pace.** Start or resume a lesson in the app. Reveal an
  answer, advance immediately, and stop on any card. Each pack saves its own
  bookmark. “4 of 10 studied” tracks exposure, and marking a card known is
  an explicit choice. Practicing in the app leaves the widget on its schedule.
- **Ordered or shuffled review.** Follow the author's order on a first pass
  or choose Shuffle. Each shuffled pass covers every card once, resumes in
  the same order, and gives the next pass a different order when possible.
  Vocabulary shuffles word by word. Dialogues shuffle as whole exchanges so
  a reply always follows its question.
- **Free starters and optional purchases.** The proposed Korean collection
  includes free Basic Hangul, single-word practice such as **물** (“water”),
  and a free introductory conversation lesson. Longer themed packs, such as
  Korean at the Café, could be inexpensive one-time purchases. Preview real
  cards before buying and choose whether to add the pack to your rotation.
  The existing four packs stay free. No subscription or WakeDeck account is
  planned.

The implementation milestones and device acceptance checks are in the
[development guide](DEVELOPERS.md#product-direction--short-bursts-of-exposure).

## Proposed store and content architecture

**Study works offline once a pack is available on the device.** Fetching
current prices, making or restoring a purchase, and downloading additional
content use an internet connection. Someone who opens WakeDeck in airplane
mode should be able to continue an installed lesson and see their widgets.

Today, `PackStore` reads a bundled JSON manifest once per process, and
`ProgressStore` shares preferences and known item IDs through App Group
defaults. To support a store, track four facts separately for each pack:
whether it appears in the catalog, whether the learner has access, which
version is installed, and whether the learner enabled it for rotation.
For example, a restored purchase can appear as **Download** on a new phone.
Browse can show its samples while the widget draws only from enabled,
installed packs the learner can access. For existing users, the current
“all packs” default should include eligible packs and keep locked items out
of both study and rotation.

| Delivery option | Where the cards live | When it makes sense |
|---|---|---|
| Bundled starters | JSON resources in the app and widget bundles | Keep the starter library ready at first launch, including offline. |
| Bundled paid packs | The same resources, unlocked after a verified purchase | Proposed first store release for small text packs. It needs no content host. Every install carries the full payload, and corrections ship with an app update. |
| Downloadable packs | Versioned files from an HTTPS content host, installed once in the shared App Group container | Add when catalog size, media, or independent releases justify hosting. Only selected packs take up space. The first install and later updates need connectivity. |

**Purchases.** The app would use StoreKit 2 non-consumable products and display
the App Store's localized price. Map each product to a stable pack ID. Verify
purchases and reconcile restores and refunds, then share the resulting access
state with the widget. A pending purchase unlocks after verification. A
temporary store outage leaves previously verified, installed packs usable.
[Apple’s entitlement documentation](https://developer.apple.com/documentation/storekit/transaction/currententitlements) · [Localized prices](https://developer.apple.com/documentation/storekit/product/displayprice)

**Download and storage.** If remote delivery is added, the app would fetch a
versioned catalog and install files into persistent App Group storage. For
paid downloads, the delivery service should verify entitlement before issuing
access to the file. Stage each download, verify its version, checksum and
schema, then atomically switch the local index to the complete version.
An interrupted update leaves the previous copy readable. The widget reads
that local index and pack files, and the app requests a timeline refresh
after installation or an access change. [Apple’s App Group guide](https://developer.apple.com/documentation/xcode/configuring-app-groups)

**Progress and upgrades.** Keep pack files separate from known IDs,
bookmarks, and saved shuffle order. Preserve existing IDs as packs gain
lessons. Removing a download frees space while keeping its purchase and
local progress for a later reinstall. Restoring purchases on a new device
recovers access to content. Cross-device progress sync would be a separate
feature.

## Project Structure

```
.
├── App/                    # Main SwiftUI app
├── Widget/                 # WidgetKit lock screen / home screen extension
├── Shared/                 # Pack models, daily-item engine, storage
├── Resources/packs/        # Study pack JSON files + manifest
└── project.yml             # XcodeGen project spec
```

## Bundled pack format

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

See the [developer guide](DEVELOPERS.md) for simulator and device checks
and [AGENTS.md](AGENTS.md) for repository conventions.

## Content Licensing

Vocabulary content is curated from open datasets and original material.
Record each new dataset and its license before shipping it, including in
purchased packs. See [content credits](Resources/CREDITS.md).

## License

TBD
