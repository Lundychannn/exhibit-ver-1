# 修正項目與最小重現

本文件為第三、四批歷史驗證；第五批分層生成器與新四牆見 `LayeredPaletteV2CandidateSpecification.md`。

所有案例都可由 `swift test` 重跑；視覺基準位於 `Tests/ExhibitionPosterLayoutTests/__Snapshots__/`。

| 修正 | 最小重現／驗證 |
| --- | --- |
| 純漢字中日辨識 | `東京物語` 自動判為 `.japanese`；顯式 `.chinese` 仍優先。 |
| 實體明體 | 中文載入內嵌 `SourceHanSerifTW-Bold`，退回 `STSongti-TC-Bold`；日文使用 `HiraMinProN-W6`。 |
| 阿拉伯右對齊 | `arabic-centered.png` 與 `arabic-right-aligned.png` 分別固定 `.center`／`.trailing`；RTL 下後者的 frame、文字與 overlay 使用視覺右側的 `.leading`。 |
| 直排欄序與字符 | `「時間」12`：首段位於視覺最右且較大；括號轉直式形，`12` 使用縱中橫。`記憶2026` 因四位數不支援而回退橫排。 |
| 中英交錯 | `未來 Future 記憶 Memory` 拆為主標 `未來記憶`、副標 `Future Memory`，保序且不重複。 |
| 詞數等於行數 | `Form Memory Light` 配三行，得到一詞一行；所有 plan 都驗證 `lineCount == chunks.count`。 |
| 中日文分詞 | `東京現代美術館特別展` 先以 `NLTokenizer` 取詞，再以空 separator 平衡；合併後與原題一致。 |
| 4:3 | 八種 `PosterTitleLayout` 各一張 400×300 snapshot；2:3 仍是預設。 |
| 注入式配色（C 對照） | 同一 title+seed 的 palette 完全相等；10 個色相與 S/B 極值組合都驗證 3:1、4.5:1 可收斂；C 對照的 50–130 度不會輸出。 |
| 完整決定性 | 同一 title+seed 的 plan、palette 相等，同一 4:3 SwiftUI view 連續渲染的像素資料也相等。 |
| 八種母題 | `.none`、圓、弧、四分之一圓、斜線、色帶、錯位框、同心線都可由 hash 產生；測試確認全數可達。 |
| 母題參數 | 尺寸 0.40–1.10 倍畫布寬、中心位置 −0.12–1.12、旋轉 −38°–38°，均為 title+seed 的 FNV 衍生值。 |
| 花紋與重疊 | 無花紋、細點陣、平行線、同心環全數可達；花紋 α≤0.15。保守母題框碰到標題安全區時，母題與花紋 α 各乘 0.5。 |
| 裝飾對比（C／淺底） | 1,000 組 title+seed 檢查 source-over 合成；非 none 母題對比 ≥1.10，母題、花紋與合成對比均 ≤ 主標對比 ×0.5。 |
| OKLCH 灰調（C 對照） | 背景 L 0.886–0.894、C 0.024–0.031，轉換後 HSB S 保持 0.06–0.16；2,000 組背景相對亮度最大差 ≤0.04。 |
| 錨點抖動（C 對照） | 十個錨點加入 ±12° 決定性抖動；45°／140° 邊界裁切；2,000 組結果均未進入 50–130°。L/C 使用開區間連續值。 |

C 對照組的第三批三張 50 格 QA 牆：

- `Artifacts/palette-muted-50-wall.png`：覆蓋順序，包含全部 29 種有效母題／花紋組合、10 色相錨點與 8 版型。
- `Artifacts/palette-muted-50-wall-hue-sorted.png`：依最終抖動後色相排序，檢查禁用色域斷層、撞色、重複感與可讀性。
- `Artifacts/palette-muted-50-wall-grayscale.png`：色相排序後去色，檢查各錨點的感知亮度齊平。
- `Artifacts/ProductionSamples/`：六張 640×480 px（320×240 pt @2x）實際卡片比例樣張，三種花紋各兩張。

每格標示 final H/L/C、HSB S/B QA 值、錨點、母題／花紋、尺寸、位置、旋轉、resolved layout、是否碰撞安全區、最終透明度、主標對比與 seed。

## 第四批 v2 候選驗證（尚未凍結）

- 兩基準色實測：`#B3C9B1 = OKLCH(0.812620811, 0.040873453, 142.896976°)`；`#4C79A1 = OKLCH(0.560486451, 0.079797132, 246.608660°)`。
- 連續色相研究重新圈定候選排除段為 72–108°；舊 50–130° 不適用 v2。
- A1、A2、B、C 使用同一批 50 組 title+seed 輸出於 `Artifacts/PaletteV2Comparison/`。
- v2 背景 L < 0.62 使用淺色墨，L ≥ 0.62 使用深色墨；兩方向各有收斂測試。
- 淺底裝飾地板／上限為 1.10、主標對比 ×0.50；深底為 1.12、主標對比 ×0.55。edgeBand 色帶與帶內字隨墨模式反轉。
- `循環城市未完成明日檔案` 的 tokenizer units 為 `循環／城市／未／完成／明日／檔案`；引擎輸出 `循環城市／未完成／明日檔案`，且所有 chunk View 禁止二次換行。
- 詳細常數、測試名與凍結閘門見 `PosterPaletteV2Comparison.md` 與 `Requirements11To16Audit.md`。
