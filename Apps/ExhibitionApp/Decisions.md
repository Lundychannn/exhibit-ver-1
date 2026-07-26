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

## 2026-07-26 · Cover-source chain and clipboard boundary

Status: Accepted

### One resolver for every cover surface

- `CoverSourceResolver` is the App-owned adapter between persisted records, PhotoKit availability, and the frozen generated-cover renderer. Confirmation and history surfaces must feed the same resolution input into this resolver instead of duplicating priority logic.
- Resolution order is user-specified `coverPhotoIdentifier`, then the photo whose stored `sortOrder` is exactly `0`, then the related package-owned `ExhibitionCoverRecord`. An unavailable photo is marked `unavailable` and resolution continues to the next tier; a usable photo is marked `available`.
- PhotoKit may issue an interim `nil` image-manager callback before the requested local or iCloud-backed thumbnail arrives. The App's thumbnail adapter ignores that transitional callback and completes only with an image or an explicit cancellation/error, so a newly selected usable asset is not misclassified as a failed cover render.
- The generated cover is the non-failing terminal source. Normal creation always persists an `ExhibitionCoverRecord`; the resolver additionally synthesizes a deterministic descriptor only as defensive compatibility for malformed development data that predates that relationship.
- Both confirmation and history render through `ResolvedCoverView`. The card viewport remains the frozen integration contract's landscape `4:3` ratio (`PosterAspectRatio.landscapeFourToThree`); the App does not derive a different crop or copy package rendering code.

### Generated-cover reroll

- “換一張” appears only when the resolver selected the generated tier. It replaces the draft seed with a new nonnegative random value that is guaranteed to differ from the current seed.
- The confirmation preview updates from that draft seed, and the ordinary creation service persists the same seed into `ExhibitionCoverRecord`. There is no separate transient preview seed.

### Clipboard privacy and PhotoKit ownership

- On device, entering the flow lazily resolves `UIPasteboard.general` and calls only `hasImages`. This is a detection query and does not read clipboard image data; it decides whether the optional “貼上作封面” affordance is visible. Constructing the service itself does not touch the general pasteboard.
- Actual clipboard access occurs only after the user taps that affordance, at which point `UIPasteboard.image` is read. The image is written to the user's photo library through the existing add-only PhotoKit service, and the returned `PHAsset.localIdentifier` becomes both a `PhotoReferenceRecord` input and the exhibition's specified cover identifier.
- The App never stores clipboard image bytes in its own persistence or filesystem. If reading, writing, or resolving the new PhotoKit asset fails, the flow stays usable and the generated cover remains available.
- iOS 26.5 Simulator stalls the app process while synchronously obtaining general-pasteboard metadata, including the otherwise non-reading `hasImages` probe. Simulator builds therefore report no clipboard image at this entry point; injected service tests cover detection, user-initiated read, add-only save, and reference creation. Device builds retain the production `hasImages` contract. This is an acceptance-environment deviation, not a change to the device behavior.

### Deferred scope

- This step adds only confirmation and history-list cover surfaces. Exhibition detail, gallery, full-screen photo viewing, share cards, and final visual styling remain deferred.

## 2026-07-26 · History query and list contract

Status: Accepted

### Grouping and ordering

- “近一年” is implemented as the current calendar month plus the preceding eleven complete calendar-month buckets. The boundary is the first day of that oldest included month, so one month can never be split between a monthly and yearly section.
- Visited records inside that twelve-month window are grouped by month; older visited records are grouped by calendar year. Records with `wantToSee` status, plus incomplete development drafts that still have no visit date, share the undated “想看” section.
- The “想看” section is intentionally sorted first for the plain V1 surface. Its placement is isolated in query-layer ordering and remains a reversible presentation decision pending the Figma design.
- Rows inside the list are newest-first. The query result separately exposes visited records for a requested year in oldest-first visit-date order; this is the stable feed intended for the frozen hanging-wall engine in the next step.

### Query and UI boundary

- SwiftData performs a broad, deterministic fetch while normalized search, composable status/venue/rating filters, grouping, and wall-feed ordering remain pure query-layer transformations in `Domain/Queries`.
- Search reuses `RecordNormalization` for exhibition titles, venue canonical keys, and aliases. Search and all selected filter categories are intersected; multiple selections inside one category are unioned.
- The plain list uses `ScrollViewReader` with `LazyVStack`, pinned system section headers, and a right-edge year scrubber. It reuses the existing cover resolver and adds no detail navigation, wall UI, batch operation, custom navigation background, or glass treatment.
- The filter surface is an ordinary system sheet. Active filters remain visible from the toolbar and can be cleared with one action.

## 2026-07-26 · Year exhibition hall and frozen wall-engine contract

Status: Accepted

### Wall identity and persistence

