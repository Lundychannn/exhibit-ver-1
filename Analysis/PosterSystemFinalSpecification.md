# 多語展覽封面系統最終規格

狀態：**Frozen**  
正式版本：`paletteVersion.v1`  
勝出方案：**B / Morandi**  
凍結日期：2026-07-19

本文件是已凍結 v1 的唯一重建依據。v1 常數沒有因第五批指令改寫；新建封面的分層 v2 候選見 `LayeredPaletteV2CandidateSpecification.md`。

第九至十一批新增的跨尺寸卸載、雙語角色表、glyph-bound 碰撞與翻譯聲音家族不改本文件的 v1 色彩常數；其 v2 封面增補唯一依據為 `PosterCoverResponsiveV2Specification.md`。2026-07-21 已一次性 Frozen：T1/T2、0.75× x-height、A/B/C、F1→C／F2→A／F3→B 與掛法 production 5pt。上述狀態不得反向改寫本 v1 golden。

## 1. 公開介面與資料契約

- 最低平台：iOS 17、macOS 14。
- 核心 View：`ExhibitionPosterCover`；預設畫布 2:3，卡片端固定使用 4:3。
- 可重建輸入：`title`、`seed`、`paletteVersion`。資料庫只存這三欄，不存圖片。
- 可選顯示輸入：`secondaryTitle`、`eyebrow`、`footer`、`language`、注入式 `palette`、`usesBackgroundGradient`、版型／對齊 override。
- App 接線產品：`ExhibitionPosterAppIntegration`。`ExhibitionEditorView` 隨 title 即時預覽；「換一張」只令 seed +1；「定案儲存」建立三欄 `ExhibitionCoverRecord`；`ExhibitionPosterCard` 固定以 4:3 重建。
- 相同 title+seed+paletteVersion 必須得到相同 language、layout、alignment、chunks、palette、motif 與全部裝飾參數。

## 2. 決定性與版本化

1. 標題做 Unicode NFC，換行及連續空白正規化為單一空格。
2. FNV-1a 64-bit：offset basis `0xcbf29ce484222325`，prime `0x100000001b3`。
3. 基礎 key：`normalizedTitle + "|" + seed`；衍生值再加 `"|" + salt`。
4. 禁止系統亂數、Swift `Hasher` 或時間作為輸入。
5. `variation = baseHash % 12`；色相、母題、花紋與連續參數各用固定 salt／bit。
6. v1 持久化值仍由 `.v1` 重建；第五批後 `PosterPaletteVersion.current == .v2`，只影響新建展覽。生成 palette、母題、排版與 View 都顯式接收版本。

永久 golden 樣本：title `流動的邊界 Future Archive 2026`、seed `240917`：

| 值 | v1 固定輸出 |
| --- | ---: |
| background OKLCH L | 0.693988466582717 |
| background OKLCH C | 0.061483059197463 |
| background OKLCH H | 176.733312848312352° |
| title OKLCH L | 0.198686674912563 |
| title OKLCH C | 0.030606002682631 |
| title OKLCH H | 176.733323074985890° |
| anchor | 176° |
| ink / scheme / version | dark / morandiV2 / v1 |

守門測試：`testV1PaletteGoldenOutputNeverChanges`、`testPersistedValuesReconstructTheSameV1Palette`。

## 3. 語言、字型與分詞

- 顯式 language 最高優先。自動模式先看 Unicode scripts；有假名為日文；純漢字交給 `NLLanguageRecognizer`，無法判定才回退中文。
- 中英／日英混排以 Unicode script runs 分離；CJK 主標、Latin 副標各自保序且不重複。
- 中、日、泰文使用 `NLTokenizer(unit: .word)`；中日、泰文 chunk 連接不插入空格。韓、阿拉伯與拉丁語只在空格詞界切分。
- CJK 所有 chunk 邊界必須與 tokenizer token 邊界重合；不得以字元 fallback 切開詞。任何多 chunk 標題不得產生單 grapheme 行／欄；四字 CJK 在 tokenizer 有合法二字邊界時二二均分。
- 中文連接詞 `之、的、與、和、及` 優先黏後方；日文助詞 `の、と、へ、より` 偏好黏前詞。孤字迴避高於助詞偏好與均衡成本。
- `lineCount == chunks.count`；詞數等於行數時一詞一行。
- 中文：`SourceHanSerifTW-Bold` → `STSongti-TC-Bold` → system default。
- 日文：`HiraMinProN-W6` → system default。漢字不使用 `.serif` design 推測。
- 直排只接受漢字、假名、映射後直式標點與 1–2 位 ASCII 數字；其他字符令整題回退橫排。`chunks[0]` 位於視覺最右閱讀起始欄，短數字在欄軸上縱中橫。

## 4. 八種版型、文字流與容量

| 版型 | v1 基礎字級（× `unit=min(W,H)`） | 容量上限 |
| --- | --- | ---: |
| monumental | ≤3 units 0.31；其餘 0.24 | 3 行 |
| stacked | 首行 0.22；其餘 0.185 | 5 行 |
| verticalColumns | 起始欄 0.17；其餘 0.145 | 4 欄 |
| splitGrid | 0.14 | 6 格 |
| edgeBand | 0.18 | 2 行 |
| bilingualCross | CJK `min(0.22, max(0.135, 0.60/行數))`；Latin 0.050–0.065 | 主標 4 行、副標 4 行 |
| rightToLeftBlock | 0.21；RTL 視覺右對齊用 `.leading` | 4 行 |
| denseEditorial | body `min(0.12, max(0.041667, 0.50/行數))`；首行 `min(0.145, body×1.15)` | 12 行 |

