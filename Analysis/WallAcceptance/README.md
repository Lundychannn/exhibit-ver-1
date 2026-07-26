# Step 8 Hanging Wall Acceptance

Date: 2026-07-26
Simulator: iPhone 17 Pro, iOS 26.5
Host baseline: macOS 27.0 / Xcode 26.6 / Swift 6.3.3

## Acceptance data

- Preview year 2041: three generated covers in chronological order, primary titles `明日檔案`, `FORM AND MEMORY`, and `光の余白`; cover seeds `20_260_700...20_260_702`; palette v2; no featured record; wall seed A `80_803`.
- Performance year 2042: 55 generated covers across one year, ratings 1–5, one deterministic highest-rating featured record, wall seed `85_050`.
- Both years used `roomOrdinal = 0` and dedicated `Step 8 QA` venues.

The fixture existed only behind temporary Debug launch arguments. After acceptance, all 58 records, both fixture venues, both `YearWallState` rows, and the seed/cleanup hooks were removed.

## Results

- The history tab opened on the wall by default and switched back to the unchanged formal list through the native segmented control.
- Year switching from 2042 to 2041 changed the ordered record feed, introduction, and wall plan correctly.
- The 55-item year loaded without blocking navigation and remained visually responsive during repeated full-height scrolling.
- Seed A matched the package renderer’s one-row `largeStack` geometry at the shared 348-point wall width.
- “換一種掛法” changed the 2041 wall seed from `80_803` to `2_606_913_010_262_049_159` without changing cover seeds.
- After terminating and relaunching the App, reselecting 2041 reproduced seed B exactly. The cropped wall regions of the before/after JPEG captures are pixel-identical (`PSNR = ∞`).
- A post-cleanup store query returned zero fixture records, zero fixture venues, zero 2041/2042 wall states, and five original exhibition records.

## Visual artifacts

| Artifact | Purpose |
|---|---|
| `app-vs-package-seed-a.png` | App on the left; official `HangingWallPreviewRenderer` output on the right |
| `app-seed-a-vs-b.png` | Same year and covers with wall seed A/B |
| `app-seed-b-vs-relaunch.png` | Seed B before and after process relaunch |
| `app-55-items-top.jpg` | Performance year at the top |
| `app-55-items-scrolled.jpg` | Performance year after full-height scrolling |
| `package-preview-seed-a.png` | Unmodified package renderer output |
| `package-renderer-manifest.md` | Manifest emitted by the package executable |

## Comparison boundary

The App and package sides share primary titles, cover seeds, palette version, item order, featured state, wall seed, engine configuration, 348-point container width, 3:4 generated source ratio, and placement viewport ratio. The package fixture also supplies renderer-only secondary titles and explicit language values; App persistence currently stores only the primary generated-cover title, seed, and palette version. Therefore typography details involving the secondary line are intentionally not identical, while geometry, viewport cropping, palette, and primary-title behavior remain directly comparable.