- The history tab defaults to the wall surface and retains the existing list behind a native two-option segmented picker. This changes presentation only; it does not duplicate or mutate exhibition records.
- V1 exposes one room per recorded year, represented by `YearWallState(year, roomOrdinal: 0, wallSeed)`. The store API accepts other ordinals so a future room-splitting rule does not require a state-contract rewrite.
- The first visit to a year inserts a randomly seeded `YearWallState`; subsequent visits fetch the same row. “換一種掛法” persists a different `wallSeed`, including a deterministic one-step fallback if a random generator repeats the current value.
- `wallSeed` controls hanging geometry only. It never reads or writes any `ExhibitionCoverRecord.seed`, and changing a cover seed never changes wall identity.

### Record-to-wall adapter

- The adapter consumes `ExhibitionHistoryQueryResult.orderedRecords(forYear:)` without reordering it. Every record passes through `CoverSourceResolver`, so specified-photo, album-first, availability downgrade, and generated fallback behavior remains identical to the list and confirmation surfaces.
- Transient `PhotoAssetMetadata` now carries `PHAsset.pixelWidth` and `pixelHeight`. A resolved photo contributes that actual width/height ratio to `HangingWallItem`; the frozen engine remains responsible for applying its approved 0.66–0.75 display clamp.
- Generated covers contribute the frozen wall engine’s intrinsic `0.75` ratio. Wall cards follow `HangingWallPreviewRenderer`, rendering `ExhibitionPosterCover` from a 3:4 source and passing `placement.width / placement.height` as `visibleViewportAspectRatio`. The list’s landscape 4:3 wrapper is intentionally not reused on the wall.
- The provisional featured rule selects the first chronologically ordered record with the year’s highest non-nil rating. A tie therefore remains deterministic and produces exactly one featured item. The rule is isolated as `HangingWallFeaturedRule` for later Figma/product revision.

### Surface and performance boundary

- `HangingWallEngine.layout(items:wallSeed:containerWidth:)` is the only geometry source, and `HangingWallSurface` is the only positioning surface. App code owns only injected photo or generated card content.
- The phone wall width is capped at the frozen preview renderer’s 348-point acceptance width and centered when more space exists. Smaller containers pass their actual available width.
- Cover resolution occurs in a cancellable view task when the selected year changes. Photo cards display a placeholder immediately and request their PhotoKit thumbnails asynchronously; unavailable references retain the resolver’s generated fallback behavior.
- The year introduction is a deterministic plain-text summary of exhibition count and most frequent venue. Its wording and the featured rule remain provisional pending Figma and copy review.
- Card taps, exhibition detail navigation, sharing, and list-side behavior changes remain outside this step.

## 2026-07-26 · Exhibition detail and photo-gallery contract

Status: Accepted

### Navigation and editing boundary

- Wall placements and list rows both push the same stable `HistoryRoute.exhibitionDetail(UUID)` through the history tab’s existing `NavigationStack`. The detail destination fetches the record by identifier and does not create a second navigation stack or duplicate record state.
- The plain detail surface displays the resolved cover, title, venue, exhibition period, visit date, status, rating, public review, and private note. This step exposes only rating plus the two notes for editing; title, venue, dates, status, tags, and full-record editing remain deferred until the Figma flow is settled.
- Detail mutations are centralized in the App-owned `ExhibitionDetailService`. Every mutation updates `updatedAt` and saves the existing V1 schema; no schema version or migration was added.

### Gallery and viewer

- Photo references are ordered by `sortOrder`, with `localIdentifier` as a deterministic tie-break only. The detail gallery uses a two-column waterfall `Layout` with stable reference identity and actual PhotoKit pixel ratios when available.
- Gallery thumbnails reuse `AssetThumbnailView`, so unavailable assets retain their reference, show the existing placeholder, and persist their availability state. Thumbnail and original-image loads remain asynchronous.
- The full-screen viewer uses a page-style `TabView` for horizontal paging. Only the selected page requests original image data. `MagnifyGesture` applies a bounded 1×–5× scale, and a single tap on the photo toggles the standard navigation bar and the plain bottom editing controls.
- A photo’s existing one-line `artworkNote` is edited and persisted from the viewer. Reordering is intentionally absent.

### Cover, addition, and removal semantics

- Setting a photo as cover writes only `ExhibitionRecord.coverPhotoIdentifier`; clearing it writes `nil`. Every detail, list, and wall surface continues to use `CoverSourceResolver`, so the visible result immediately follows specified photo → `sortOrder == 0` → generated cover.
- The wall reload identity includes specified cover, ordered photo-reference signatures, and generated-cover parameters. Returning from detail therefore re-resolves a changed cover without changing the hanging plan or wall seed.
- The default add-photo surface queries accessible PhotoKit image assets whose `creationDate` falls from the start of the calendar day before the visit through the end of the calendar day after it. The system `PhotosPicker` remains available as the complete-library path, including the existing limited-library expansion check before references are saved.
- PhotoKit accepts `creationDate` as the production fetch predicate and sort key. The iOS 26.5 runtime rejects `localIdentifier` as a `PHFetchOptions` sort descriptor even though it is fetchable metadata, so equal-date identifier tie-breaking happens deterministically in App memory.
- New references continue from the current maximum `sortOrder`; existing identifiers are skipped rather than moved or duplicated. Removing a reference deletes only its SwiftData row, clears the specified cover if it pointed to that row, and never sends a deletion request to the user’s system photo library.