- `minimumScaleFactor`：一般地板 `0.30`；≤3 units 的短標題 `0.34`。
- 空間不足時先增加同版型 chunks；仍不足才升級 `denseEditorial`。不允許把縮放地板再往下壓。
- dense 的空格語言先提高至約每行兩個 tokenizer words；SwiftUI 詞界折行只保留為 dense 明確白名單的安全閥。
- CJK／韓／泰／混排禁止 View 層逐字換行；高風險版型 `monumental`、`rightToLeftBlock`、`bilingualCross` 均逐 chunk 渲染。
- CJK edgeBand 使用直式字形由上往下讀，不旋轉橫排 Text；含不安全直排字符時回退 monumental。
- 所有主標禁止 truncation／省略號。4:3 最低實際主標字級為畫布寬 `2.7%`；引擎與 View 共用同一 `baseFontUnitRatio`，測試同時斷言內容無省略號與實際 ratio 地板。
- 眉題 0.033 unit、頁尾 0.030 unit；主標對背景至少 3:1，眉題／頁尾至少 4.5:1。
- 預設無 drop shadow。未列於本規格的視覺效果必須參數化且預設關閉；v1 唯一可選效果是同色相 L ±0.04 線性漸層，預設關閉。

守門測試：`testCapacityEscalatesLinesBeforeDenseEditorial`、`testExtremeTitlesPreserveTokenizerContentWithoutEllipsis`、`testTitleFlowPolicyUsesPlannedChunksAndNeverAllowsTruncation`、`testHighRiskTitleViewsRenderChunkCollectionsInsteadOfWholeTitleText`。

## 5. v1 B / Morandi palette 常數

### 背景與色相

- OKLCH L：`0.5604864512996366...0.8126208109257117`。
- OKLCH C：`0.040873453235768686...0.07979713195122236`。
- 錨點：`[112, 128, 142.8969763600768, 158, 176, 205, 225, 246.60866031690034, 266, 286]`。
- 每錨 deterministic jitter：`-12...12°`。
- v1 排除色相：`72...108°`；舊 `50...130°` 規則作廢。
- 參考色：`#B3C9B1 → L 0.812620811 / C 0.040873453 / H 142.896976°`；`#4C79A1 → L 0.560486451 / C 0.079797132 / H 246.608660°`。
- OKLCH 轉 sRGB 超 gamut 時只降低 C，不改 L/H。

### 雙文字模式

- ink switch：背景 L `< 0.62` 使用淺墨，否則深墨。
- 淺墨：L `0.90...0.96`、C `0.008...0.018`；不足時每次 L +0.03。
- 深墨：L `0.18...0.28`、C `0.025...0.055`；不足時每次 L −0.03。
- accent 由 App token 注入；未注入時等於 titleColor。edgeBand 帶色取 titleColor，帶內文字取 background，隨 ink mode 反轉。

## 6. v1 母題、花紋與可讀性

- 母題 hash 選項：`none`、圓、弧、四分之一圓、斜線、色帶、錯位框、同心線。
- 花紋：`none`、細點陣、平行線、同心環；母題 none 時花紋強制 none。
- 尺寸：畫布寬 `0.40...1.10`；中心 x/y：`-0.12...1.12`；旋轉 `-38...38°`。
- 母題原始 α：`0.10...0.24`；花紋 α：`0.04...0.15`。
- 花紋色：背景同 H/C，L 向當前文字模式方向移 `0.10`。
- 與主標安全區重疊時 motif 與 pattern α 各減半；保留 hash 構圖位置，不做搜尋位移。
- 淺底：合成對比地板 1.10，上限主標對比 ×0.50。
- 深底：合成對比地板 1.12，上限主標對比 ×0.55。
- 單獨 motif、pattern 與 source-over 合成都不得超過上限；非 none 合成不得低於地板。

守門測試：`testDecorationPlanIsDeterministicAndWithinDeclaredRanges`、`testEveryValidMotifPatternPairIsReachable`、`testTitleOverlapHalvesMotifAndPatternOpacity`、`testV2DecorationProfilesRespectDeepAndLightBackgroundBounds`。

## 7. v1 裁決與驗證紀錄

B 在奶油白 4:3 清單情境中比 A2 保留更清楚的色彩身份，同時仍低於混排真實海報的視覺能量，因此選 B。凍結時保留已通過情境核查的候選精確 L/C 常數，不做最後一刻的色域漂移。

永久歸檔位於 `Artifacts/V1DecisionArchive/`：

- `neutralLowChroma-50-wall.png`
- `neutralHighChroma-50-wall.png`
- `morandiV2-50-wall.png`
- `pastelV1-50-wall.png`
- `four-scheme-side-by-side.png`
- `production-context-a2-list.png`
- `production-context-b-list.png`

正式 v1 驗證圖：

- 覆蓋牆：`Artifacts/palette-muted-50-wall.png`
- 色相排序牆：`Artifacts/palette-muted-50-wall-hue-sorted.png`
- 灰階牆：`Artifacts/palette-muted-50-wall-grayscale.png`
- 生產尺寸花紋：`Artifacts/ProductionSamples/` 六張。
- 真實資料 4:3 snapshots：超長中英混排、單字、括號／引號／年份、全大寫英文、含換行輸入；另含九詞阿拉伯與極長西文。

## 8. 驗收

```sh
swift test
swift build -c release
swift run PosterPreviewRenderer Artifacts
```

完整通過後方可發布。任何 v1 golden 差異都視為回歸；若產品需要改色或改母題，新增 v2，不更新 v1 baseline。
