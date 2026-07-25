# 掛法引擎 Swift 規格（唯一事實源）

日期：2026-07-20；Frozen：2026-07-21（第十一批一次性收官）  
實作狀態：完成；production `5pt` 已人工核可並凍結  
規範狀態：**Frozen**；本文件與 `HangingWallEngine.swift` 是掛法唯一事實源，HTML playground 已退役為歷史存檔  
色彩邊界：v2 色彩系統未變更  

## 1. 模組邊界

`HangingWallEngine` 是純值型、無 I/O 的呈現幾何引擎。它不讀寫 SwiftData、UserDefaults 或檔案，不選色、不畫裝飾，也不修改封面來源影像。

- 輸入：有序 `HangingWallItem`、`wallSeed: Int`、`containerWidth: Double`。
- 條目：穩定唯一 `id`、顯示比例、`isFeatured`。
- 輸出：`HangingWallPlan`，含每卡 `item/sourceIndex/x/y/width/height/rowIndex/template`、行資料、塊資料、整體 bounds。
- 呈現：`HangingWallSurface` 只依 plan 定位；卡面由呼叫端注入。驗收牆注入凍結的 `ExhibitionPosterCover` 與 palette v2。
- 持久化：每展廳定格 seed 與「換一種掛法」的 `seed + 1` 由 App 層負責；引擎不管存取。

## 2. 已裁決常數

| 常數 | Swift | 規範值 |
|---|---|---:|
| 卡間隙基準 | `gapWidthRatio` | `0.029W` |
| 行距基準 | `rowGapWidthRatio` | `0.040W` |
| 疊柱內距基準 | `stackGapWidthRatio` | `0.023W` |
| 間隙抖動 | `jitter` | `J = 0.35`，即基準的 `±17.5%` |
| 卡級縱向錯位 | `verticalOffsetPoints` | `[-5pt, +5pt)` 均勻 |
| 獨件冷卻 | `singleCooldownRows` | 3 個完整後續行 |
| 獨件寬／高上限 | `singleWidthRatio` / `singleHeightCapRatio` | `0.80W` / `0.86W` |
| 收尾寬 | `tailWidthRatio` | `0.62W` |
| 獨件橫向自由帶 | `singleSlackBand` | 剩餘橫向空間的 `0.30...0.70` |
| 精選前瞻增量 | `featuredLookaheadExtraItems` | 本行耗件數 `+2` |

抖動公式只有一個合法語義：

```text
jit(a) = a × (1 − J/2 + u×J), u ∈ [0,1)
       = a × (0.825 + 0.35u)
```

因此輸出區間是 `[0.825a, 1.175a)`；`J = 0.35` 不得解作 `a × (1 ± 0.35)`。

## 3. 顯示比例與裁切

`HangingWallDisplayPolicy` 將輸入顯示比例夾在 `[0.66, 0.75]`；非有限值回退至 `0.75`。`HangingWallItem.generated` 固定為原生 `0.75`。`HangingWallSurface` 以 `.aspectRatio(..., contentMode: .fill).clipped()` 做中心顯示裁切，只改顯示框，不改來源；相冊瀑布流不使用本模組。

## 4. 七模板與後備模板

| id | 塊幾何 | 耗件 | 大槽 | 備註 |
|---|---|---:|---|---|
| `single` | `[1.0]` | 1 | 0 | 僅隊首精選、冷卻歸零 |
| `equalPair` | `[1.0, 1.0]` | 2 | 無 | — |
| `largeSmall` | `[1.6, 1.0]` | 2 | 0 | — |
| `smallLarge` | `[1.0, 1.6]` | 2 | 1 | — |
| `triptych` | `[1.0, 1.0, 1.0]` | 3 | 無 | — |
| `largeStack` | `[1.5, stack(1.0×2)]` | 3 | 0 | 疊柱是一個塊 |
| `stackLarge` | `[stack(1.0×2), 1.5]` | 3 | 2 | 疊柱是一個塊 |
| `tailSingle` | `[0.62W]` | 1 | 無 | 非成員；只在候選仍空時啟用 |

