# 分層生成色盤 v2 候選規格

> 第九批封面尺寸分級、雙語角色與碰撞增補見 `PosterCoverResponsiveV2Specification.md`；該增補不改本文件任何色彩或裝飾常數。

狀態：**A adopted for v2 / layer exclusions locked / awaiting brand salon-green collision review**  
日期：2026-07-19  
取代：舊第 28、30 條；第 29、31 條的對比與深底規則保留。

第六批已正式採納 A 分層生成作為 v2 定案方向；B 單帶與淺粉彩不再由交付渲染器產生，歷史圖移至 `Artifacts/PreviousCandidates/`。v1 B / Morandi 的持久化重建分支沒有改寫；新建展覽的 `PosterPaletteVersion.current` 保持 `.v2`。

## 1. 唯一色域調整面

全部帶常數與排除規則集中於 `PosterPaletteV2Specification.configuration`；生成器不得在其他位置複製 S/B 魔法數。

| 層 | 背景 HSB S | 背景 HSB B | 權重 | 文字模式 |
| --- | --- | --- | ---: | --- |
| shallow | 0.05...0.13 | 0.84...0.90 | 3 | 同 H，S 0.30...0.40，B 0.15...0.25，向深色收斂 |
| medium | 0.14...0.30 | 0.60...0.76 | 2 | 同 H，S 0.30...0.40，B 0.15...0.25，向深色收斂 |
| deep | 0.28...0.48 | 0.38...0.55 | 1 | 同 H，S 0.08，B 0.93，向淺色收斂 |

- 層標籤直接決定 `.dark`／`.light` ink mode，不再以背景 L 門檻判斷。
- 主標對比地板 3:1，metadata 4.5:1；淺／深底裝飾上限與地板沿用 v1 已驗證的兩組常數。
- `accent` 未注入時仍等於收斂後 titleColor。

## 2. 決定性串流

`title + seed + "v2-layered-palette"` 先經 FNV-1a 得到 `UInt64`，層、H、S、B 與文字色各以固定 stream salt 通過 SplitMix64 終混器後取值：

- 層：按展開權重 3:2:1 取模。
- H：均勻 unit variate 直接映射至該層允許弧。
- S、B：各自獨立 unit variate在所選層窄帶內連續內插。
- stream 全部固定、無符號、無系統亂數；相鄰卡重擲仍只改 palette seed。

所有右移使用只接受 `UInt64` 的顯式 `>>>`；palette 與 decoration source invariant 禁止出現帶符號外觀的 ` >> `。已驗證 `seed > 2^31`、`UInt32.max` 及接近 `Int.max` 的輸入。

同一 title+seed+version 的 palette 恆定。「換一張」仍只讓持久化 seed +1。

## 3. 連續色相、分層排除與允許弧

- 原始色相連續覆蓋 0...360°，不使用錨點／離散定值盤。
- 排除規則由 `PosterLayerHueExclusionDefinition` 按 shallow／medium／deep 分開保存，三層均為 `.locked`：shallow `50...130°`、medium `45...75°`、deep `45...100°`。
- 舊「命中後 +97°」已刪除。生成器先求允許弧總長，再把 SplitMix64 的 unit variate映射至拼接後允許弧，無 retry、無密度堆積。
- 10,000 個合成標題以 30° 倉驗證各倉容差與卡方（df=11，p=0.001 臨界值 31.264），並逐層斷言排除段零命中。
- 中層原始色相條：HSB S 0.22 / B 0.68；深層：S 0.38 / B 0.46；皆以 2° 步進包含 50...130°。2026-07-19 人工裁決回填 medium `45...75°`、deep `45...100°`，沒有新增補償規則。
- deep 因此釋放 `100...130°` 森林綠。交付渲染器會把此段的 production midpoint／maximum saturation 與 `BRAND_SALON_GREEN_HEX` 注入 token 同屏比較；package 不內建或猜測品牌色。

## 4. 呈現層相鄰防撞

`PosterPresentationPaletteResolver` 位於 palette 之外：

- 只有相鄰卡同層且圓周色相距離 `<25°` 才重擲。
- palette seed 依序嘗試 `seed + n×7919`，最多三次。
- 跨層近色相放行。
- 原始／持久化 seed 不變；牆面參數列同時印出 palette seed 與 reroll count。
- palette 函數不讀前後卡，仍是純函數。

## 5. 花紋分佈

