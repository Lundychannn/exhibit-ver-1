# 第十二批：封面字體雙聲道研究

狀態：**研究提案，不是 production 規格**  
畫布：`#FAF9F5`  
不變項：v2 色彩、裝飾選擇、掛法幾何與常數、T1/T2、0.75× 淨距、production 5pt、既有 Frozen 戳。

## 1. 結論先行

雙聲道在技術與字形覆蓋上可行，但目前不宜直接落地。

- **觀感可行**：按版式家族分派時，F1 的留白／編輯型結構由襯線承擔，F2 的軸線／邊帶型結構由無襯線承擔，牆面節奏比無條件混合更容易讀出規律。
- **實作可行**：本批研究 target 已以同一卡單一軸、分文種映射實渲染；每個字型在程序啟動時驗證 OFL 文本、PostScript 名稱、指定語系 glyph 與可變軸。
- **主要風險一：Instrument Serif 只有 400**。它的展示感最鮮明，但無法以原生字重匹配 Source Han Serif／Noto Serif 的 Bold 主標，跨文種的重量連續性弱。
- **主要風險二：CJK 地域形與體積**。單一 CN/TW 檔並不能高品質代理日、韓；完整 TW/JP/KR、兩軸各一個 Bold 的六檔為 37,924,332 bytes。扣除 app 已有的 Source Han Serif TW Bold，仍淨增 29,670,684 bytes（28.30 MiB）。
- **候選偏向**：若只在案一／案二中選較低遷移風險者，案二 Fraunces 較優；它有 100–900、9–144 optical size，能讓 Latin 與其他文種的 Bold 更接近。這是本批提案，不是採納決定。
- **分派偏向**：按版式家族比牆種子的 60:40 固定 cohort 更有可解釋性；種子案可作較低規律、較高變化的備選，但在 edgeBand／verticalColumns 偶遇襯線時會削弱結構語氣。

## 2. 超家族配對與授權核驗

「單卡單軸」指同一卡所有文種都從同一聲道取得字型；它不等於跨文字系統強行使用同一個 font file。每個聲道是一張鎖死的文種映射表。