### Deferred scope

- Full exhibition editing, drag reordering, batch photo management, backfill guidance, share cards, and final visual styling remain deferred.

## 2026-07-26 · Historical photo backfill contract

Status: Accepted

### Optional entry and authorization visibility

- The automatic backfill invitation is an inline card in the empty history surface, never a launch-blocking modal. Responding with either “開始回填” or “跳過” writes `history.backfill-onboarding.did-respond` through `@AppStorage`, so the automatic invitation does not return.
- The profile tab owns a permanent “回填過去的展覽” entry independent of that onboarding flag. Both entry surfaces are hidden only after PhotoKit reports a real denied or restricted state.
- App authorization now preserves PhotoKit’s `notDetermined` state instead of collapsing it into `denied`. This is required so a clean install can show the optional entry and request access only after the user chooses to enter. The existing public operational branches remain full, limited, and denied.

### Calendar browsing and limited access

- Backfill browses one user-selected calendar month at a time through the existing `PhotoLibraryServing.assets(in:)` API. Selection is held by stable local identifier and survives month changes; the App does not scan the full library to infer exhibitions automatically.
- Limited access shows only currently accessible assets. Its management action reuses `presentLimitedLibraryPicker()`, then reloads the whole current month while preserving selections made in other months. Denied access closes the flow and causes both entries to disappear.
- Assets already referenced by an exhibition are excluded because `PhotoReferenceRecord.localIdentifier` is globally unique in the V1 schema.

### Grouping and creation

- Selected assets with a creation date are grouped by `Calendar.startOfDay(for:)` using the user’s current calendar and time zone. Groups and photos inside each group are oldest-first with identifier tie-breaking. Undated assets cannot form a dated exhibition group and are not submitted.
- Each day group is reviewed sequentially. OCR and personal-venue suggestions reuse `ManualEntryAssistance`; no new recognition pipeline or online venue source was introduced, and recognition remains non-blocking with no failure UI.
- Every confirmed group maps to `ExhibitionCreationInput` and is saved exclusively by `ExhibitionCreationService`. That service remains responsible for venue normalized-key upsert, ordered photo references, fallback `ExhibitionCoverRecord`, random seed generation, and persistence.
- A group is `complete` only when both title and venue satisfy the existing complete-record contract. Either field may be left blank in this plain backfill form, in which case the group is saved as `needsReview`; a blank title therefore always enters the pending-review queue as required.
- Automatic full-library scanning, location clustering, pending-review management, and final visual styling remain deferred.

## 2026-07-26 · Statistics and local-export contract

Status: Accepted

### Statistics population

- Every statistic has one shared population: `status == visited`, `ingestionState == complete`, and a non-nil visit date. `wantToSee` records and `needsReview` drafts never contribute to annual counts, venue frequencies, monthly rhythm, available-year choices, or rating distribution.
- Annual count, top venues, and rating distribution follow the selected data year. The top-venue result is capped at exactly five; equal counts are ordered deterministically by normalized venue key, then canonical display name.
- “近十二個月” means the twelve calendar months ending in the current calendar month and remains a rolling cross-year series. It intentionally does not become a January–December series when the selected-year control changes.
- Rating distribution always emits rows for one through five stars, including zero-count rows. Nil and out-of-range ratings are not counted.

### Export boundary and format

- Export is a local snapshot only: the App fetches the existing SwiftData rows, writes a temporary JSON or CSV file, and passes its file URL to the system `UIActivityViewController`. No export service performs a network request, and no cloud-backup, import, or share-card path is introduced.
- JSON format version `1` is a full relational snapshot. It includes every exhibition regardless of status or ingestion state, the venue and tag libraries, every photo reference, each exhibition’s generated-cover `title`/`seed`/`paletteVersion` descriptor, and all persisted `(year, roomOrdinal, wallSeed)` rows. Stable keys and identifiers reconnect relationships without adding fields to the V1 schema.
- JSON dates use the encoder’s ISO 8601 strategy. CSV dates use Foundation’s ISO 8601 representation. CSV is UTF-8 with RFC 4180-style quoting: any field containing a comma, quote, carriage return, or line feed is quoted, and embedded quotes are doubled.
- CSV includes both the public short review and private note so long-form text exercises the same escaping contract. It remains one logical record per exhibition even when a quoted field contains physical line breaks.

