# Step 7 History List Acceptance

Date: 2026-07-26
Simulator: iPhone 17 Pro, iOS 26.5
Host baseline: macOS 27.0 / Xcode 26.6 / Swift 6.3.3

## Dataset

- Injected 132 temporary records across 2014–2026.
- 12 records used `wantToSee` with no visit date.
- 48 visited records covered the current month plus the previous eleven calendar months.
- 72 visited records covered older calendar years.
- Six venues and ratings 1–5 were distributed across the dataset.
- One record deliberately mixed diacritic and width variants: `Musée Ａrt Normalized`.

The fixture existed only behind temporary Debug launch arguments. After acceptance, all 132 records and their six fixture venues were deleted from the simulator store, and both the seed/cleanup and preloaded-search hooks were removed from App source.

## Results

- The undated “想看” group appeared first with a count of 12.
- Recent visited records appeared in monthly sections with correct section counts; older records appeared in yearly sections.
- The right-edge scrubber jumped from the first group to the 2015 yearly section.
- Selecting `看過`, `Step 7 QA Venue 1`, and `4★` together returned only the four records satisfying all three categories.
- Search `musee` matched `Musée Ａrt Normalized`. With `看過`, `Step 7 QA Venue 6`, and `3★` still active, the combined result remained the single matching record and the toolbar displayed all active values.
- Repeated full-height swipes and long-distance year jumps kept rows responsive while generated-cover thumbnails were resolved lazily. No visible scroll stall or runtime warning was observed.
- A post-cleanup launch showed only the five pre-existing acceptance records. A direct read-only store query also returned `0` matching fixture records, `0` matching fixture venues, and `5` total remaining exhibition records.

## Automation note

Direct keyboard focus through the Xcode runtime accessibility driver blanked its iOS 26.5 capture surface and logged the runtime’s duplicate accessibility-bundle warning. Search rendering was therefore exercised with a temporary Debug preloaded query/filter state, while normalized matching and search/filter composition were independently covered by App tests. The temporary hook was removed before final verification.
