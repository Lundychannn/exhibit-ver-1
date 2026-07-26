# Cover Chain Acceptance

Date: 2026-07-26

## Fixed input

- Title: `Denied Manual Acceptance`
- Seed: `1116236409015367857`
- Palette version: `v2`
- Viewport: `72 × 54 pt` at `3×` (`216 × 162 px`)
- Aspect ratio: landscape `4:3`

The input is read from an existing persisted simulator record. Both render paths receive the same three package contract values.

## Render paths

- App: `HistoryView` → `ExhibitionCoverThumbnail` → `CoverSourceResolver` → `ResolvedCoverView` → package `ExhibitionPosterCard`.
- Package reference: an external temporary harness imports the public `ExhibitionPosterAppIntegration` product and renders `ExhibitionPosterCard` directly. It does not copy or modify package source.

The rounded outer corners in the App crop are expected: the history row applies its own six-point thumbnail clip after the shared card renderer. The card viewport and internal rendering remain the package-owned `4:3` contract.

## Files

- `app-history-full.png`: unscaled iOS Simulator screenshot.
- `app-render.png`: exact `216 × 162 px` App thumbnail crop.
- `package-renderer.png`: direct public package-card render at the same viewport and scale.
- `side-by-side.png`: App resolver result (left) and package card (right).
- `app-generated-before-reroll.png` / `app-generated-after-reroll.png`: confirmation preview before and after “換一張”; the seed changes from `2383424725441010319` to `3163939817660990020`.
- `app-generated-saved.jpg`: the new record appears in history immediately after save.
- `app-generated-persisted-after-relaunch.jpg`: the same record and cover after terminating and relaunching the App. The SQLite store holds seed `3163939817660990020`, title `Step 6 Generated Acceptance`, and palette `v2`.
- `app-photo-picker-selected.jpg`: a real PhotoKit asset selected in the iOS 26.5 Simulator picker.
- `app-photo-reference-date-prefill.jpg`: the selected asset returned as one reference input and prefilled its `9 Aug 2012` capture date before the run was canceled.
- `app-photo-saved-history.jpg`: a complete second run saved `Step 6 Photo Acceptance`; the confirmation resolver reported `相冊首圖`, and history immediately rendered that asset.
- `app-photo-persisted-after-relaunch.jpg`: the same PhotoKit thumbnail after terminating and relaunching the App. The store retains identifier `9F983DBA-EC35-42B8-8773-B597CF782EDD/L0/001`, `sortOrder = 0`, and `availability = available`.

## Simulator-only clipboard deviation

iOS 26.5 Simulator stalls while synchronously querying general-pasteboard metadata. The device build still performs the non-reading `UIPasteboard.hasImages` probe on entry and reads `UIPasteboard.image` only after the user taps the paste affordance; the simulator build suppresses the entry affordance. The injected test service verifies detection without reading, the user-initiated read, add-only PhotoKit save, and specified-cover reference creation.
