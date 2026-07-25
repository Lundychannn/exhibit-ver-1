# Exhibition App — Engineering Decisions

## 2026-07-21 · App target and frozen-engine contract

Status: Accepted

### Platform baseline

- The App deployment target is iOS 26.0.
- This is a minimum supported OS, not a fixed runtime. The App must continue to build and run on later iOS releases.
- The local Swift package keeps its existing iOS 17 minimum. The App does not change the package platform declaration.

### Navigation and Liquid Glass

- App navigation uses standard SwiftUI `TabView`, `NavigationStack`, `toolbar`, and `sheet` APIs.
- The App does not install custom navigation-bar, tab-bar, toolbar, or sheet backgrounds.
- System navigation chrome is intentionally left to iOS so Liquid Glass appearance, motion, accessibility adaptation, and future platform changes remain system-owned.
- Custom `glassEffect` treatment is not applied to system navigation chrome. A future custom control may use the native API only after a separate product decision.

### Frozen engine dependency

- The Xcode project references the repository root as a local Swift package.
- The App target explicitly depends on both `ExhibitionPosterLayout` and `ExhibitionPosterAppIntegration`.
- Package source is never copied into the App project and is not modified by App feature work.
- `ExhibitionPosterCover` and `HangingWallEngine` remain frozen package-owned implementations.

### Persistence boundary for this step

- A single root `ModelContainer` is installed at the App scene.
- The schema currently registers only `ExhibitionCoverRecord`.
- The complete exhibition, venue, photo, tag, wall-seed, settings, and pending-queue schema is deliberately deferred to the next implementation step.

### First-step verification contract

- The App must launch to a minimal placeholder through standard `TabView` and `NavigationStack` containers.
- App tests must prove that the root container starts and that App-module smoke views backed by `ExhibitionPosterCover` and `HangingWallSurface` render on iOS Simulator.
- The package test suite must remain at 104 passing tests.

## 2026-07-22 · SwiftData schema v1 and manual-ingestion contract

Status: Accepted

### Versioned persistence from v1

- `ExhibitionSchemaV1` is the first released App schema and carries version `1.0.0`.
- `ExhibitionMigrationPlan` is installed from the start. Its stage list is intentionally empty for v1; every future schema change must introduce another `VersionedSchema` and an explicit migration decision instead of silently mutating v1.
- The v1 schema contains the App-owned exhibition, venue, photo-reference, tag, and year-wall models plus the package-owned `ExhibitionCoverRecord`. The package model remains the single persisted generated-cover contract and is not duplicated in the App.
- The root App container uses an on-disk configuration named `ExhibitionApp-v1` with CloudKit disabled. Tests use the same schema and migration plan through either an in-memory configuration or an explicit temporary store URL.
- The named v1 store intentionally starts a new development store rather than attempting to migrate the first-step single-model prototype store. The prototype had not shipped and did not contain App records.

### Domain identity and ingestion rules

- Venue and tag identity uses a stored normalized key: surrounding/repeated whitespace is collapsed, then case, diacritic, and width differences are folded. The first venue spelling remains canonical; later distinct spellings are retained as aliases.
- A completed record requires a title and venue. A `visited` record additionally requires a visit date; a `wantToSee` record may omit it.
- An intermediate manual save is persisted as `needsReview`, allowing incomplete title, venue, or visit-date fields while still enforcing valid date ranges and rating bounds.
- Filter-backed states (`status`, `ingestionState`, and photo availability) are exposed to App code as enums but stored through raw string keys. SwiftData can persist Codable enums, but its v1 predicate engine cannot compare captured enum values; raw keys keep status filters, the pending queue, and unavailable-photo queries directly queryable.
- Superseded in the three-tab step: this step originally created every `ExhibitionCoverRecord` with seed `0`. The package current palette version and fallback-only boundary remain unchanged.

### Manual flow boundary

- The flow is enum-driven: source start, manual form, confirmation. SwiftUI presentation uses the standard system `sheet`, `NavigationStack`, `Form`, and `toolbar` contract established above.
- OCR, Live Text, EXIF, PhotoKit asset access, and venue autocomplete are deliberately excluded. Their later UI must feed the same creation input and service so visual work can replace the surface without replacing persistence behavior.

## 2026-07-22 · Three-tab navigation and cover-seed contract

Status: Accepted

### Tab and navigation ownership