- v2 每卡必有非 none 幾何母題及 `dotGrid`、`parallelLines`、`concentricRings` 之一。
- motif／pattern 家族由 title-only 的獨立 FNV stream 選取；改變色彩 seed 不會改花紋家族。
- 尺寸、位置、旋轉、密度、透明度仍由 title+seed 決定，所有幾何、重疊減半、深淺底對比上限／地板與 Canvas 渲染邏輯不變。
- v1 仍保留 none 分支，以免舊展覽改圖。

## 6. 斷行、讀序與對齊對賬

- 多 chunk 標題不得產生單 grapheme 行／欄；四字 CJK 在 tokenizer 有合法邊界時採二二均分，tokenizer 宣告為單一不可分詞時保留整詞。
- 中文 `之、的、與、和、及` 優先黏附後方；日文 `の、と、へ、より` 偏好黏前詞，但孤字迴避的成本高於助詞偏好。
- `stacked`、`splitGrid`、`bilingualCross`、`monumental`、`edgeBand`、`denseEditorial` 均以「一二三四／一二三四五六」建立 12 張 snapshot。CJK `edgeBand` 不再旋轉橫字，而是直式字形由上往下；不安全字符回退 `monumental`。
- 對齊採 12-slot 語種分布表重現 550 樣本比例；QA 牆不再對阿拉伯文強制 trailing。50 牆實際 C/L/T 為 28/13/9（56/26/18%），對照 306/147/97（55.6/26.7/17.6%），最大差 0.7 percentage point。

## 7. 第六批交付牆

同一五十組原始 title+seed、版型、母題與花紋只重出 A：

- A 彩色：`Artifacts/V2LayeredDecision/v2-layered-a-color-50-wall.png`
- A 灰階：`Artifacts/V2LayeredDecision/v2-layered-a-grayscale-50-wall.png`
- 中層色相條：`Artifacts/V2LayeredDecision/medium-layer-raw-hue-strip.png`
- 深層色相條：`Artifacts/V2LayeredDecision/deep-layer-raw-hue-strip.png`
- 對齊對賬：`Artifacts/V2LayeredDecision/alignment-distribution-reconciliation.png`
- 45-3 案例：`Artifacts/V2LayeredDecision/semantic-cjk-break-regressions.png`
- 46 snapshot 清單：`Artifacts/V2LayeredDecision/cjk-read-order-snapshot-manifest.md`
- deep 森林綠／品牌綠對照：`Artifacts/V2LayeredDecision/deep-forest-vs-brand-salon-green.png`

牆面統計：

| 方案 | 層計數 | 30° 色相 histogram | C/L/T | 排除命中 | 唯一底色 | 防撞重擲 |
| --- | --- | --- | --- | ---: | ---: | ---: |
| A layered | S24 / M17 / D9 | 5/4/2/3/5/5/5/5/3/4/5/4 | 28/13/9 | 0 | 50/50 | 2 |

所有新牆的常數化畫布為 App wall-white token `#FAF9F5`，且表頭顯式標註。歷史 B／粉彩檔案只複製歸檔，不重渲染。

## 8. 守門測試

- `testLayeredPaletteIsDeterministicAndStaysInsideItsSelectedBand`
- `testLayerWeightsConvergeToThreeTwoOneWithinTolerance`
- `testLayeredContinuousHueNeverEndsInsideExcludedInterval`
- `testEveryPaletteLayerUsesItsOwnExclusionDefinition`
- `testSplitMix64KnownVectorAndLargeUnsignedInput`
- `testTenThousandSyntheticTitlesHaveUniformAllowedArcHueDistribution`
- `testUnsignedHashExtractionHandlesSeedsBeyondInt32`
- `testDeepLayerAlwaysUsesLightInkAndConverges`
- `testPresentationCollisionResolverStopsAfterAtMostThreeRerolls`
- `testV2DecorationAlwaysHasTextureAndSelectionIsSeedIndependent`
- `testNewDraftDefaultsToLayeredV2AndRerollOnlyIncrementsSeed`
- `testSemanticCJKConnectorsAvoidOrphansAtTokenizerBoundaries`
- `testFiveAndSevenCharacterCJKRegressionCasesHaveNoOrphanChunks`
- `testEveryMultiChunkTitleAvoidsSingleCharacterLinesAcrossScripts`
- `testAlignmentDistributionTracksThe550PosterReference`
- `testCJKReadOrderAcrossEveryNonVerticalDisplayAndStackLayout`
- v1 不變：`testV1PaletteGoldenOutputNeverChanges`

分層排除段已鎖定。正式凍結 v2 前只剩品牌沙龍綠碰撞驗證：App 必須提供正式 `#RRGGBB` token，重出 deep `100...130°` 同屏圖並由人眼確認飽和度／明度身份足以守住強調色專屬；不得拿 package 的研究參考綠冒充品牌 token。
