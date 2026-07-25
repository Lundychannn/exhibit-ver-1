# 封面引擎 v2：尺寸分級、雙語角色與碰撞規格

日期：2026-07-20；Frozen：2026-07-21（第十一批一次性收官）  
狀態：**Frozen**；`T1/T2`、碰撞／淨距、A/B/C、F1/F2/F3 指派與原生 secondary 路徑均已落地  
適用邊界：封面呈現層；不修改 v2 色彩、裝飾、掛法模板、掛法幾何或掛法常數  

## 1. 尺寸分級硬規

分級只看封面實際可見寬度 `renderWidth`。若封面被外層 `.fill` 置中裁切，呼叫端須以 `visibleViewportAspectRatio` 告知中央可見視口；背景與裝飾仍鋪滿原生封面，所有文字只在可見視口內排版。

| 寬度 | tier | 眉題／場地年份 | 主標 | 副語言塊 |
|---|---|---|---|---|
| `W ≥ 168pt` | `full` | 保留 | 保留 | 保留 |
| `112pt ≤ W < 168pt` | `titleAndSecondary` | 整塊卸載 | 保留 | 保留 |
| `W < 112pt` | `titleOnly` | 整塊卸載 | 保留 | 整塊卸載 |

邊界採「等於即保留」；因此 168pt、112pt 各屬較完整的一級。不得縮字硬塞、不得只裁一行、不得留下半個角色。任何寬度下，實際顯示的文字不得接觸裁切邊界或被裁切。

兩道閾值於第十批輸入確認為人工核可值：

- `T1 = 168pt`：現行 metadata 字級約為寬度 3.0–3.3%，在 168pt 約 5.0–5.5pt；再窄即整角色卸載。
- `T2 = 112pt`：現行副語言字級約為寬度 5.0–6.5%，在 112pt 約 5.6–7.3pt；再窄即只留主標。

對照樣張：`Artifacts/NinthBatchAcceptance/threshold-tier-comparison.png`；窄槽專項：`edge-band-narrow-slot.png`。

## 2. 雙語角色樣式表

樣式以 `(PosterTypographyRole, PosterLanguage)` 尋址，不再使用單一 `title` 樣式。主標的實際 bilingual 字級仍依行數在 `0.135...0.22 × unit` 內求適配；角色表的 primary `0.180` 是層級比較基準。主標固定 black，文種字距如下：

- 阿文、泰文：`0em`；
- 中／日／韓及中英、日英：`−0.010em`；
- 拉丁文種：`−0.015em`。

三套 secondary 配方如下。生產呼叫不再有全域佔位預設；未顯式傳入診斷 override 時，由核心 `PosterTranslationVoiceAssignment` 依已解析的 title layout 選取凍結配方。

| 配方 | 字級 `× unit` | 字重 | 字距 | 大小寫 | 相對 primary 差異軸 |
|---|---:|---|---:|---|---:|
| A `spacedSemibold` | 0.060 | semibold | 0.080em | 可大小寫文種全大寫 | 3 |
| B `compactMedium` | 0.053 | medium | 0.025em | 可大小寫文種全大寫 | 3 |
| C `quietRegular` | 0.047 | regular | 0.060em | 保留原大小寫 | 3 |

阿文／泰文 tracking 上限 0.040em；CJK／韓文上限 0.050em；沒有大小寫的文種永不套 `.uppercased()`。守門測試逐一遍歷所有 `PosterLanguage × PosterSecondaryStyleRecipe`，要求副角色在字級、字重、字距至少兩軸與同文種 primary 不同；目前三軸全數不同。

### 2.1 凍結家族指派

| 家族 | 配方 | title layout／結構成員 |
|---|---|---|
| F1 Quiet field | C `quietRegular` | `monumental`、`stacked`、`splitGrid`、`bilingualCross`、`denseEditorial` |
| F2 Axial signal | A `spacedSemibold` | `verticalColumns`、`edgeBand`、`rightToLeftBlock`；motif `arc/diagonalLine/colorBand` |
| F3 Balanced geometry | B `compactMedium` | motif `none/circle/quarterCircle/offsetFrame/concentricLines`；全部 pattern |

封面同時具有 title layout、motif、pattern；生產 secondary 的主從關係由 title layout 決定，因此 title family 是 typography authority。motif／pattern 指派保留為同一核心型別中的凍結分類資料，不覆寫 title 配方。這是正交 enum 的組合優先序，不是另造第四套或插值。