- The root uses three standard SwiftUI `Tab` values: history, record, and profile.
- History and profile each own a separate `NavigationPath` and `NavigationStack`. Changing tabs must not replace or clear either path.
- Record is an action tab rather than a navigation destination. The `TabView` selection binding intercepts it, leaves the current content tab selected, and presents the existing enum-driven manual-entry sheet.
- The manual sheet owns its step, draft, save, cancel, and dismissal state. Because every presentation creates a fresh `ManualEntryFlow`, a later presentation starts at the source step without leaking state from the prior sheet.
- The App continues to use only standard `TabView`, `NavigationStack`, `toolbar`, and `sheet` navigation surfaces. No custom backgrounds, blur layers, or `glassEffect` modifiers are applied; system components own Liquid Glass adaptation.

### Fallback cover seed

- A manual-entry draft generates one random nonnegative `Int` seed when its sheet state is created. The confirmation preview and persisted `ExhibitionCoverRecord` use that same value.
- Non-manual callers that omit a seed receive a new random seed from `ExhibitionCreationService` for each save.
- Existing development records with seed `0` remain valid and are not migrated. This is a behavior correction only and does not change the v1 SwiftData schema.

## 2026-07-22 · PhotoKit reference and limited-library contract

Status: Accepted

### Ownership and service boundary

- PhotoKit remains the owner of every original image. The App persists only the `PHAsset.localIdentifier`, the asset creation date, user ordering, and availability state; it does not create an App-private image store.
- Photo-library operations are isolated behind `PhotoLibraryServing`. Production uses `PhotoKitLibraryService`; selection, permission, and unavailable-asset branches can use an injected mock without invoking system UI.
- Read/write and add-only authorization are requested independently and mapped to the App-facing `full`, `limited`, and `denied` states. A not-yet-determined system status is treated as denied by the synchronous status query, but `requestAuthorization` still invokes the system request and returns the resulting state.
- Thumbnail and original-data reads always begin from the persisted local identifier. `AssetThumbnailView` performs an availability check, persists `available` or `unavailable`, and renders a stable placeholder without deleting the reference.

### Picker and limited-library safety

- `PhotosPicker` is initialized with `PHPhotoLibrary.shared()`, allowing selected items to provide PhotoKit local identifiers instead of data-only transferable handles.
- A picker selection is persisted only when every returned identifier can be fetched as a `PHAsset`. Under limited authorization, a missing identifier triggers the system limited-library manager; the App then refetches the entire selection. If any identifier is still outside the allowed set, the selection is rejected as a unit and no partial references are saved.
- `PHPhotoLibraryPreventAutomaticLimitedAccessAlert` is enabled. The App owns the timing and explanation for the system limited-library manager instead of allowing an unrelated automatic prompt on launch.
- Assets created by this App are written through a PhotoKit change request and retain the placeholder local identifier. The creation request sets the asset creation date; if read access is unavailable after an add-only write, that known PhotoKit creation date is used and availability remains `unknown` until a later check.

### Date and scope boundary

- Visit-date prefill uses only `PHAsset.creationDate`. Dates are normalized to local calendar days; the most frequent day wins and input order breaks a tie. No raw EXIF field parsing occurs.
- Missing creation dates clear the prefill but never block entry. Users can always enable or edit the visit date manually.
- This step intentionally excludes adjacent-photo recommendations, a waterfall gallery, full-screen viewing, artwork-note UI, OCR, and the cover-chain resolver.

## 2026-07-25 · OCR assistance and personal venue autocomplete

Status: Accepted

### Recognition boundary

- Photo material is recognized through the injected `TextRecognitionServing` boundary. Production uses a Vision `VNRecognizeTextRequest`; Live Text interaction and image-overlay controls are intentionally not used because this feature extracts form suggestions rather than allowing selection directly on an image.
- The preferred recognition languages are Traditional Chinese, Simplified Chinese, English, Japanese, and Korean (`zh-Hant`, `zh-Hans`, `en-US`, `ja-JP`, and `ko-KR`). The production service intersects that preference with the languages supported by the current Vision revision before performing a request.
- OCR starts only after a camera or photo-library selection is resolved. It runs independently of the form, never delays the transition to editing, and never changes typed values by itself.
- Recognition errors, unreadable image data, cancellation, and zero recognized blocks all produce no candidate UI. They do not create alerts or disable saving; the manual-entry behavior remains unchanged.

### Candidate and autocomplete behavior

- OCR suggestions are transient sheet state and are not persisted. A deliberately small heuristic ranks large and visually high text blocks first for titles; venue-like words receive priority for venue suggestions. Each field displays at most five deduplicated chips.
- A chip copies its text into the ordinary editable field. It is assistance, not a locked selection, so users may immediately modify or replace it.
- Venue autocomplete queries only the local `VenueRecord` library. Canonical names and aliases are normalized with the existing identity rule and matched by prefix or containment; results sort by usage count, then most recent use, then canonical name.
- Venue lookup is debounced briefly and cancelled when the query changes. No-result lookup is visually silent, and saving still uses the existing normalized-key deduplication or creation path.