`HangingWallTemplateID.memberCases` 是唯一七成員表。`tailSingle` 明確不在其中。當前七權重全為 1；`HangingWallTemplateWeights` 保留非均權結構。讀到 0 或負數仍抬到 1；封殺模板只能透過公開 initializer 的 `memberTemplates` 移除。該 initializer 按七成員標準順序去重並排除 `tailSingle`，不能用權重 0 假裝刪除。

## 5. 行構建狀態機

每一行按以下順序構建：

1. 嚴格候選：耗件不超過剩餘；不等於上一行；若為 `single`，隊首須精選且冷卻為零。
2. 若嚴格候選空，僅放寬「不等於上一行」，其他限制不變。
3. 若仍空，使用 `tailSingle`。
4. 對候選依 `max(1, weight)` 展開成袋，以決定性亂數取模。
5. 若模板有大槽，執行第 6 節精選前瞻。
6. 取走精確耗件數，構建幾何。
7. 選中 `single` 後冷卻設 3；其後每個非 `single` 行減 1。故兩個獨件行之間至少隔 3 個完整行。

## 6. 精選件換位與時序審計

這是輸入時序的唯一豁免：

1. 只有含大槽模板啟動。
2. 在 queue 前 `consumption + 2` 個條目中找首個精選。
3. 若精選在本行之外，與本行末件交換並記錄 `HangingWallFeaturedPull(featuredSourceIndex, displacedSourceIndex, lookaheadOffset)`。
4. 取得本行條目後，再把行內首個精選與大槽首卡位交換。
5. 沒有精選拉入時，跨行與行內來源序都保持；發生拉入時，所有例外可由 row 的 `featuredPull` 完整稽核，不另做視覺重量重排。

## 7. 幾何

### 7.1 一般行

1. 每個水平接縫獨立以 `jit(0.029W)` 生成。
2. `available = W − Σgap`。
3. `blockWidthᵢ = available × relativeWidthᵢ / ΣrelativeWidth`。
4. 單卡高 `h = blockWidth / displayAspectRatio`。
5. 疊柱高 `h₁ + jit(0.023W) + h₂`。
6. `rowHeight = max(blockHeight)`。
7. 每塊 `blockY = rowY + (rowHeight − blockHeight)/2`，所有塊中線共軸；疊柱整塊居中。
8. 每張卡在塊級落位完成後再加獨立 `[-5,+5)` pt 錯位。疊柱內第二卡的基準仍由第一卡未錯位高度與內距推算，兩張卡的風格錯位彼此獨立。
9. `rowY(next) = rowY + rowHeight + jit(0.040W)`。

一般行最後一塊右緣在浮點誤差內閉合至 W；測試容許值為 1pt。`single` 與 `tailSingle` 不受閉合斷言約束。

### 7.2 獨件與收尾

- `single`：寬 `0.80W`；高 `min(width/ratio, 0.86W)`；左緣落在剩餘自由空間的 0.30–0.70 帶內，由 seed 決定。
- `tailSingle`：寬 `0.62W`；由 seed 決定緊靠左緣或右緣。
- 兩者仍使用行距抖動與逐卡 ±5pt 錯位。

## 8. 決定性與無符號紀律

所有亂數均由 `(wallSeed, purposeSalt, rowIndex, itemIndex)` 派生：

```text
seedBits = UInt64(truncatingIfNeeded: wallSeed)
combined = seedBits
         XOR stableFNV1a64(purposeSalt)
         XOR rowBits  × 0xD1B54A32D192ED03
         XOR itemBits × 0x94D049BB133111EB
random = SplitMix64(combined)
unit = Double(random >>> 11) / 2^53
```

位移使用邏輯右移，乘加採 UInt64 回繞。`Int32.max + 1`、`UInt32.max`、接近 `Int.max` 與負 seed 都在測試內。同輸入、同 seed、同 W 必得相同 plan。

用途鹽目前分開為：`template`、`row-gap-x`、`stack-gap-y`、`row-gap-y`、`single-x`、`tail-side`、`card-offset-y`。新增亂數用途必須新增鹽，不得借用現有序列。

## 9. 第七批研究原則的實作映射

