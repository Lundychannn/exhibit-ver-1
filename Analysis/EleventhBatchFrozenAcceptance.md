# 第十一批：翻譯聲音分派落地與 Frozen 收官

日期：2026-07-21  
結論：第 82–85 條已落地並通過守門；本批一次性蓋 **Frozen** 戳。後續任何改動必須開新批次。

## 82. 家族分派與原生路徑

核可映射已寫入核心 `PosterTranslationVoiceAssignment`：

| 家族 | 配方 | 成員 |
|---|---|---|
| F1 Quiet field | C `quietRegular` | title `monumental/stacked/splitGrid/bilingualCross/denseEditorial` |
| F2 Axial signal | A `spacedSemibold` | title `verticalColumns/edgeBand/rightToLeftBlock`；motif `arc/diagonalLine/colorBand` |
| F3 Balanced geometry | B `compactMedium` | 其餘 motif；全部 pattern |

title layout、motif、pattern 是正交 enum。實際封面的 primary／secondary 關係以已解析的 title-layout family 為生產配方權威；motif／pattern 指派仍由核心公開查詢，但不覆寫 title 配方。這個優先序避免同一封面同時命中 F1/F2/F3 時產生暗中覆寫。

`ExhibitionPosterCover.secondaryStyleRecipe == nil` 代表使用凍結家族；非 nil 只作顯式診斷／歷史 control override。七套非 `bilingualCross` title layout 現由 `PosterSecondaryLayoutPlanner` 原生渲染，`bilingualCross` 續用 `PosterBilingualLayoutPlanner`。第十批的 `ResearchSecondaryOverlay`、研究 planner 與私有 family mapping 均已刪除；比較器只讀核心。

每個版式在核心擁有候選錨點集。降級鏈固定為：

1. 原字級求安全合格集，在合格集內按 seed 取樣；
2. 合格集為空才縮到 `0.82×`，重新求集並取樣；
3. 仍無解即整塊卸載。

所有保留解使用 CoreText glyph-path bounds 與文種墊值，並滿足 `0.75× secondary x-height` 最小淨距。T1/T2 仍為 168/112pt。

## 83. 錨點多樣性監控

50 牆表頭直接對每個實際 placement 呼叫核心 planner，統計 `PosterSecondaryAnchor`。牆 seed `115050` 的結果為：

```text
TL 9 · TR 9 · BL 5 · BR 6 · LT 2 · LC 2 · LB 4 · RT 3 · RB 1
visible 41 · unloaded 9
```

結果未聚成單一錨點。錨點搜尋沒有固定優先序：先求全部合格候選，再由 title／seed／layout／variation／scale salt 決定性取模。同輸入同 seed 恆同結果。

## 84. 守門與 golden

`PosterResponsiveLayoutTests` 新增並通過：

- 全 8 title layout × 阿英／泰英／中英／日英／韓英 × 111/112/348pt；
- 低於 T2 整塊卸載；T2 與 348pt 保留、在可見畫布內且淨距合格；
- 凍結配方對 primary 至少兩個 typography 軸不同；
- 相同 seed 完全決定性；每版式 64 seed 至少出現兩個安全錨點；
- 第十批比較器不含研究覆層、私有 family 或私有 secondary planner；
- 驗收牆卡面不注入 FEATURED、QA 編號或其他標註。

嚴格像素 golden 只重錄五張本批必然改變的雙語輸出：

- `4x3-bilingual.png`
- `cjk-read-order-bilingualCross-4-characters.png`
- `cjk-read-order-bilingualCross-6-characters.png`
- `boundary-ultra-long-mixed.png`
- `boundary-newlines.png`

測試工具新增 `RECORD_SNAPSHOT_NAMES` 逗號清單，讓重錄能限制到指定 golden；其餘 baseline 未重錄。

## 85. Frozen 戳與唯一事實源

同一 Frozen 戳包含：

- 響應式分級 T1 `168pt`、T2 `112pt`；
- 雙語 glyph-bound 碰撞、文種墊值、`0.75× x-height`、`0.82×` 降級鏈；
- A/B/C 配方與 F1→C、F2→A、F3→B 指派；
- 掛法引擎全部第八批常數，包括 production `±5pt`；
- 安全錨點合格集內種子化與七版式原生 secondary 路徑。

規範唯一事實源：

- 封面：`PosterCoverResponsiveV2Specification.md` 與 `Sources/ExhibitionPosterLayout/PosterResponsiveLayout.swift`；
- 掛法：`HangingWallSwiftSpecification.md` 與 `Sources/ExhibitionPosterLayout/HangingWallEngine.swift`；
- 若文件與通過守門的 Swift 實作歧異，須在新批次內一起修正，不得以第十批比較器或 HTML 反向覆蓋。

## 產物與重現

```sh
swift test
swift run EleventhBatchPreviewRenderer Artifacts/EleventhBatchFrozen
```

產物：

- `Artifacts/EleventhBatchFrozen/wall-50-frozen-color.png`
- `Artifacts/EleventhBatchFrozen/wall-50-frozen-grayscale.png`
- `Artifacts/EleventhBatchFrozen/manifest.md`

兩張牆使用相同掛法 plan、production `5pt`、v2 色彩與 `#FAF9F5` 畫布。卡面逐像素由生產 `ExhibitionPosterCover` 渲染；錨點直方圖只在表頭標註層。