### Deferred scope

- Clipboard detection, the cover-chain resolver, and online venue-database lookup remain excluded. This step does not change package source or either frozen engine.

## 2026-07-25 · Temporary snapshot acceptance gate

Status: Superseded by the calibrated snapshot-instrument decision below

### Gate

- App-side acceptance temporarily requires all 95 non-snapshot package tests and the complete App test target to pass.
- Exact-pixel snapshot tests remain diagnostic-only while the frozen baseline toolchain is unresolved. Their failure does not fail App-side acceptance during this interval, and this exception must not be interpreted as approval to re-record goldens.
- Restoring the snapshot gate requires an explicit decision about the supported snapshot host/toolchain or an approved baseline update. Package source and golden snapshots stay frozen until that decision.

### Evidence and scope

- On macOS 27.0 build `26A5388g`, Xcode 26.6 build `17F113`, and Swift 6.3.3, five consecutive snapshot runs produced the same six failures. Five separately captured current renders were pixel-identical, and every changed channel differed from its golden by at most 1/255.
- This is classified as deterministic environment drift, not rendering nondeterminism. The full evidence, metrics, and golden/current/difference triptychs are recorded in `Analysis/FifthStepSnapshotDiagnostics.md`.
- The supplied workspace contains no Git metadata, CI workflow/log, or decision entry that records the exact macOS and Xcode versions used to create the frozen baseline. The baseline dates and minimum platforms are known, but the former host/toolchain versions remain an evidence gap and are not inferred.

## 2026-07-25 · Version-control baseline and calibrated snapshot instrument

Status: Accepted

### Version-control and cloud-sync boundary

- The complete workspace entered Git on branch `main` at baseline commit `91f11dcc4b5c95826cdee31fd48be1b20234abaf`. Annotated tag `frozen-engines-2026-07` pins that commit as the pre-calibration frozen-engine baseline.
- Build products and user-local state are excluded through `.gitignore`, including `.build`, `.swiftpm`, `DerivedData`, `xcuserdata`, Xcode result bundles, archives, and platform build artifacts.
- The workspace is inside `~/Documents`, which the local File Provider reports as the `com.apple.CloudDocs.iCloudDriveFileProvider` domain. The workspace was uploaded and synchronization was active during this audit.
- To prevent iCloud from syncing or conflicting with Git objects, refs, locks, and journals, the actual Git directory lives outside the File Provider domain at `/Users/lundychan/.local/share/git-repositories/exhibit-ver-1.git`. The workspace `.git` file contains only an absolute `gitdir:` pointer. `fileproviderctl` reports no File Provider item for the external repository directory.
- Tradeoff: the absolute `.git` pointer is intentionally machine-local. Copying only the iCloud workspace to another Mac will not carry its repository history and the pointer will be invalid there. Recovery or migration must clone from a remote once one exists, or copy/recreate the separate Git directory and repair the pointer explicitly.

### Frozen-protocol revision

- The snapshot comparator is a measuring instrument, not part of either frozen rendering engine. Calibrating the comparator may change only test-side comparison logic; engine source, layout and design constants, and golden PNGs remain frozen.
- Same-coordinate RGBA comparison now accepts a render only when both conditions hold: every channel differs by at most `1/255`, and changed pixels account for at most `0.2%` of the image.
- The comparator performs no translation search, registration, blur, resampling, or image alignment. Dimension or pixel-format mismatches, a channel difference above `1/255`, a changed-pixel ratio above `0.2%`, and actual layout displacement continue to fail.
- Existing test-count neutrality is retained. The deterministic-render test also calibrates the instrument in memory at the tolerance boundary and verifies rejection of `2/255`, `>0.2%`, and a one-point layout shift.
- The tolerance is justified by `Analysis/FifthStepSnapshotDiagnostics.md`: five same-host runs produced pixel-identical current renders, while the six drifting goldens differed by at most `1/255` across only `0.004583%`–`0.114005%` of pixels.
- SHA-256 manifests for all 32 golden PNGs are stored at `Analysis/SnapshotDiagnostics/golden-before.sha256` and `golden-after.sha256`; they compare byte-for-byte equal.

### Pinned snapshot baseline

- New reference host: macOS 27.0 build `26A5388g`.
- New reference Xcode: Xcode 26.6 build `17F113`.
- New reference Swift: Swift 6.3.3 (`swiftlang-6.3.3.1.3`).
- With this host/toolchain and calibrated instrument, the full package gate returns to 104/104. The temporary 95-test non-snapshot exception is retired; App acceptance still independently requires its complete test target to pass.
