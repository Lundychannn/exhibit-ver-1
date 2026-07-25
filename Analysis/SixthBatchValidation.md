# 修正指令第六批驗證紀錄

日期：2026-07-19  
狀態：第 43–51 條完成；medium／deep 排除段已人工裁決並鎖定。新增 deep 100–130°／品牌沙龍綠同屏驗證閘門，等待正式品牌 token 色值。

## 43. 對決裁決

- `PosterPaletteVersion.current == .v2`，新建 draft 與封面預設仍接分層生成 A。
- 交付渲染器只生成 A 彩色／灰階牆，不再生成 B 單帶或 pastel。
- 歷史 B、pastel 與舊四方案總覽已複製到 `Artifacts/PreviousCandidates/`；v1 重建分支保留供既有 `.v1` 記錄使用。
- 測試：`testNewDraftDefaultsToLayeredV2AndRerollOnlyIncrementsSeed`、`testV1PaletteGoldenOutputNeverChanges`。

## 44. 黃綠段分層重測

- medium：HSB S 0.22 / B 0.68，0–360°、2° 步進、包含 50–130°。
- deep：HSB S 0.38 / B 0.46，0–360°、2° 步進、包含 50–130°。
- 常數由 `PosterLayerHueExclusionDefinition` 逐層保存。最終 locked 值：shallow 50–130°、medium 45–75°、deep 45–100°。
- 測試：`testEveryPaletteLayerUsesItsOwnExclusionDefinition`、`testLayeredContinuousHueNeverEndsInsideExcludedInterval`。

## 45. 斷行語義化

- 動態平衡成本以孤字 1,000,000、日文助詞偏好 250 排序，孤字迴避高於語義偏好。
- 中文 `之、的、與、和、及` 先與後方 tokenizer unit 合併；日文 `の、と、へ、より` 偏好留在前詞，若造成孤字則讓步。
- 字元 fallback 使用均分尺寸，chunk 數不超過 `graphemeCount/2`，不再產生尾端單字符。
- 測試：`testSemanticCJKConnectorsAvoidOrphansAtTokenizerBoundaries`、`testFiveAndSevenCharacterCJKRegressionCasesHaveNoOrphanChunks`、`testEveryMultiChunkTitleAvoidsSingleCharacterLinesAcrossScripts`、`testCJKOrphanInvariantHoldsAcrossEveryResolvedDirectionAndLayout`。

## 46. 讀序清查

- 非直欄 CJK snapshot 覆蓋 `monumental`、`stacked`、`splitGrid`、`edgeBand`、`bilingualCross`、`denseEditorial`，每型各用「一二三四」與「一二三四五六」。
- `edgeBand` 的 CJK 特例由旋轉橫字改為直式字形由上往下；字級按 token 數收斂，六字不越界；不安全字符回退 `monumental`。
- 測試：`testCJKReadOrderAcrossEveryNonVerticalDisplayAndStackLayout`。snapshot 清單見 `Artifacts/V2LayeredDecision/cjk-read-order-snapshot-manifest.md`。

## 47. 對齊分佈對賬

- 550 樣本：center / leading / trailing = 306 / 147 / 97 = 55.6 / 26.7 / 17.6%。
- 50 牆實際 plan：28 / 13 / 9 = 56 / 26 / 18%；偏差 +0.4 / −0.7 / +0.4 percentage point。
- 根因包含 QA 牆原先對所有阿拉伯文強制 `.trailing`，現已移除；語種預設改為 12-slot 分布表，不新增 alignment enum。
- 測試：`testAlignmentDistributionTracksThe550PosterReference`。

## 48–49. 交付與畫布

`Artifacts/V2LayeredDecision/` 含：A 彩色牆、A 灰階牆、對齊對賬圖、45-3 案例牆、兩張色相條與 snapshot manifest。所有新 artifact 牆均使用常數化 App wall-white `#FAF9F5`，並於表頭標註；歷史牆未重出。

## 50. 色相均勻化

- FNV base hash 的 layer／H／S／B 串流全部通過 SplitMix64 終混。
- H unit 直接映射至各層拼接允許弧；`+97°`、retry guard 與 escape 常數已刪除。
- 鎖定新允許弧後重新校正固定 hue stream salt；50 牆 30° histogram：`5/4/2/3/5/5/5/5/3/4/5/4`；排除命中 0、唯一底色 50/50、相鄰防撞重擲 2。
- 測試：`testSplitMix64KnownVectorAndLargeUnsignedInput`、`testLayeredHueSourceUsesAllowedArcMappingWithoutEscapeStepping`、`testTenThousandSyntheticTitlesHaveUniformAllowedArcHueDistribution`。後者同時檢查 per-bin 容差、排除零命中與 chi-square < 31.264。
- workspace 未發現 SQLite／Realm／持久化 store；App integration 只有 in-memory 測試資料，`.v2` 尚未凍結，因此本輪 deterministic 輸出變更沒有使用者資料依賴。

## 51. 最終候選輸出

- `v2-layered-a-color-50-wall.png`
- `v2-layered-a-grayscale-50-wall.png`
- 表頭均含 layer count、30° hue histogram、C/L/T、excluded、unique 與 reroll 統計。
- 完整驗證命令：`swift test`、`swift build -c release`、`swift run PosterPreviewRenderer Artifacts`。

## 唯一未關閉的人工作業

請提供 App 正式品牌沙龍綠 `#RRGGBB` token。渲染器已建立 `deep-forest-vs-brand-salon-green.png`，可用 `BRAND_SALON_GREEN_HEX` 注入；收到色值後重出同屏圖，核對 deep 100–130° 在 S 0.38 midpoint 與 S 0.48 maximum 兩列是否都與品牌強調色拉開。package 內只有研究參考綠 `#B3C9B1`，沒有證據可把它視作品牌 token，因此不代填。
