# 第 11–16 條對帳（第三批修正）

日期：2026-07-18  
測試基準：`swift test`；第四批完成後重新全量執行。

| 條目 | 狀態 | 對應測試／證據 |
| --- | --- | --- |
| 11 | **完成** | 依「錯誤類別而非個案」原則完成全 `Sources/` 自查；規則由跨八版型、全 palette scheme、全 decoration profile 與全 Swift source 掃描不變量覆蓋。主要測試：`testChunkBoundariesMatchTokenizerBoundariesAcrossAllEightResolvedLayouts`、`testNoUnspecifiedDropShadowAndOptionalEffectsDefaultOff`、`testV2ComparisonSchemesAreDeterministicAndStayInsideTheirBands`、`testV2DecorationProfilesRespectDeepAndLightBackgroundBounds`。 |
| 12 | **完成；本輪升級為跨八版型詞界不變量** | `testChunkBoundariesMatchTokenizerBoundariesAcrossAllEightResolvedLayouts`；輔助邊界為 `testCJKTokenizerPreservesWordsAndReadingOrder`、`testThaiLineBreakingPreservesWordsAndReadingOrder`、`testTwoWordKoreanTitleStaysOnWordBoundaries`、`testLatinLineBreakingPreservesReadingOrder`、`testPlanLineCountAlwaysMatchesChunksCount`。舊的「內容守恆」斷言已被真正的 tokenizer 邊界斷言取代。 |
| 13 | **完成；根因已查明** | `testResolvedLayoutIsTheSourceOfTruthAfterUnsafeOverrideFallback`、`testQAParameterLabelUsesResolvedLayoutAndIncludesRequiredFields`。QA 標籤現在由 `PosterQAParameters` 讀 `plan.layout`，不再讀 requested override。 |
| 14 | **完成；本輪修正 #03** | `testVerticalPunctuationAndTateChuYokoTokens`、`testVerticalLayoutKeepsTateChuYokoOnTheReadingColumnAxis`、`testUnsupportedVerticalCharactersFallBackToHorizontalLayout`；視覺基準 `4x3-vertical.png`。 |
| 15 | **完成** | 生產封面沒有 title/drop shadow；QA 卡片原有的外框 shadow 也已移除。`testNoUnspecifiedDropShadowAndOptionalEffectsDefaultOff` 逐一掃描整個 `Sources/`，禁止 `.shadow(` 回歸，並驗證可選漸層預設關閉。 |
| 16 | **完成；格式器已有直接測試** | `testQAParameterLabelUsesResolvedLayoutAndIncludesRequiredFields`；50 格牆每格輸出 final H/L/C、HSB S/B QA 值、anchor、motif/pattern、size、x/y、rotation、resolved layout、OVR、最終 α、主標對比與 seed。 |

## #13 根因

舊 QA 管線把「要求的 `layoutOverride`」當成顯示標籤，但排版引擎會對不安全直排字符做 fallback，因此標籤與實際渲染版型可能不同。這不是 hash 不穩定，而是同一格用了兩種 truth source。現在 `PosterQAParameters` 接收已解析的 `PosterLayoutPlan`，標籤、OVR 安全區與透明度計算全部使用 `plan.layout`。

## #14「12」離軸根因與修正

`NLTokenizer` 對 `「時間」12` 產生 `時間`、`12` 兩個詞，原管線又遺失 tokenizer 第一個詞之前的開引號空隙；平衡後 `12` 變成第二欄，所以視覺上懸在閱讀起始欄軸線外。現在管線會：

1. 保留 leading punctuation gap；
2. 把 1–2 位 ASCII 整數併入前一個 CJK token；
3. 再交給 `verticalTokens` 把 `12` 當單一縱中橫 token。

因此 `「時間」12` 的 `chunks == ["「時間」12"]`，`12` 與「時間」共用視覺最右閱讀欄的中心軸。

## #20「未／完成」與「明日檔｜案」判定

`splitGrid` 一直有使用 `plan.chunks`，並非另走字元硬切。`NLTokenizer` 對該題把 `未` 與 `完成` 判成兩個詞；CJK 後處理會把否定前綴 `未` 併入下一詞，將此例變成 `未完成`。驗證為 `testSplitGridCoalescesTokenizerPrefixWithoutBreakingReadingOrder`。

對 `循環城市未完成明日檔案`，分詞器實際輸出：`["循環", "城市", "未", "完成", "明日", "檔案"]`。引擎平衡後輸出 `["循環城市", "未完成", "明日檔案"]`，沒有切開 `檔案`。畫面上的 `明日檔｜案` 是 `splitGrid` 將每個 chunk 交給 `.lineLimit(3)` 後，SwiftUI 在格內再次按字符換行造成。

舊測試只驗證 `chunks.joined() == title`，既沒有檢查 chunk 能否由完整 tokenizer units 分組得到，也沒有 snapshot 這個中文 grid，因此會放行 View 層的二次換行。現在：

1. `chunksRespectTokenBoundaries` 驗證每個 chunk 都能由連續完整 tokenizer units 組成；
2. `testChunkBoundariesMatchTokenizerBoundariesAcrossAllEightResolvedLayouts` 跨八版型執行真正詞界不變量；
3. 所有標題 chunk View 改為 `.lineLimit(1)`，只允許縮放，不允許 View 再切 chunk；
4. `testSplitGridKeepsMingRiDangAnOnTokenizerBoundaries` 固定此最小重現；
5. snapshot `4x3-split-grid-cjk-token-boundaries.png` 驗證 `明日檔案` 視覺上保持完整。

## 第 15 條視覺效果清單

- 標題與封面 drop shadow：無；QA 牆卡片 shadow 亦移除。
- 背景線性漸層：已參數化為 `usesBackgroundGradient`，預設 `false`。
- 母題、花紋、版型旋轉與格線：均為規格內效果，不屬未登記特效。
- QA 灰階：只存在 renderer 的明確驗證模式，不進入生產 `ExhibitionPosterCover`。
