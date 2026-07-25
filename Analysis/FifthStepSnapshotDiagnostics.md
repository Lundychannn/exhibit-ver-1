# 第五步收尾：快照診斷與警告清理

日期：2026-07-25  
結論：**純環境漂移（確定性偏差）**。目前沒有渲染不確定性的證據；package 源碼與 golden snapshots 均未修改。

## 1. PhotoKit Swift 6 concurrency 警告

`PhotoKitLibraryService.saveCapturedImage` 原本讓兩個 PhotoKit escaping completion closures 共同讀寫一個 captured local variable。Swift 6 對這個跨並行邊界的可變捕獲發出警告。

修正後以標準庫 `Synchronization.Mutex<String?>` 保存 change request 產生的 placeholder identifier：

- `performChanges` closure 在 `withLock` 中寫入 identifier。
- completion handler 在另一個 `withLock` 中讀取 identifier。
- service 本身仍維持 `@MainActor`；沒有使用 `@unchecked Sendable`、`nonisolated(unsafe)`，也沒有降低或關閉 strict-concurrency 檢查。

驗證：

- iOS Simulator build/run：成功，0 warnings。
- App test target：27 passed、0 failed、0 skipped，diagnostics 0 warnings。

## 2. 凍結環境證據

### 可確認事項

| 項目 | 凍結基準 | 目前環境 |
|---|---|---|
| 凍結日期 | v1：2026-07-19；responsive v2／第十一批：2026-07-21 | 2026-07-25 診斷 |
| 最低平台 | iOS 17、macOS 14 | package 宣告未變 |
| macOS | **無法由現有 workspace 證據還原** | macOS 27.0，build `26A5388g` |
| Xcode | **無法由現有 workspace 證據還原** | Xcode 26.6，build `17F113` |
| Swift | 未記錄 | Swift 6.3.3 (`swiftlang-6.3.3.1.3`) |

依據：

- `Analysis/PosterSystemFinalSpecification.md` 記錄 v1 凍結日 2026-07-19 與 iOS 17／macOS 14 最低平台。
- `Analysis/PosterCoverResponsiveV2Specification.md` 與 `Analysis/EleventhBatchFrozenAcceptance.md` 記錄 2026-07-21 Frozen。
- 一個既有 golden（`arabic-centered.png`）的檔案 birth／modified timestamp 是 2026-07-19 13:17:05 +0800；PNG metadata 沒有產生工具版本。
- workspace 內沒有 `.git` 目錄，因此不能查到題目所指的 git log；也沒有 `.github/workflows`、CI 設定或保留下來的 CI log。
- `Decisions.md`、上述 frozen 文件與 package manifest 都沒有記錄當時的 macOS／Xcode 版本。

因此，舊版 macOS／Xcode 的精確版本是**證據缺口**，不是可安全推定的值。本報告不以日期反推或猜測工具鏈版本。

## 3. 同機五連跑

指令：

```sh
swift test --filter PosterSnapshotTests
```

五次均 exit 1，且失敗集合完全相同：

| Run | 失敗數 | 失敗快照 |
|---|---:|---|
| 1 | 6 | `4x3-dense`, `4x3-stacked`, `arabic-centered`, `arabic-right-aligned`, `cjk-read-order-monumental-4-characters`, `cjk-read-order-stacked-4-characters` |
| 2 | 6 | 同 Run 1 |
| 3 | 6 | 同 Run 1 |
| 4 | 6 | 同 Run 1 |
| 5 | 6 | 同 Run 1 |

失敗集合穩定度：**5/5 完全一致**。

為取得 current PNG，又不覆寫原 golden，另把 package 複製到 `/tmp` 隔離目錄，在副本中以 record mode 渲染五次，再把每次輸出另存。五組 current PNG 對六個失敗案例均為**逐像素完全一致**。原 package source 與原 golden 在診斷前後的 SHA-256 manifest 經 `cmp` 驗證一致。

## 4. 像素差異

計算定義：

- 最大單像素差：同一像素 RGBA 四通道中最大的絕對 8-bit 通道差，範圍 0–255。
- 差異像素：任一 RGBA 通道不相等即計入。
- 下表使用五組 current 的中位 run；因五組逐像素相同，所有 run 的數值其實一致。
- bbox 格式為 `minX:minY–maxX:maxY`，採分析器解碼後的像素座標。

