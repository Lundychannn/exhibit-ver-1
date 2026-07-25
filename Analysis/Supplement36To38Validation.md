# 第 36–38 條補充驗證

狀態：**36–38 complete / B frozen as v1**  
日期：2026-07-19

## 36. View 層折行與反截斷

### 高風險版型核查

| 版型 | 實際渲染來源 | 結果 |
| --- | --- | --- |
| `monumental` | `ForEach(plan.chunks)` | 已逐 chunk；沒有 `Text(title)` |
| `rightToLeftBlock` | `ForEach(plan.chunks)` | 已逐 chunk；九詞阿拉伯標題形成兩個引擎 chunk |
| `bilingualCross` | `ForEach(primaryChunks)` 與 `ForEach(secondaryChunks)` | 主／副語各自逐 chunk；沒有整段 Text |

`testHighRiskTitleViewsRenderChunkCollectionsInsteadOfWholeTitleText` 直接掃描三個 View 函式的 source section，防止重新退化為整段 `Text(title).lineLimit(1)`。

### 精確折行規則

- 所有版型固定 `rendersPlannedChunksIndividually == true`。
- 中文、日文、韓文、泰文、中英與日英混排一律 `.plannedChunksOnly`；View 不得新增字符級行界。
- 拉丁語與阿拉伯語只在 `denseEditorial` 明確白名單內使用 `.wordBoundaryWithinChunk`；其他版型仍逐 chunk 單行縮放。
- 白名單 chunk 必須包含空格才啟用 View 折行；單一長 token 仍採單行縮放。
- 所有 policy 的 `allowsTruncation == false`；一般單行縮放地板為 `0.30`，≤3 units 短標題為 `0.34`。
- 不足時先提高 chunk 行數，再升級 `denseEditorial`；dense 最多 12 行，body 字級由 `min(0.12, max(0.041667, 0.50/行數))` 決定。
- 反截斷是雙重不變量：內容無省略號，且共享渲染字級函數算出的 4:3 主標 ratio 不低於畫布寬 2.7%。

不變量：`testTitleFlowPolicyUsesPlannedChunksAndNeverAllowsTruncation`、`testExtremeTitlesPreserveTokenizerContentWithoutEllipsis`。

視覺基準：

- `4x3-arabic-nine-word-no-truncation.png`
- `4x3-spanish-extreme-no-truncation.png`

西文 snapshot 的第一版雖無省略號但上下被裁切；改成約每行兩詞、12 行容量上限與共享動態字級後重錄，完整顯示全部標題。超長混排第一版也曾撞眉題／裁副標，bilingualCross 改用主副語獨立行數與動態字級後重錄。

## 37. 生產情境裁決圖

兩張圖使用相同清單資料、相同 title+seed 與相同四張真實參考海報，只更換 A2／B palette：

- `Artifacts/PaletteV2Comparison/production-context-a2-list.png`
- `Artifacts/PaletteV2Comparison/production-context-b-list.png`

固定情境：1280×1480 px、奶油白介面、4:3 192×144 px 卡片、單欄清單、無 shadow；四張生成封面與四張本地真實海報交錯。

目視結果：A2 明顯退位且接近介面中性色，但生成封面的色彩身份較弱；B 仍保持策展色域辨識，並未超過真實海報的高彩度。據此裁決 B 勝出。

## 38. 凍結與後續接線

- B 精確常數仍凍結於 `PosterPaletteV1Specification` 並由 `.v1` 重建。第五批新增 `.v2` 分層候選後，`PosterPaletteVersion.current == .v2`；此處只記錄 v1 當時的凍結結果。
- `testV1PaletteGoldenOutputNeverChanges` 固定 OKLCH／anchor／ink mode／scheme／version。
- 第 26 條以獨立 `ExhibitionPosterAppIntegration` Swift Package product 完成：SwiftData 三欄 model、建立頁即時預覽／換一張／定案與 4:3 卡片。工作區沒有 host App target，因此未臆造導航或資料容器入口。
- 第 27 條五類真實輸入 snapshots 已加入 `testRealWorldInputBoundariesAtFourByThree`。
- v1 裁決素材歸檔於 `Artifacts/V1DecisionArchive/`，v1 正式規格為 `PosterSystemFinalSpecification.md`；v2 候選另見 `LayeredPaletteV2CandidateSpecification.md`。
