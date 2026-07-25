# 第九批驗收缺陷修復報告

日期：2026-07-20  
結論：第 70–76 條已落地並通過本機回歸；掛法引擎幾何與第八批裁決常數未改。2026-07-21 人工核可的 `T1=168pt`、`T2=112pt`、`0.75× secondary x-height` 與 production `5pt`，已於第十一批連同配方家族指派一次性 Frozen；HTML playground 同批正式退役。

## 70. 標註層分離

第九批 14／30／50 牆的卡面呼叫只傳入生產封面資料：title、secondaryTitle、language、seed、paletteVersion、aspectRatio 與可見視口比例。`FEATURED`、五星、source index、QA 編號均不進 `ExhibitionPosterCover`；精選位置、精選入大格數、行數與模板直方圖只在表頭。

同一修正也套回第八批 `HangingWallPreviewRenderer` 的卡面 closure，避免舊 renderer 再生出含 QA copy 的卡。守門測試直接檢查兩個 renderer 的 wall-card call 均不含 `eyebrow:`、`footer:`、`FEATURED` 或五星。獨件與其他模板不再有標註存在／缺失差異。

## 71. 尺寸分級（第十批已核可）

- 核可閾值：`T1 = 168pt`、`T2 = 112pt`；等於閾值時保留，低於才卸載。
- 168pt 以下整體卸載眉題與 footer；112pt 以下再整體卸載副語言塊。
- 掛法外框若把 3:4 封面置中裁短，封面用 `visibleViewportAspectRatio` 把文字排版限制在中央可見區，背景／裝飾仍鋪滿原封面。這修掉泰英獨件在高度封頂後副塊落入裁切區的缺陷，沒有改動 `HangingWallEngine`。
- 八版型六個窄寬 raster 守門及實際獨件外裁守門均通過。

完整規格與閾值推算見 `PosterCoverResponsiveV2Specification.md`。

## 72. 驗收牆

`Artifacts/NinthBatchAcceptance/` 包含：

- `batch9-hanging-{14,30,50}-{color,grayscale}.png`：六面牆，畫布 `#FAF9F5`；
- `threshold-tier-comparison.png`：176／160／120／104pt 四態，直接跨越兩道閾值；
- `edge-band-narrow-slot.png`：140／112／80pt 窄槽；
- `secondary-style-recipes.png`：A／B／C 三配方；
- `bilingual-regression-before-after.png`：阿、泰、中、日、韓五組修正前後；
- `device-review-offset-{0pt,5pt}.png`：真機滾動複審對照。

詳細檔名與牆統計見同目錄 `manifest.md`。

## 73. 真機複審包

`HangingWallEngine.DebugOptions.VerticalOffsetMode` 有 `zeroForDeviceReview` 與 `approvedFivePoints` 兩態。DEBUG 可切 0／5；非 DEBUG build 無條件回到既定 5pt，避免 debug 0 態進入生產。測試確認兩態的行、模板、x、寬、高、來源順序完全相同，只有 y 可不同。

2026-07-21 人工已選定 production `5pt`；0 態只保留為 debug 對照。第十一批已完成統一 Frozen 與 HTML playground 退役，後續不得由本驗收文件重啟數值。

## 74. 雙語碰撞硬規

碰撞不再用名義 line height。planner 用 CoreText glyph-path bounds，依泰文上標、阿文下延、CJK 標點懸掛加墊；最小淨距已核可為 `0.75 × secondary x-height`。降級順序固定為：換錨點 → 副塊 `0.82×` → 卸載。泰英咬合仍是構圖，但不能接觸。

固定矩陣涵蓋五文種、10 寬度、12 variations；實際 3:4 封面再裁入獨件外框也有 raster 斷言。

## 75. 550 樣本對賬

資料來源是本專案 `Data/posters_enriched.json` 的完整 550 筆；其中明示混排類別為 `zh_en = 50`、`ja_en = 50`，共 100 筆。可重現命令：

```sh
python3 Scripts/analyze_bilingual_roles.py --summary-only
```

OCR 只有 line box、文字與 confidence，沒有 primary／secondary 語義標籤、font weight 或 tracking。為避免把「100 張混排」偽裝成「100 組已標角色」，本批採可稽核代理規則：以 `analysis.title_text` 的 exact horizontal OCR line 作 primary；在垂直中心距 0.18 畫布高內，找 confidence ≥ 0.5 的最近反向文種行；Latin 至少 5 字母、CJK 至少 2 字形。

結果只有 57 組候選，不能當完整人工標註子集：

| 代理量 | 結果 |
|---|---:|
| secondary／primary OCR 行高比 Q1／中位／Q3 | 0.148／0.257／0.395 |
| secondary 較小 | 55/57（96.5%） |
| secondary ≤ primary 的 0.75 | 53/57（93.0%） |
| 可測 Latin secondary | 37 |
| 其中全大寫 | 18/37（48.6%） |

其餘 43 張的排除原因：8 張沒有 exact horizontal title line、10 張 primary 文種優勢相等、25 張沒有鄰近且高信心的反向文種行。OCR line height 只是字級代理，仍可能把 metadata 誤配成副標；因此只支持「副語通常較小」與「全大寫是常見但非多數」兩個弱結論。字重、字距完全不可由本資料量測，不報分佈、不虛構。

據此保留三套提案：A 0.060／semibold／0.080em／uppercase；B 0.053／medium／0.025em／uppercase；C 0.047／regular／0.060em／保留大小寫。以 nominal primary 0.180 計，三者尺寸比約 0.333／0.294／0.261，都落在代理 IQR 內；A 目前只因小卡可讀性作驗收預設，不能稱為 550 樣本的統計勝出。

## 76. 固定回歸

回歸集已固定為：

1. 阿英 07：`ذاكرة المكان / MEMORY OF PLACE`；
2. 泰英獨件：`เวลาและร่องรอย / TIME AND TRACE`；
3. 中英：`明日檔案 / ARCHIVE OF TOMORROW`；
4. 日英：`光の余白 / THE SPACE OF LIGHT`；
5. 韓英：`경계의 리듬 / RHYTHM OF BORDERS`。

修正前後同板輸出於 `bilingual-regression-before-after.png`；修正後右欄是真實 `ExhibitionPosterCover`，左欄只作事故幾何重現，不屬生產卡。

## 驗收狀態

- Swift build：通過。
- 掛法守門：通過，幾何／常數未變；新增 0／5 debug 等價性守門。
- 封面分級／碰撞／窄寬守門：通過。
- 像素 snapshots：五張預期雙語變更已重錄，其餘不放寬。
- 2026-07-21 已 Frozen：T1/T2、0.75× x-height、production 5pt、A/B/C 與 F1→C／F2→A／F3→B。
- 後續任何改動開新批次；第九批文件只保留驗收沿革。
