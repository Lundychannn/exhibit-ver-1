# Poster Palette v2 四方案對決紀錄

狀態：**Decision archived / B frozen as paletteVersion.v1**  
日期：2026-07-19

此文件只保留第四批裁決歷史。第五批已以分層生成候選取代第 28、30 條；現行候選與新四牆見 `LayeredPaletteV2CandidateSpecification.md`。本文件記錄的 B 仍是舊展覽 `.v1` 對照，不再是新建封面的預設。

## 1. 基準色實測

使用正式程式相同的 sRGB 線性化與 OKLab／OKLCH 轉換矩陣：

| 基準色 | OKLCH L | C | H |
| --- | ---: | ---: | ---: |
| `#B3C9B1` | 0.812620811 | 0.040873453 | 142.896976° |
| `#4C79A1` | 0.560486451 | 0.079797132 | 246.608660° |

因此 v2 候選背景 L 使用兩基準值形成的 `0.560486451…0.812620811`；B 方案 C 使用 `0.040873453…0.079797132`。標準 OKLCH 下 `#B3C9B1` 的 H 是約 142.897°，不是 115°。

驗證：`testV2ReferenceColorsMeasureToDeclaredOKLCHValues`。

## 2. 色相重新策展

- v2 錨點：`[112, 128, 142.896976, 158, 176, 205, 225, 246.608660, 266, 286]`。
- 抖動：每錨 ±12°，仍由 title+seed 決定。
- 原始未裁切色相研究：`Artifacts/palette-v2-continuous-hue-study.png`。
- 研究中點：L `0.686553631`、C `0.060335293`。
- 人眼圈定的新排除段：72–108°；標記版在 `Artifacts/palette-v2-continuous-hue-study-annotated.png`。
- 舊 50–130° 排除完全作廢；112° 錨與其抖動可合法進入舊區間，鼠尾草綠基準 142.897° 保留。

驗證：`testV2HueStudyUsesNewExclusionInsteadOfLegacyInterval`。

## 3. 四個候選方案

四面牆共用完全相同的 50 組 title、seed、layout、motif 與 pattern，只替換 palette scheme。

| 方案 | L | C | 用途 |
| --- | --- | --- | --- |
| A1 `neutralLowChroma` | v2 基準範圍 | 0.005–0.015 | 最接近灰階，只有微弱色相傾向 |
| A2 `neutralHighChroma` | v2 基準範圍 | 0.015–0.030 | A 的較有色版本 |
| B `morandiV2` | v2 基準範圍 | 0.040873453–0.079797132 | 兩基準色導出的莫蘭迪帶 |
| C `pastelV1` | 0.886–0.894 | 0.024–0.031 | 現行淺粉彩對照組 |

輸出位於 `Artifacts/PaletteV2Comparison/`，並另有 `four-scheme-side-by-side.png`。

驗證：`testV2ComparisonSchemesAreDeterministicAndStayInsideTheirBands`。

## 4. 雙文字模式

- 候選門檻由初值 0.70 校正為 OKLCH L `0.62`。原因是 L 接近 0.70 時，即使純白也可能無法對背景達 3:1；0.62 可讓主標的淺色收斂方向在候選色域內成立。
- 背景 L < 0.62：`.light`，初始米白 L 0.90–0.96、C 0.008–0.018，與背景同 H；不足時每次 L +0.03。
- 背景 L ≥ 0.62：`.dark`，初始深墨 L 0.18–0.28、C 0.025–0.055；不足時每次 L −0.03。
- 主標至少 3:1。眉題／頁尾至少 4.5:1；若主標選定方向在中間明度無法讓 metadata 達 4.5:1，metadata 允許採相反方向收斂，主標模式不變。

驗證：`testDeepBackgroundTitleConvergesByLightening`、`testLightBackgroundTitleConvergesByDarkening`、`testV2ComparisonSchemesAreDeterministicAndStayInsideTheirBands`。

## 5. 深底裝飾與 edgeBand

| 背景／墨模式 | 裝飾方向 | 合成對比地板 | 對比上限 |
| --- | --- | ---: | ---: |
| 淺底／深墨 | 背景 L −0.10 | 1.10:1 | 主標對比 ×0.50 |
| 深底／淺墨 | 背景 L +0.10 | 1.12:1 | 主標對比 ×0.55 |

- edgeBand 的 band 固定取 `titleColor`，band 內文字取 `background`；因此會隨 `.light`／`.dark` 同步反轉，不再依靠可能失去對比的近黑 accent。
- 深／淺 edgeBand snapshots：`v2-edge-band-deep.png`、`v2-edge-band-light.png`。

驗證：`testV2DecorationProfilesRespectDeepAndLightBackgroundBounds`、`testV2DeepAndLightEdgeBandSwitchInkDirection`。

## 6. 凍結結果

B `morandiV2` 勝出並以候選牆實際使用的精確常數凍結為 `paletteVersion.v1`。固定輸出由 `testV1PaletteGoldenOutputNeverChanges` 守門；四面牆、總覽與兩張情境圖同步複製至 `Artifacts/V1DecisionArchive/`。唯一正式常數表改由 `PosterSystemFinalSpecification.md` 管理。

## 7. 生產情境複核

QA 牆之外，A2 與 B 已各自放入相同奶油白清單情境；每張含四張 4:3 生成封面與四張真實海報縮圖：

- `Artifacts/PaletteV2Comparison/production-context-a2-list.png`
- `Artifacts/PaletteV2Comparison/production-context-b-list.png`

情境裁決結果：B 比 A2 保留更清楚的色彩身份，仍能在奶油白介面及真實海報縮圖旁退位，因此選 B。文字流與極端標題驗證見 `Supplement36To38Validation.md`。
