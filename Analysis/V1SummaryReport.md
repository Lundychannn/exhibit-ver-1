# V1 Summary Report

Date: 2026-07-26
Baseline: `v1-plain`
App deployment target: iOS 26.0 minimum
Frozen engine package minimum: iOS 17

## Thirteen-step delivery checklist

| Step | Scope | V1 plain result |
| --- | --- | --- |
| 1 | App target and contracts | Xcode App project/workspace, local package dependencies, root SwiftData container, standard system navigation, and smoke-test targets established. |
| 2 | SwiftData schema and manual happy path | Versioned V1 schema, migration-plan frame, complete/needs-review creation, venue/tag normalization, persisted generated-cover descriptor, and manual three-step state machine delivered. |
| 3 | Three-tab shell | Independent History/Profile `NavigationStack` paths and intercepted central Record sheet delivered with native `TabView`, toolbar, and sheet APIs. |
| 4 | PhotoKit foundation | Injectable photo service, full/limited/denied handling, PhotosPicker/camera reference paths, modal-day prefill, and unavailable placeholders delivered. |
| 5 | OCR and venue autocomplete | Non-blocking multilingual Vision OCR candidates, silent zero-result behavior, and normalized personal-venue suggestions delivered. Swift 6 isolation warning and snapshot measurement were closed separately. |
| 6 | Cover chain | User-specified photo → album-first photo → generated-cover resolver, clipboard opt-in path, persistent reroll, and shared thumbnail/preview contract delivered. |
| 7 | History list | Recent month/older year grouping, want-to-see group, year scrubber, stacked filters, normalized search, lazy list, and reusable ordered-by-year query delivered. |
| 8 | Exhibition wall | Default wall/list toggle, persistent year/room wall state, frozen layout adapter/surface, independent wall reroll, year selector, and introduction delivered. |
| 9 | Detail and gallery | Detail navigation, inline rating/notes, waterfall gallery, full-screen paging/zoom/chrome gesture, artwork note, cover selection, ±1-day additions, and reference-only removal delivered. |
| 10 | Historical backfill | Optional first-run prompt, permanent profile entry, month browsing, day grouping, OCR assistance reuse, and creation-service complete/draft mapping delivered. |
| 11 | Statistics and export | Eligible-record statistics, year switching, complete JSON archive, escaped CSV, local-file generation, and system share sheet delivered. |
| 12 | Single-exhibition share card | Exact 1080 × 1920 local PNG, photo preload before synchronous snapshot, generated fallback, detail share action, and two acceptance samples delivered. |
| 13 | Needs-review queue and profile closure | Live queue/badge, shared-form completion through update service, venue-count-safe normalization, reference-only draft deletion, PhotoKit status/settings jump, and version information delivered. |

## Automated verification total

- Frozen Swift package: 104 tests.
- Exhibition App: 67 tests.
- Combined automated V1 baseline: 171 tests, zero failures.
- App build and test diagnostics: zero warnings at closure.

The package total includes the calibrated snapshot comparator. Its frozen engine source, design constants, and golden files remain unchanged by App steps 6–13.

## Step 13 simulator acceptance

Validated on an iPhone 17 Pro simulator running iOS 26.5:

- A July PhotoKit asset was selected through Backfill and saved with blank title/venue. Profile immediately showed one pending item, and the queue row retained its inferred visit date and one-photo count.
- The shared completion form applied OCR title/venue candidates and updated that same record to `complete`. The badge changed from 1 to 0, the empty state appeared, 2026 statistics changed to one exhibition, and wall/list both displayed the updated MUSEUM / GALLERY record.
- A second PhotoKit asset (`E4D33A0A-7DCD-43DB-9BF8-BC9889460248/L0/001`) was backfilled as a draft and deleted through the destructive confirmation. After resolving a SwiftData detached-fault issue by materializing cascade child attributes before deletion, the repeated chain kept the App running and returned to the queue empty state.
- A read-only check of `ExhibitionApp-v1.store` found zero photo-reference rows for that deleted identifier, while reopening Backfill showed the same asset selectable again. This jointly verifies App-reference removal and PhotoKit-original retention.

## Decisions index

All entries live in `Apps/ExhibitionApp/Decisions.md`.

| Contract area | Decision heading |
| --- | --- |
| App target, system Liquid Glass navigation, local packages | `2026-07-21 · App target and frozen-engine contract` |
| Schema V1, migrations, manual creation | `2026-07-22 · SwiftData schema v1 and manual-ingestion contract` |
| Tab navigation and generated-cover seed | `2026-07-22 · Three-tab navigation and cover-seed contract` |
| PhotoKit reference ownership and limited access | `2026-07-22 · PhotoKit reference and limited-library contract` |
| OCR assistance and venue autocomplete | `2026-07-25 · OCR assistance and personal venue autocomplete` |
| Temporary non-snapshot acceptance gate | `2026-07-25 · Temporary snapshot acceptance gate` |
| Git baseline, snapshot comparator, pinned toolchain | `2026-07-25 · Version-control baseline and calibrated snapshot instrument` |
| Cover resolver and clipboard boundary | `2026-07-26 · Cover-source chain and clipboard boundary` |
| History list/query contract | `2026-07-26 · History query and list contract` |
| Wall adapter/state contract | `2026-07-26 · Year exhibition hall and frozen wall-engine contract` |
| Detail and photo gallery | `2026-07-26 · Exhibition detail and photo-gallery contract` |
| Backfill | `2026-07-26 · Historical photo backfill contract` |
| Statistics and local export | `2026-07-26 · Statistics and local-export contract` |
| Per-step commits | `2026-07-26 · Per-step version-control cadence` |
| Share card | `2026-07-26 · Single-exhibition share-card contract` |
| Queue, settings, and V1 closure | `2026-07-26 · Needs-review queue and plain-V1 closure` |

## Known limitations and deferred work

- The entire App UI is intentionally plain. Figma defines the final visual hierarchy, copy, wall featuring rule, list-group placement, and any motion.
- Data is local SwiftData plus PhotoKit references. There is no cloud backup, sync, import, or account system.
- Photo originals remain under PhotoKit ownership. Deleted, revoked, or unavailable/iCloud-only assets can show placeholders; references are retained until the user removes them.
- Online venue lookup is absent. Autocomplete uses only the personal venue library.
- OCR is best-effort candidate assistance, not a blocking extraction or Live Text overlay.
- Backfill requires explicit month browsing and selection; it performs no whole-library scan, location clustering, or automatic exhibition inference beyond calendar day.
- Gallery photo reordering has no dedicated interaction. Sort order is creation/append order.
- Share cards support one single-exhibition warm-white template. Annual/monthly cards, ratings, reviews, watermarks, and template series remain deferred.
- Statistics intentionally exclude want-to-see and needs-review records.
- Settings intentionally exclude theme, notifications, cloud, and other undecided preferences.
- Camera, limited-library changes, clipboard paste, in-App search normalization, and precision multi-touch gestures require final physical-device acceptance. The execution script is `Analysis/V1DeviceAcceptanceScript.md`.