| 研究條目 | Swift 落點 | 裁決語義 |
|---|---|---|
| §52 `M03` | 一般行 `blockY` 計算與塊級中心線測試 | 實體共同水平中線轉譯為行內塊中線；不是固定視線高度 |
| §52 `M08` / `S02` | `applyFeaturedLookahead`、`moveFirstFeaturedIntoLargeSlot` | 「精選入既有大格」的符合性確認；未新增錨件系統或模板 |
| §52 `M04` / `S04` | `jittered(base:unit:)` 與每縫幾何 | 保留局部間隙紀律，但按人工裁決允許閾下 `±17.5%`；這覆蓋第七批的固定 gap 建議 |
| §52 `X01` | `verticalOffsetPoints = 5`、`revisitVerticalOffsetOnDevice = true` | 文獻不支持此值；它是人工風格裁決，不得描述為安裝公差 |

第七批的視線高度 `M01`、題材階序 `S03`、全牆矩形 `M10`、奇數偏置 `H02/H04` 均未進引擎。七模板維持均權，沒有虛構沙龍牆頻率。

## 10. 守門測試

`HangingWallEngineTests.swift` 鎖定：

- 1–50 精確消耗與 source index 完整性；
- 相鄰模板零連用；
- 獨件只吃精選、三完整行冷卻；
- 一般行右緣閉合、水平縫在 `[82.5%,117.5%)`；
- 零錯位態的塊中線共軸與疊柱整塊斷言；
- 生產態每卡相對零錯位基準不超過 5pt；
- 無精選時嚴格保序，精選前瞻的拉入／替換／行內翻轉逐欄審計；
- 同 seed 決定性與大／負 seed；
- 比例夾取、生成式 0.75；
- 非均權 1:4 在 20,000 次取樣收斂至 80% ±2%，0 權重抬 1；
- 一件非精選走 `tailSingle`，一件精選走 `single`。

## 11. 第九批標註分離與真機 debug 通道

第九批沒有改動第 2、4–8 節任何幾何、模板或亂數常數。新增 `HangingWallEngine.DebugOptions.VerticalOffsetMode`：

- `.zeroForDeviceReview`：DEBUG 下把卡級錯位設為 0，僅供真機滾動對照；
- `.approvedFivePoints`：既定 `±5pt` 生產態；
- 非 DEBUG build 無論傳入哪一態都硬鎖 `verticalOffsetPoints = 5`。

守門比較 0／5 兩 plan，要求 row、template、sourceIndex、x、width、height 全同，只允許 y 不同。`device-review-offset-0pt.png` 與 `device-review-offset-5pt.png` 位於 `Artifacts/NinthBatchAcceptance/`。

驗收 renderer 不再把 `FEATURED`、五星、source index 或 QA 編號傳入卡面；這些只在 wall header。封面如被獨件高度上限裁短，renderer 傳入 placement 的可見寬高比，讓文字在中央可見區重排；掛法 placement 本身不變。

## 12. 驗收產物與交接

重現命令：

```sh
swift run HangingWallPreviewRenderer Artifacts/EighthBatchHangingSwift
```

產物包含 1/2/3/14/30/50 六個數量檔位，各有彩色與灰階，共 12 張 PNG。每張表頭含 row 數、模板直方圖、精選入大格數與 seed；卡面一律由 `ExhibitionPosterCover` 以 v2 實渲染，生成式顯示比例固定 0.75，畫布固定 `#FAF9F5`。精確清單在 `Artifacts/EighthBatchHangingSwift/manifest.md`。

production `±5pt` 已於 2026-07-21 人工核可並隨第十一批一次性 Frozen；0 態只留 debug。正式交接如下：

1. 本文件與 `Sources/ExhibitionPosterLayout/HangingWallEngine.swift` 成為掛法規則的唯一規範源；如兩者歧異，以通過測試的 Swift 常數與演算法為準並同步修正文檔。
2. HTML playground 只保留歷史存檔，不再作生成、參數或驗收依據。
3. 後續調整須先改 Swift 規格與測試，再改實作；不可從 HTML 反向覆蓋 Swift。

第十一批沒有改動本文件第 2、4–8 節任何掛法幾何、模板、亂數或常數。收官 50 牆位於 `Artifacts/EleventhBatchFrozen/`；新增的 secondary 錨點直方圖是封面文字監控，不介入掛法 placement。