| 快照 | 最大單像素差 | 差異像素 | 佔全圖 | bbox | 集中區域與型態 |
|---|---:|---:|---:|---|---|
| `4x3-dense` | 1/255 | 31 | 0.006458% | `329:365–671:402` | 中央標題一帶極少量邊緣／合成取整像素；無色塊改色、無位移 |
| `4x3-stacked` | 1/255 | 189 | 0.039375% | `194:148–792:590` | 斜向半透明裝飾、粒子與字形邊緣的稀疏取整差；不是連續色塊 |
| `arabic-centered` | 1/255 | 394 | 0.114005% | `38:42–453:679` | 阿拉伯字形抗鋸齒邊緣、圓形 motif 邊緣及小字周圍的稀疏差異 |
| `arabic-right-aligned` | 1/255 | 394 | 0.114005% | `38:42–453:679` | 與 centered 案例相同：文字與半透明圓形邊緣取整差，無幾何位移 |
| `cjk-read-order-monumental-4-characters` | 1/255 | 295 | 0.061458% | `4:15–599:415` | 92.54% 差異落在高梯度邊緣，集中於大型 CJK 字形與裝飾曲線抗鋸齒 |
| `cjk-read-order-stacked-4-characters` | 1/255 | 22 | 0.004583% | `4:15–171:210` | 裝飾曲線／背景合成邊界的 22 個離散取整像素，無文字或版面位移 |

判讀要點：

- 若有 1 px 幾何位移，深淺交界通常會出現遠大於 1 的通道差；這六項的全域最大值都只有 1。
- 五次測試名稱集合固定，五次 current render 又逐像素完全相同，排除本次觀察範圍內的隨機種子、排程或字型 rasterization 抖動。
- 差異只佔 0.004583%–0.114005%，且形態是邊緣／alpha composition 的 8-bit rounding，不是大面積色彩、內容、排版或位置改變。

### 三聯圖與機讀數值

- [`4x3-dense`](SnapshotDiagnostics/4x3-dense-triptych.png)
- [`4x3-stacked`](SnapshotDiagnostics/4x3-stacked-triptych.png)
- [`arabic-centered`](SnapshotDiagnostics/arabic-centered-triptych.png)
- [`arabic-right-aligned`](SnapshotDiagnostics/arabic-right-aligned-triptych.png)
- [`cjk-read-order-monumental-4-characters`](SnapshotDiagnostics/cjk-read-order-monumental-4-characters-triptych.png)
- [`cjk-read-order-stacked-4-characters`](SnapshotDiagnostics/cjk-read-order-stacked-4-characters-triptych.png)
- 完整逐 run 數值：[`metrics.csv`](SnapshotDiagnostics/metrics.csv)、[`metrics.json`](SnapshotDiagnostics/metrics.json)
- 可重跑分析器：[`generate_triptychs.swift`](SnapshotDiagnostics/generate_triptychs.swift)

熱圖中深色代表相同像素，紅／黃代表至少一個通道不同；為提高可見度，1/255 的差異已被視覺放大。

## 5. 定性結論

分類：**純環境漂移（確定性偏差）**。

這個分類由兩條獨立證據支持：

1. 穩定性：五次原測試的失敗集一致，五次隔離 current render 也逐像素一致。
2. 形態：最大差僅 1/255，且僅出現在抗鋸齒、透明合成或圖形邊緣的少量像素。

「渲染不確定性」與「兩者混合」目前均不成立。最合理的來源是 frozen baseline 與目前 macOS／Xcode 圖形／文字 rasterization stack 間的確定性取整差異；由於舊工具鏈版本缺失，無法再縮小到某個確切 OS 或 Xcode 版本。

## 6. 暫時驗收門檻

依本次決策，App 側暫以：

- package 非快照測試：**95/95 passed**；
- App test target：**27/27 passed，0 warnings**；

作為門檻。快照測試的 exact-pixel gate 凍結待決，未更新任何 golden。恢復 gate 前，需明確決定快照支援的 host/toolchain，或另行批准 baseline 更新。
