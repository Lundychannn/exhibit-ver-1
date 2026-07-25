# Tenth-batch translation-voice comparison artifacts

Archive note (2026-07-21, batch 11): these PNGs preserve the original research-only comparison. The approved mapping now lives in `ExhibitionPosterLayout`; the executable's research overlay and private mapping have been removed. Current production acceptance renders are in `Artifacts/EleventhBatchFrozen/`.

Research-only comparison. No family assignment is written to `ExhibitionPosterLayout` production defaults.
Confirmed inputs used by every render: T1 168pt; T2 112pt; minimum clearance 0.75× secondary x-height; production vertical offset 5pt.

- `full-member-current-vs-proposed.png`
- `wall-30-uniform-compactMedium.png`
- `wall-30-family-proposal.png`
- `wall-30-side-by-side.png`

Family proposal: F1 quiet field → C; F2 axial signal → A; F3 balanced geometry → B.
The full-member board distinguishes 8 title layouts, 8 motifs, and 4 patterns. Decoration-member rows use frozen v1 reconstruction only so every enum case, including `none`, can be exposed without adding a production override.

| Kind | Member | Family | Proposed recipe | Fixture | Seed | Palette | Evidence note |
|---|---|---|---|---|---:|---|---|
| TITLE LAYOUT | `monumental` | F1 · QUIET FIELD | C / `quietRegular` | AR | 10100 | v2 | title-safe envelope 59.8% |
| TITLE LAYOUT | `stacked` | F1 · QUIET FIELD | C / `quietRegular` | TH | 10101 | v2 | title-safe envelope 50.4% |
| TITLE LAYOUT | `verticalColumns` | F2 · AXIAL SIGNAL | A / `spacedSemibold` | JA | 10102 | v2 | title-safe envelope 41.9% |
| TITLE LAYOUT | `splitGrid` | F1 · QUIET FIELD | C / `quietRegular` | JA | 10103 | v2 | title-safe envelope 53.8% |
| TITLE LAYOUT | `edgeBand` | F2 · AXIAL SIGNAL | A / `spacedSemibold` | JA | 10104 | v2 | title-safe envelope 21.1% |
| TITLE LAYOUT | `bilingualCross` | F1 · QUIET FIELD | C / `quietRegular` | AR | 10105 | v2 | title-safe envelope 65.1% |
| TITLE LAYOUT | `rightToLeftBlock` | F2 · AXIAL SIGNAL | A / `spacedSemibold` | AR | 10106 | v2 | title-safe envelope 41.0% |
| TITLE LAYOUT | `denseEditorial` | F1 · QUIET FIELD | C / `quietRegular` | ZH | 10107 | v2 | title-safe envelope 55.8% |
| MOTIF | `none` | F3 · BALANCED GEOMETRY | B / `compactMedium` | AR | 8 | v1 | v1 reconstruction member; omitted by v2 selection |
| MOTIF | `circle` | F3 · BALANCED GEOMETRY | B / `compactMedium` | TH | 18 | v1 | existing path geometry; not a title layout |
| MOTIF | `arc` | F2 · AXIAL SIGNAL | A / `spacedSemibold` | ZH | 2 | v1 | existing path geometry; not a title layout |
| MOTIF | `quarterCircle` | F3 · BALANCED GEOMETRY | B / `compactMedium` | JA | 13 | v1 | existing path geometry; not a title layout |
| MOTIF | `diagonalLine` | F2 · AXIAL SIGNAL | A / `spacedSemibold` | KO | 0 | v1 | existing path geometry; not a title layout |
| MOTIF | `colorBand` | F2 · AXIAL SIGNAL | A / `spacedSemibold` | AR | 15 | v1 | existing path geometry; not a title layout |
| MOTIF | `offsetFrame` | F3 · BALANCED GEOMETRY | B / `compactMedium` | TH | 7 | v1 | existing path geometry; not a title layout |
| MOTIF | `concentricLines` | F3 · BALANCED GEOMETRY | B / `compactMedium` | ZH | 13 | v1 | existing path geometry; not a title layout |
| PATTERN | `none` | F3 · BALANCED GEOMETRY | B / `compactMedium` | JA | 0 | v1 | texture clipped inside motif; no independent anchor |
| PATTERN | `dotGrid` | F3 · BALANCED GEOMETRY | B / `compactMedium` | KO | 0 | v1 | texture clipped inside motif; no independent anchor |
| PATTERN | `parallelLines` | F3 · BALANCED GEOMETRY | B / `compactMedium` | AR | 7 | v1 | texture clipped inside motif; no independent anchor |
| PATTERN | `concentricRings` | F3 · BALANCED GEOMETRY | B / `compactMedium` | TH | 32 | v1 | texture clipped inside motif; no independent anchor |