| 軸 | 文種／地域 | 首選 | 研究檔／回退鏈 | 字重與軸 | 授權核驗 |
|---|---|---|---|---|---|
| 無襯線 | Latin | Archivo | Archivo → system sans（僅資產故障） | `wght 100–900`, `wdth 62–125` | OFL 1.1；[官方 metadata](https://github.com/google/fonts/blob/main/ofl/archivo/METADATA.pb)、[OFL](https://github.com/google/fonts/blob/main/ofl/archivo/OFL.txt) |
| 無襯線 | 繁中 | Source Han Sans TW | TW Bold → PingFang TC | 上游 7 字重；本批 Bold | OFL 1.1；[Source Han Sans LICENSE](https://github.com/adobe-fonts/source-han-sans/blob/release/LICENSE.txt)、[release](https://github.com/adobe-fonts/source-han-sans/releases) |
| 無襯線 | 日文 | Source Han Sans JP | JP Bold → Hiragino Sans | 上游 7 字重；本批 Bold | 同上 |
| 無襯線 | 韓文 | Source Han Sans KR | KR Bold → Apple SD Gothic Neo | 上游 7 字重；本批 Bold | 同上 |
| 無襯線 | 阿文 | Noto Sans Arabic | Noto Sans Arabic → system Arabic sans | `wght 100–900`, `wdth 62.5–100` | OFL 1.1；[官方 metadata](https://github.com/google/fonts/blob/main/ofl/notosansarabic/METADATA.pb) |
| 無襯線 | 泰文 | Noto Sans Thai | Noto Sans Thai → system Thai sans | `wght 100–900`, `wdth 62.5–100` | OFL 1.1；[官方 metadata](https://github.com/google/fonts/blob/main/ofl/notosansthai/METADATA.pb) |
| 襯線案一 | Latin | Instrument Serif | Instrument Serif → system serif | **只有 400 Regular／Italic**，無 variable axis | OFL 1.1；[官方 metadata](https://github.com/google/fonts/blob/main/ofl/instrumentserif/METADATA.pb)、[OFL](https://github.com/google/fonts/blob/main/ofl/instrumentserif/OFL.txt) |
| 襯線案二 | Latin | Fraunces | Fraunces → system serif | `wght 100–900`, `opsz 9–144`, `SOFT 0–100`, `WONK 0–1` | OFL 1.1；[官方 metadata](https://github.com/google/fonts/blob/main/ofl/fraunces/METADATA.pb)、[OFL](https://github.com/google/fonts/blob/main/ofl/fraunces/OFL.txt) |
| 兩個襯線案 | 繁中 | Source Han Serif TW | TW Bold → Songti TC | 上游 7 字重；本批 Bold | OFL 1.1；[Source Han Serif LICENSE](https://github.com/adobe-fonts/source-han-serif/blob/master/LICENSE.txt)、[官方 repo](https://github.com/adobe-fonts/source-han-serif) |
| 兩個襯線案 | 日文 | Source Han Serif JP | JP Bold → Hiragino Mincho | 上游 7 字重；本批 Bold | 同上 |
| 兩個襯線案 | 韓文 | Source Han Serif KR | KR Bold → AppleMyungjo | 上游 7 字重；本批 Bold | 同上 |
| 兩個襯線案 | 阿文 | Noto Naskh Arabic | Noto Naskh Arabic → system Naskh | `wght 400–700` | OFL 1.1；[官方 metadata](https://github.com/google/fonts/blob/main/ofl/notonaskharabic/METADATA.pb) |
| 兩個襯線案 | 泰文 | Noto Serif Thai | Noto Serif Thai → system Thai | `wght 100–900`, `wdth 62.5–100` | OFL 1.1；[官方 metadata](https://github.com/google/fonts/blob/main/ofl/notoserifthai/METADATA.pb) |

補充：Source Han／Noto CJK 的官方說明均列出五語與七個靜態字重，也提供 variable 及 region-specific subset；見 [Noto Sans CJK README](https://github.com/notofonts/noto-cjk/blob/main/Sans/README.md) 與 [Noto Serif CJK README](https://github.com/notofonts/noto-cjk/blob/main/Serif/README.md)。本批實測先暴露了 CN/TW 檔缺韓文 glyph 的問題，再補成 TW／JP／KR 地域鏈。CN 可變檔只作簡中與 variable／體積研究，不拿來代理日韓。

### 為何案二選 Fraunces，不選 Source Serif

Source Serif 亦為 OFL 且有完整 variable／多字重覆蓋；[官方 repo](https://github.com/adobe-fonts/source-serif) 可核驗。案二仍選 Fraunces，因本批目標是比較「第二種展示聲音」：Fraunces 的 `opsz`、`SOFT`、`WONK` 能提供較明顯而可控的展示性，同時保有 100–900。研究設定為 `wght 700 / opsz 72 / SOFT 15 / WONK 0`，未加入第三案或中間配方。

## 3. Archivo 可變寬度評估

CoreText 在研究資產上實際讀到 `wght` 與 `wdth`。同一字串 `VARIABLE WIDTH`、64pt、`wght 700` 的 advance：

| wdth | advance |
|---:|---:|
| 62 | 375.11pt |
| 82 | 470.72pt |
| 100 | 556.77pt |
| 125 | 704.87pt |

62→125 的寬度差為 87.9%，證明不是名義軸。若後續採納，建議把寬度值綁到版式／響應式級別，不能以逐卡 RNG 隨機；否則同一無襯線聲道內會再產生不受控的第三層聲音。本批牆採 `wdth 82 / wght 700`，只是研究設定。

## 4. 兩種分派原則

### A. 按第十批版式家族

| 家族 | 成員 | 字體軸提案 | 理由 |
|---|---|---|---|
| F1 Quiet Field | monumental, stacked, splitGrid, bilingualCross, denseEditorial | 襯線 | 標題面積大、留白或編輯語氣較強，能承受筆畫對比；案一的輕展示感也只有在這類較寬槽位較安全。 |
| F2 Axial Signal | verticalColumns, edgeBand, rightToLeftBlock | 無襯線 | 窄帶、軸線、方向性是主結構，無襯線的均勻筆畫在窄槽與小尺寸更穩定。阿文仍走 Noto Sans Arabic，不以 Latin Archivo 代理。 |
| F3 Balanced Geometry | motif／pattern metadata | 不覆寫 title 軸；若獨立展示則無襯線 | production 已裁決 title layout 為 typography authority。F3 不應因裝飾抽樣改變同一卡字體；獨立研究卡用無襯線保持中性。 |

這是依既有家族語義與樣張作的**設計提案**，不是 550 樣本統計。

### B. 按牆種子低粒度

- 固定五卡 cohort：`sans, sans, serif, sans, serif`，即精確 60:40。
- 牆種子只旋轉 cohort 的起點；不是每卡獨立抽籤，也不讓同一卡混軸。
- 30 件牆精確為 18 sans／12 serif；18 件策略樣張因長度與相位為 11／7。
- 優點是同一版式可見兩種聲音、牆面較活；缺點是版式與字體沒有結構因果，窄 edgeBand 偶遇襯線時風險較高。

**研究判定：A 優先、B 保留。** 若人工偏好 B，應再增加「窄槽不得分到 Instrument」之類約束；但那會破壞本批限定的純 seed 低粒度案，所以本批沒有偷加。

## 5. Glyph bounds 與碰撞墊值

量測條件：CoreText 100pt、實際 glyph-path bounds、代表性 combining-mark／descender stress string。完整值見 `glyph-bounds.csv`／`.json`。

| 文種 | 聲道 | ink top | ink bottom | x-height | 相對 current |
|---|---|---:|---:|---:|---|
| 泰文 | current system | 1.111em | 0.188em | 0.523em | 基準 |
| 泰文 | Noto Sans Thai | 1.036em | 0.212em | 0.556em | 上標低 0.075em；下延深 0.024em；x-height +6.2% |
| 泰文 | Noto Serif Thai | 1.056em | 0.240em | 0.536em | 上標低 0.055em；下延深 0.052em；x-height +2.5% |
| 阿文 | current system | 0.813em | 0.171em | 0.523em | 基準 |
| 阿文 | Noto Sans Arabic | 0.762em | 0.272em | 0.546em | 下延深 0.101em；x-height +4.3% |
| 阿文 | Noto Naskh Arabic | 0.680em | 0.252em | 0.542em | 下延深 0.081em；x-height +3.6% |

判定：

1. **不需要立刻放大既有額外墊值**。現行泰文 `top 0.22 / bottom 0.08 / side 0.05em`、阿文 `top 0.08 / bottom 0.20 / side 0.06em` 是加在真實 glyph bounds 外；本批六個 stress run 除 current Thai top 0.029em 外，皆未越出自身 typographic box，左右也沒有越界。
2. **需要按實際字型重算真實 bounds 與 x-height**。Noto 阿文下延比 current 深 0.081–0.101em；若 planner 偷用舊字型量測再套新字型，0.20em 額外 pad 也救不了錯誤的 anchor box。
3. 0.75× 淨距常數不用重啟，但其 pt 結果會隨新 x-height 增加約 2.5–6.2%。後續實作必須由同一 CTFont descriptor 同時供 render 與 measure。
4. 本批只含代表性字串；採納前仍需以泰文多層上標、阿文 tashkeel、拉丁 diacritic 與 CJK 標點懸掛擴大 corpus，並在 iPhone 真機重跑。結論是「現值暫留」，不是新的 Frozen 戳。

## 6. 樣張索引

主要對照牆（30 件、現行掛法引擎、彩色與灰階）：

- `wall-30-current-{color,grayscale}.png`
- `wall-30-dual-instrument-{color,grayscale}.png`
- `wall-30-dual-fraunces-{color,grayscale}.png`

補充：

- `assignment-strategies-{color,grayscale}.png`：兩候選 × 家族／seed cohort。
- `full-engine-members.png`：8 個 live title layout + 8 motif + 4 pattern；motif/pattern 用 archived v1 path 曝光，未假裝它們是 v2 title layout。
- `superfamily-pairing.png`：Latin、繁中、日、韓、阿、泰的 current／sans／serif I／serif II。
- `glyph-bounds.png`、`glyph-bounds.csv`、`glyph-bounds.json`。
- `archivo-width-axis.png`、`archivo-width-axis.csv`。
- `font-assets.json`、`font-sha256.txt`、`cjk-subset-estimate.csv`。

樣張注意：current 欄直接調 production `ExhibitionPosterCover`；dual 欄使用隔離的 research cover。dual 只替換字型聲道，沿用 production layout plan、v2 palette 與掛法 plan；其目的為方向比較，不是 pixel golden，也沒有寫回 production。

## 7. CJK app 體積附錄

資料來源為 `Data/posters.csv` 的 550 樣本，其中 CJK 三組各 50 張；標題 corpus 的非空白 unique character 為繁中 165、日文 194、韓文 131。

| 情境 | bytes | MiB | 可否直接採 production |
|---|---:|---:|---|
| 六個完整地域 Bold（sans/serif × TW/JP/KR） | 37,924,332 | 36.17 | 可覆蓋較廣，但仍須確認簡中 locale 策略 |
| 扣除 app 現有 Source Han Serif TW Bold 的淨增 | 29,670,684 | 28.30 | 真實上限級估算 |
| 150 張 CJK 標題 corpus 的六檔子集 | 378,644 | 0.36 | **不可**；只覆蓋既有樣本 |
| 保留現有完整 Serif TW，只新增其他五個 corpus 子集 | 315,208 | 0.30 | **不可**；同上 |

FontTools 實測流程：固定使用的單一 Bold；保留 OpenType layout features；以各 locale 的實際 `title_text` + 回歸標題裁切；不含 hinting。數字不含簽章／IPA zip 差異。

若產品允許任意展名，corpus-only subset 會直接產生缺字，不能採用。進 production 前必須先裁決內容契約：

- 任意使用者輸入：使用完整 regional font、較大的 Unicode allowlist，或可靠的按需字型資源；app thinning 不會自動替你按字元裁 OTF。
- 固定策展資料：可由 CI 從已發布 title corpus 產生版本化 subset，但每次內容更新必須跑缺字守門。
- 混合模式：內建常用字集 + server/on-demand 補充；需另評估首屏離線與授權檔隨包策略。

## 8. Golden 作廢範圍

若雙聲道被採納，現有 `Tests/ExhibitionPosterLayoutTests/__Snapshots__` **32/32 張都視為必然受影響候選**：八版式、CJK 讀序、阿文、超長 Latin、boundary 與 edgeBand 都含 title glyph。不得只重錄看起來不同的幾張；應先以像素 diff 證明未變者，再選擇性保留。

另需重跑但不要覆蓋歷史封存件：

- 第八／十一批掛牆 acceptance（cover 內像素變，掛法 geometry 不應變）。
- 第九批窄寬、雙語碰撞與事故卡。
- 第十／十一批翻譯聲音全成員與 50 牆。
- `ProductionSamples` 與 responsive width 斷言。

不應作廢：純 `HangingWallEngine` 幾何、palette 數值、裝飾選擇 hash、SplitMix64 決定性。它們要繼續當「字型改動不得外溢」的守門。

## 9. 若採納的遷移步驟提案

1. 新批次先裁決：Instrument／Fraunces 其一，以及家族／seed 分派其一；本批不替人工落槌。
2. 在核心 library 建 `PosterTypefaceAxis` 與 `(axis × locale/script)` registry；比較器不得持有 production assignment。
3. 把 rendering 與 CoreText measurement 改為共用同一 face + variation descriptor；先補 glyph coverage、locale region、variable-axis 邊界測試。
4. 字型資產以 TW／JP／KR 分包；依產品輸入契約選完整檔或 CI subset，將 OFL 一併打包並記錄 SHA256。
5. 實作單卡軸解析；雙語 primary／secondary 只按文種換 face，不換 axis。F3 不覆寫 title layout authority。
6. 重跑每版式 × 五語系 × 三寬度、glyph collision、0.75× 淨距與 T1/T2；常數不擅改，若新字型顯示現值不合適則另開批次裁決。
7. 先跑全部 32 golden 的 diff，僅重錄能由字型遷移解釋者；掛法／色彩／裝飾 diff 視為回歸。
8. 比較 app archive 的 installed size 與首屏記憶體，做 iPhone 0/5pt 滾動複審，最後才更新 typography Frozen 規格。

## 10. 可重現性與邊界證明

- 研究 renderer：`TwelfthBatchPreviewRenderer`，只有獨立 executable target 與其 Resources。
- production library 的字型、layout assignment、掛法、色彩與 Frozen 常數未修改。
- 字型資產總量 55,731,464 bytes 是研究包，不是 app 提案大小；它包含候選、完整地域面與 CN variable 診斷檔。
- 研究牆所有幾何由現行 `HangingWallEngine` 計算；大牆 plan 與卡 model 在 SwiftUI `body` 外預算，使用穩定 source index，避免研究 renderer 自身造成不必要的重算噪聲。
