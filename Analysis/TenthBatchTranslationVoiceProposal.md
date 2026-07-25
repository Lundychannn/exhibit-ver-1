# 第十批：翻譯聲音按版式家族分派提案

日期：2026-07-21  
狀態：**已採納的歷史比較紀錄**；F1→C、F2→A、F3→B 已於第十一批寫入核心 library  
Frozen：2026-07-21 隨第十一批一次性收官；規範現以 `PosterCoverResponsiveV2Specification.md` 為準  

## 77. 已確認輸入

本批全部渲染固定使用下列人工核可值，不再比較或重啟：

| 輸入 | 核可值 |
|---|---:|
| metadata 卸載閾值 T1 | 168pt |
| secondary 卸載閾值 T2 | 112pt |
| 主副塊最小淨距 | 0.75 × secondary x-height |
| production 縱向錯位 | 5pt |

這些值已同步回第九批與掛法規格，並已與家族指派在第十一批一起 Frozen。

## 78. 引擎成員盤點

原指令列出的名稱實際跨越三個正交 enum，不能假裝成同一個統計母體：

1. `PosterTitleLayout` 共 8 個：`monumental`、`stacked`、`verticalColumns`、`splitGrid`、`edgeBand`、`bilingualCross`、`rightToLeftBlock`、`denseEditorial`。
2. `PosterMotif` 共 8 個：`none`、`circle`、`arc`、`quarterCircle`、`diagonalLine`、`colorBand`、`offsetFrame`、`concentricLines`。
3. `PosterPattern` 共 4 個：`none`、`dotGrid`、`parallelLines`、`concentricRings`。

`none` 仍是 v1 重建成員；v2 新卡的 motif 與 pattern 選擇會排除 `none`。全成員表的 decoration 區故意用凍結 v1 重建尋 seed，才能在不增加 override、不改 v2 選擇規則的前提下展示全部 enum case。兩面 30 件牆仍全部使用現行 v2 色彩與裝飾生成。

### 可考的量化屬性

引擎沒有實測 glyph pixel coverage 或「翻譯是色帶／註腳」標籤，不能虛構。可直接取用的量化資料是 `PosterDecorationPlan.titleSafeRect` 的保守標題包絡；下表為正規化面積比，不是實際墨色面積：

| title layout | safe envelope | 面積比 | 提案家族 |
|---|---|---:|---|
| monumental | 0.88 × 0.68 | 59.8% | F1 |
| stacked | 0.84 × 0.60 | 50.4% | F1 |
| verticalColumns | 0.53 × 0.79 | 41.9% | F2 |
| splitGrid | 0.84 × 0.64 | 53.8% | F1 |
| edgeBand | 0.24 × 0.88 | 21.1% | F2 |
| bilingualCross | 0.88 × 0.74 | 65.1% | F1 |
| rightToLeftBlock | 0.82 × 0.50 | 41.0% | F2 |
| denseEditorial | 0.82 × 0.68 | 55.8% | F1 |

motif 的 path 可分成長軸／開放線性與封閉／框定幾何；pattern 全部被 clip 在 motif 內且沒有獨立錨點。這是逐一定性結構判讀，不是樣本頻率或效果統計。

## 79. 三家族與配方指派提案

### F1 Quiet field → C `quietRegular`

成員：`monumental`、`stacked`、`splitGrid`、`bilingualCross`、`denseEditorial`。

五者 title-safe envelope 均不低於 50%，主標已佔據主要視覺場。C 的 0.047 unit、regular、0.060em、保留大小寫把翻譯降成安靜的第二讀序；避免 A 的 semibold 與寬字距在高密度標題場裡形成第二個主標。

### F2 Axial signal → A `spacedSemibold`

成員：`verticalColumns`、`edgeBand`、`rightToLeftBlock`；motif 的 `arc`、`diagonalLine`、`colorBand`。

前三個 title layout 的主標沿欄、邊帶或 RTL 方向形成明確軸線，safe envelope 面積也低於 F1。後三個 motif 本身是開放掃掠、對角線或長條。A 的 0.060 unit、semibold、0.080em、全大寫讓翻譯成為另一條可辨識的方向信號，而不是貼在主標旁的說明字。

### F3 Balanced geometry → B `compactMedium`

成員：motif 的 `none`、`circle`、`quarterCircle`、`offsetFrame`、`concentricLines`；全部四個 pattern。

這些成員是封閉量體、框線、同心結構或被裁入 motif 的背景紋理，沒有獨立文字軸。B 的 0.053 unit、medium、0.025em 保留可讀性而不再額外製造強方向。因比較基準本來就是全域 B，這一家族的左右樣張刻意相同；相同不是漏套，而是提案結論。

### 完整映射

| taxonomy | members | proposed recipe |
|---|---|---|
| Title / F1 | monumental, stacked, splitGrid, bilingualCross, denseEditorial | C |
| Title / F2 | verticalColumns, edgeBand, rightToLeftBlock | A |
| Motif / F2 | arc, diagonalLine, colorBand | A |
| Motif / F3 | none, circle, quarterCircle, offsetFrame, concentricLines | B |
| Pattern / F3 | none, dotGrid, parallelLines, concentricRings | B |

沒有新增第四套，也沒有插值。第十批比較器左欄顯式傳入 B；右欄現從核心 `PosterTranslationVoiceAssignment` 讀取上表結果，不再擁有私有映射。

## 80. 樣張方法與產物

第十批產出時，production 只有 `bilingualCross` 原生繪製 secondary，其他七個版式使用研究覆層，符合當批「純比較、不落地」邊界。第十一批裁決後，該覆層與 planner 已從 executable 移除：

- 全部八個版式均直接調用生產 `ExhibitionPosterCover`；七個非 `bilingualCross` 路徑由核心 `PosterSecondaryLayoutPlanner` 原生實作。
- A/B/C、家族映射、glyph bounds、錨點、0.82 降級與卸載全部只在 `ExhibitionPosterLayout`。
- 比較器仍可作歷史 control/proposed 重現，但只傳入 B override 或讀取核心家族；沒有 `ResearchSecondaryOverlay`、私有 planner 或私有 family switch。

產物位於 `Artifacts/TenthBatchTranslationVoice/`：

- `full-member-current-vs-proposed.png`：20 個成員、每個左右一對；五語固定回歸標題輪流使用。
- `wall-30-uniform-compactMedium.png`：全域 B control。
- `wall-30-family-proposal.png`：F1→C、F2→A、F3→B。
- `wall-30-side-by-side.png`：同 seed、同 plan 的直接並排。
- `manifest.md`：逐成員 family、recipe、fixture、seed、palette 與證據註記。

兩面牆都由 `HangingWallEngine()` 以同一 `wallSeed = 103030`、W=348、production 5pt 生成；行數、模板、精選拉入與全部 placement 完全相同。牆卡使用 v2；寬度低於 T2 的卡不顯示 secondary，這是核可卸載規則而非漏渲染。

## 81. 邊界與裁決閘門

- 原第十批確未修改 production；第十一批按人工裁決把 F1/F2/F3 寫入 library，並保留此文件作決策沿革。
- title layout、motif、pattern 是正交 enum。生產 secondary 以 title-layout family 為 typography authority；motif／pattern 的 F2/F3 分類保留為核心凍結 metadata，不互相覆寫。
- v1/v2 色彩、裝飾選擇、掛法模板、掛法幾何、亂數與常數仍未改。
- 後續規則以 Frozen v2 封面規格及 Swift 核心為準，本提案不得再作平行事實源。