### Deferred scope

- Statistics visuals remain plain text and progress bars pending Figma. Settings and pending-review destinations remain disabled. Share cards, import, cloud backup, and final chart design remain deferred.

## 2026-07-26 · Per-step version-control cadence

Status: Accepted

- Beginning with Step 12, every implementation step is committed immediately after that step's acceptance gates pass.
- Each commit subject or body must name the corresponding step number and summarize its accepted scope. A step is not considered handed off until its final report includes the resulting full commit hash.
- Acceptance artifacts produced for that step belong in the same commit as the implementation unless the step explicitly establishes a different archival boundary.
- Steps 6 through 11 predate this cadence and are intentionally captured in one consolidated commit because their accumulated working-tree changes cannot be separated retrospectively without risking false history.

## 2026-07-26 · Single-exhibition share-card contract

Status: Accepted

### Deterministic image geometry

- The IG Story output is a 540 × 960-point SwiftUI canvas rendered at an explicit scale of 2. `ImageRenderer.proposedSize` is set to that logical canvas, producing exactly 1080 × 1920 pixels without reading the current screen or environment display scale.
- The renderer requires a `CGImage` result and validates its actual width and height before any file is shared. A wrong-size or non-bitmap result is an error rather than a best-effort export.
- The V1 card is one warm-white, system-typography composition containing only resolved cover, exhibition title, canonical venue name, and visit date. Ratings, reviews, watermarks, copy generation, and alternate templates remain out of scope pending Figma.

### Photo preload and cover fallback

- `ImageRenderer` is treated as a synchronous snapshot boundary. A photo-backed cover never embeds an asynchronous PhotoKit view: the service first resolves the normal cover chain, awaits `originalImageData`, decodes it to an immutable `UIImage`, and only then constructs the render payload and calls the renderer.
- If the selected photo cannot supply decodable original data, its `PhotoReferenceRecord` is retained and marked unavailable, and the share card renders the exhibition's generated-cover descriptor instead. Records without photos enter that same generated path directly.
- Generated covers remain pure SwiftUI and use the frozen poster engine through its existing `title`/`seed`/`paletteVersion` contract. No package source or persisted schema changes are introduced.

### Sharing boundary

- The detail toolbar starts generation and shows one plain progress indicator while work is active. The finished bitmap is atomically written as a local PNG and passed by file URL to the standard system activity sheet.
- The App performs no share-card network request and does not save directly to Photos. Saving to the photo library remains an explicit user-selected system share-sheet action.

## 2026-07-26 · Needs-review queue and plain-V1 closure

Status: Accepted

### Draft completion and deletion

- `ExhibitionCreationService` is the only persistence path for both initial creation and needs-review completion. Its update operation revalidates the complete-record contract, preserves the record identity, photo artwork notes, creation timestamp, and generated-cover identity, then changes `ingestionState` to `complete`.
- Venue resolution continues to use the normalized personal-library key. Updating a draft to the same venue does not increment usage twice; changing from one venue to another decrements the previous usage and increments the resolved destination once. Completing a venue-less draft against an existing normalized venue reuses that record.
- Deleting from the queue is restricted to `needsReview` records. SwiftData cascade deletion removes the draft's `PhotoReferenceRecord` and generated-cover relationships, while no PhotoKit deletion API is called; system-library originals remain untouched.
- Cascade child attributes are materialized before deletion. This keeps still-alive SwiftUI tab stacks from observing an unresolved `ExhibitionCoverRecord` or photo fault after SwiftData detaches the deleted graph.
- Queue completion immediately enters the existing statistics eligibility rule and leaves the needs-review query. SwiftData observation supplies the corresponding profile badge, queue, history list, wall, and statistics updates without a parallel cache.

### Shared form and navigation

- Manual creation and draft completion share `ManualEntryForm` and `ManualExhibitionDraft`. The queue editor exposes the established fields, OCR chips, and personal-venue autocomplete, but saves through the update operation rather than creating a second exhibition.
- The profile tab retains its independent `NavigationStack`. Statistics, export, needs review, and settings are all native `NavigationLink` destinations; the needs-review row displays the live pending count.
- Queue empty state uses `ContentUnavailableView`. Draft deletion requires an explicit destructive confirmation whose copy states that only App references are removed.

### Settings and V1 boundary

- V1 settings intentionally contain only current PhotoKit read/write authorization, a standard jump to the App's system Settings page, and bundle version/build metadata.
- Cloud backup, theming, notifications, import, and all other undecided preferences remain outside `v1-plain`.
- `v1-plain` identifies the accepted plain-UI, full-function V1 baseline. Figma work may restyle these screens later but must preserve the persistence, service, navigation, and engine-adapter contracts recorded here.