## 3. 真實字形邊界與碰撞鏈

`PosterBilingualLayoutPlanner` 使用 CoreText `CTLineGetBoundsWithOptions([.useGlyphPathBounds, .excludeTypographicLeading])` 量測每一行的實際 glyph-path bounds；空 bounds 才回退 typographic bounds。量測同時使用實際字型選擇與 tracking。

為覆蓋文字學上容易超出名義行框的出界，實際 glyph bounds 外再加下列保守墊值：

| 文種 | 上 | 下 | 左 | 右 |
|---|---:|---:|---:|---:|
| 泰文 | 0.22em | 0.08em | 0.05em | 0.05em |
| 阿文 | 0.08em | 0.20em | 0.06em | 0.06em |
| CJK／中英／日英 | 0.06em | 0.06em | 0.09em | 0.09em |
| 其他 | 0.05em | 0.07em | 0.04em | 0.04em |

最小淨距已人工核可為副語言實測 x-height 的 `0.75×`。兩塊不相交時，以兩矩形最近角／邊的歐氏距離計算；相交即 0。

合法降級鏈固定為：

1. 保持副塊字級，求出該版式全部符合邊界與淨距的錨點；在合格集內以 title／seed／layout／variation／scale salt 決定性取樣，不使用固定優先序；
2. 合格集為空後，副塊縮至 `0.82×`，重新求全部錨點合格集並種子化取樣；
3. 仍失敗即卸載整個副塊。

不得用接觸或重疊換取保留。泰英咬合式版型保留旋轉／穿插構圖，但同樣通過 `0.75× x-height` 淨距守門。

七套非 `bilingualCross` 版式均由 `PosterSecondaryLayoutPlanner` 原生渲染；`bilingualCross` 使用 `PosterBilingualLayoutPlanner`。各版式在核心定義自己的候選集：一般場使用上下四角；直欄使用左側上／中／下；`edgeBand` 使用色帶對側上／中／下；RTL 版式使用其上下閱讀邊。錨點只在安全合格集內種子化，50 牆直方圖不得由比較器覆層偽造。

## 4. 回歸與守門

固定回歸組：阿英事故卡「ذاكرة المكان / MEMORY OF PLACE」、泰英獨件「เวลาและร่องรอย / TIME AND TRACE」，以及中英、日英、韓英各一組。既有 `bilingualCross` 壓力矩陣為 5 組 × 10 寬度 × 12 variation；第十一批再加全部 8 版式 × 5 組 × 111/112/348pt，逐一斷言：

- 主、副字形加墊 bounds 位於可見畫布；
- 保留副塊時實際淨距不小於 `0.75× x-height`；
- `W < 112pt` 時副塊整體卸載；
- 348pt 寬時五組均能保留副塊；
- 八版型在 56、80、111、112、140、167pt 的 raster 邊界沒有文字色像素；
- 泰英獨件以實際 3:4 封面置中裁入 `278.4×299.28pt` 外框後，裁切邊界沒有文字像素。
- 每條新路徑的凍結配方與 primary 在字級／字重／字距至少兩軸不同；
- 同 seed 同 plan，且 64 個 seed 的安全錨點結果不聚成單一固定優先錨點。

對照圖：`Artifacts/NinthBatchAcceptance/bilingual-regression-before-after.png`、`secondary-style-recipes.png`。golden snapshots 只更新本規格必然改變的五張雙語輸出，像素比較仍為嚴格相等。

第十一批 50 牆：`Artifacts/EleventhBatchFrozen/wall-50-frozen-{color,grayscale}.png`。表頭直接由核心 planner 匯總 secondary 錨點；卡面只調用生產 `ExhibitionPosterCover`，不含 QA 字串。

## 5. 規範落點

- 分級與角色／碰撞：`Sources/ExhibitionPosterLayout/PosterResponsiveLayout.swift`
- 實際封面渲染：`Sources/ExhibitionPosterLayout/ExhibitionPosterCover.swift`
- 字型一致量測：`Sources/ExhibitionPosterLayout/PosterTypography.swift`
- 守門：`Tests/ExhibitionPosterLayoutTests/PosterResponsiveLayoutTests.swift`

本文件所列 `T1/T2`、`0.75×`、`0.82×`、A/B/C、家族指派、候選錨點與降級鏈已於第十一批一次性 Frozen。後續任何改動必須開新批次；不得從第十批比較器或歷史 HTML 反向覆蓋核心規格。
