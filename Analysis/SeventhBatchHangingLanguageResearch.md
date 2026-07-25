# 修正指令第七批：掛法視覺語言研究

日期：2026-07-19  
狀態：研究批完成；未改生產代碼；行內「頂齊／中線齊」仍待人工裁決  
研究畫布：`#FAF9F5`  
範圍排除：v2 色彩系統、直幅裁切帶 0.66–0.75、模板成員增刪

## 0. 結論先行

1. 可直接帶入產品的不是「57／58／60 吋視線高度」，而是三個更抽象的秩序：**羣組共用一條可讀基準、間隙在局部保持一致、先確定視覺錨點再填補小件**。
2. 行內中線齊有足夠的實體掛畫傳統支撐，值得與現行「頂齊＋0–10 px 縱向錯位」並列裁決；但文獻沒有證明它在手機縱向時序中必然優於頂齊，所以本批不替人工做最終決策。
3. 現行 10 px 若以本 workspace QA 卡寬 176 px 校準，為卡寬 **5.68%**。實體掛畫的 2–6 in／5–15 cm 直接正規化後多在卡寬 12.5–37.5%，搬到手機會過度鬆散；建議保留 10 px 作數位轉譯，而不是照抄實體比例。
4. 若 `0.35` 代表 `10 px × (1 ± 0.35)`，候選範圍為 **6.5–13.5 px**。各來源反覆要求同一羣組內間距一致，因此此抖動沒有文獻支持；研究修訂樣張用固定 10 px。
5. 實體安裝以水平尺／雷射追求「齊平」，未找到可引用的縱向安裝公差數值。產品的 0–10 px 因而是風格化錯位，不是手工公差的數位模擬；若要保留手工感，建議另測 0–2 px，而非稱作物理公差。
6. 找不到歷史沙龍牆可重現的羣組尺寸／模板頻率統計。Framebridge 當期 24 個已能核對件數的套件只能作家居市場側寫，不能拿來訓練沙龍模板權重；**模板權重維持人工調參，不虛構統計**。

## 1. 證據分級與「硬規範」定義

- **硬規範**：來源以 standard、must、minimum、formula 或 venue requirement 明確規定，且可量測重現。只在該來源／場館範圍內是硬規範，**不代表全球美術館通用法規**。
- **風格建議**：來源明說 guideline、about、consider，或屬歷史慣例、室內設計法則、專家經驗。
- **信心—有出處**：原頁或 PDF 可直接核對原句／數值。
- **信心—常識共識**：兩個以上來源方向一致，但沒有共同的單一數值標準。
- **信心—待查證**：只找到二手／商業來源，或付費手冊正文未能逐頁核對。

本研究刻意把「機構內硬規範」與「普遍真理」分開。例如 Purdue 寫 58 in on center，Samek Art Museum 寫 60 in，Toledo Museum of Art 教材寫 57 in；差異本身證明這是一個場館基準帶，而非唯一數字。

## 2. 第 52 條：原則清單

### 2.1 美術館與畫廊佈展

| 編號 | 原則 | 級別 | 原始值／原句可核對內容 | 來源 | 信心 |
| --- | --- | --- | --- | --- | --- |
| M01 | 展覽先定共同視線／中心線 | 硬規範（來源內） | Purdue：每件或羣組中心 **58 in**；TMA：**57 in**；Samek：**60 in**；Alive Being：常見 eyeline **1.4–1.6 m** | [Purdue Hanging Guide](https://cla.purdue.edu/rueffgalleries/Forms/HangingGuide.pdf)、[TMA hanging slides](https://theartscommission.org/assets/the-arts-commission-x-tma_hanging-artwork-slides.pdf)、[Samek Art Museum](https://museum.bucknell.edu/2021/08/13/what-takes-so-long/)、[Installation guide](https://alivebeing.com/resources/pdf/Art-installation-guide.pdf) | 有出處 |
| M02 | 多件羣組視為一件大作品來定中心 | 硬規範（來源內） | Purdue：center of each piece **or grouping** at 58 in；TMA：lots of pieces together, treat as one big artwork，仍用 center line | 同 M01 前兩項 | 有出處 |
| M03 | 異尺寸作品用共同水平中線建立連續性 | 硬規範（來源內） | Alive Being：eyeline 是作品的 common horizontal mid-line；公式 `e + h/2`、fastener `e + (h/2 - d)` | [Installation guide](https://alivebeing.com/resources/pdf/Art-installation-guide.pdf) | 有出處 |
| M04 | 先定最小間隙與首尾空間，再算掛點 | 硬規範（來源內） | `s - Σw ÷ (#works+1)`；若首尾固定，`[s-Σw-2g1] ÷ (#works-1)`；羣組按最寬一列計 | [Installation guide](https://alivebeing.com/resources/pdf/Art-installation-guide.pdf) | 有出處 |
| M05 | 間距值依作品關係與尺度分帶，不存在單一通用值 | 硬規範（場館內） | TAG：羣組最小 **3 in**；16 in 寬中型件用 **4 in**；不相關大件至少 **16 in**；TMA salon 約 **2–6 in** | [TAG Hanging Guidelines](https://tidemarktheatre.com/wp-content/uploads/2022/04/TAG-Hanging-Guide.pdf)、[TMA slides](https://theartscommission.org/assets/the-arts-commission-x-tma_hanging-artwork-slides.pdf) | 有出處 |
| M06 | 先在地面／牆邊排全展，再打孔 | 硬規範（工作流程） | Purdue：先把作品沿預定牆面排在地上；TAG 同樣要求先靠牆擺放；Alive Being 要求 whole layout agreed in advance | [Purdue](https://cla.purdue.edu/rueffgalleries/Forms/HangingGuide.pdf)、[TAG](https://tidemarktheatre.com/wp-content/uploads/2022/04/TAG-Hanging-Guide.pdf)、[Installation guide](https://alivebeing.com/resources/pdf/Art-installation-guide.pdf) | 有出處 |
| M07 | 頂線／底線／軸線是局部羣組工具，不是中心線的普遍替代 | 風格建議 | Room & Board：mixed grid 以 vertical or horizontal axis 對齊；eclectic 讓若干框邊沿共同軸線；未找到 registrar 手冊把頂線或底線列為跨全展硬標準 | [Room & Board Frame Wall](https://www.roomandboard.com/images/pdf/rnb_frame_wall.pdf) | 有出處；普遍性待查證 |
| M08 | 先放最大／最強作品作視覺錨點，再由周圍小件補齊 | 風格建議 | Christie’s：start with the largest artworks first as anchors，smaller works added around them | [Christie’s salon-style guide](https://www.christies.com/stories/hanging-art-salon-style-guide-420177577fb8457c9bd109480ddff8ef) | 有出處 |
| M09 | 視覺重量應跨中線平衡，避免同側堆積 | 風格建議 | 1stDibs：畫不可見中線，避免任一側過重；TMA：檢查整牆 balance，避免一側巨縫、另一側只剩窄縫 | [1stDibs placement guide](https://www.1stdibs.com/blogs/the-study/how-to-arrange-wall-art/)、[TMA slides](https://theartscommission.org/assets/the-arts-commission-x-tma_hanging-artwork-slides.pdf) | 常識共識 |
| M10 | 羣組外輪廓收成乾淨矩形可增加整體性，但不是美術館硬規範 | 風格建議 | Framebridge Uneven Grid 明說 clean outer arrangement；Room & Board 要把羣組視為一件並相對牆／家具居中；未找到 registrar 量化矩形度 | [Framebridge Uneven Grid](https://www.framebridge.com/products/the-uneven-grid)、[Room & Board](https://www.roomandboard.com/images/pdf/rnb_frame_wall.pdf) | 待查證 |

### 2.2 沙龍掛法傳統

| 編號 | 原則 | 級別 | 原始值／歷史描述 | 來源 | 信心 |
| --- | --- | --- | --- | --- | --- |
| S01 | 沙龍掛法以高密度、由上到下／近乎滿牆為核心辨識 | 風格建議／歷史慣例 | SAAM：walls almost completely covered，top-to-bottom and side-by-side；Morse：floor-to-ceiling；Frye 2025：over 100 paintings floor to ceiling | [Smithsonian American Art Museum](https://americanart.si.edu/blog/eye-level/2010/16/877/best-ask-joan-art-renwick-gallerys-salon-style)、[Morse Museum](https://morsemuseum.org/on-exhibit/salon-style-paintings/)、[Frye Salon](https://fryemuseum.org/exhibitions/frye-salon-2025) | 有出處 |
| S02 | 大件置中心，周圍穿插小件 | 風格建議／歷史慣例 | SAAM：large paintings were hung on the center of the walls, surrounded by smaller works | [SAAM](https://americanart.si.edu/blog/eye-level/2010/16/877/best-ask-joan-art-renwick-gallerys-salon-style) | 有出處 |
| S03 | 傳統沙龍曾按題材等級分配視線高度 | 硬規範（歷史制度內） | Morse：history paintings 置 eye level；landscape、still life 填上下 | [Morse Museum](https://morsemuseum.org/on-exhibit/salon-style-paintings/) | 有出處 |
| S04 | 密掛仍需間距紀律；現代重演不等於零間距 | 風格建議 | 歷史 SAAM：有時近到沒有標籤空間；現代 TMA：small and consistent，約 **2–6 in**；Christie’s：可用 grid＋even spacing 保持連結 | [SAAM](https://americanart.si.edu/blog/eye-level/2010/16/877/best-ask-joan-art-renwick-gallerys-salon-style)、[TMA](https://theartscommission.org/assets/the-arts-commission-x-tma_hanging-artwork-slides.pdf)、[Christie’s](https://www.christies.com/stories/hanging-art-salon-style-guide-420177577fb8457c9bd109480ddff8ef) | 有出處 |
| S05 | 大小件與媒材交錯建立節奏，先有錨點再填縫 | 風格建議 | Christie’s：largest anchors＋smaller works around；mixing media and objects adds comparison；精確比例未給 | [Christie’s](https://www.christies.com/stories/hanging-art-salon-style-guide-420177577fb8457c9bd109480ddff8ef) | 有出處；比例待查證 |

### 2.3 家居 gallery wall

| 編號 | 原則 | 級別 | 原始值／統計 | 來源 | 信心 |
| --- | --- | --- | --- | --- | --- |
| H01 | 同羣組採均勻小間隙 | 風格建議 | Room & Board：about **2 in**；WallCraft：**5–8 cm / 2–3 in** | [Room & Board](https://www.roomandboard.com/images/pdf/rnb_frame_wall.pdf)、[WallCraft guide](https://www.wallcraft.studio/guides/gallery-wall-ideas) | 有出處 |
| H02 | 3／5／7 奇數羣組較動態 | 風格建議 | 多個家居指南提出 odd-number rule；沒有機構規範或實證效應量 | [Homes & Gardens 3-5-7](https://www.homesandgardens.com/interior-design/3-5-7-styling-method)、[WallCraft](https://www.wallcraft.studio/guides/gallery-wall-ideas) | 常識共識；實證待查證 |
| H03 | 用紙模板／1:1 掛圖先預演，再上牆 | 硬規範（套件工作流程） | Room & Board：描框、剪紙、painter’s tape；Framebridge：每套含 life-size hanging guide | [Room & Board](https://www.roomandboard.com/images/pdf/rnb_frame_wall.pdf)、[Framebridge Uneven Grid](https://www.framebridge.com/products/the-uneven-grid) | 有出處 |
| H04 | 現成套件沒有壓倒性的奇數偏好 | 風格市場觀察 | 2026-07-19 可核對件數的 Framebridge 24 套：2–15 件；中位數 3.5、眾數 3（8/24）；奇數 13/24 = **54.2%**，偶數 11/24 = **45.8%** | [Framebridge Gallery Walls](https://www.framebridge.com/collections/gallery-walls)、[Uneven Grid](https://www.framebridge.com/products/the-uneven-grid)、[Grand Organic](https://www.framebridge.com/products/the-hardwoods-grand-organic)、[Corner](https://www.framebridge.com/products/the-corner) | 有出處；僅單一商家快照 |
| X01 | 專業安裝目標是齊平，未找到可引的「手工垂直公差」數值 | 硬規範方向／數值缺失 | Samek 以公式確保同 eye level、equal spacing；McMaster／Museum Trade 使用 laser level；沒有來源把 0–10 px 類錯位稱為容許公差 | [Samek](https://museum.bucknell.edu/2021/08/13/what-takes-so-long/)、[McMaster preparator tips](https://museum.mcmaster.ca/preptip1/)、[Museum Trade](https://museumtrade.org/how-to-hang-a-consistent-centerline-with-an-uneven-floor-lasers-of-course/) | 常識共識；數值待查證 |

### H04 套件快照的計數明細

可核對件數序列：`9, 2, 3, 3, 8, 3, 3, 3, 3, 2, 5, 6, 15, 3, 10, 2, 2, 14, 5, 8, 3, 4, 11, 14`。

- 樣本數 24；總框數 141；範圍 2–15。
- 眾數 3：8 套（33.3%）；中位數 `(3+4)/2 = 3.5`。
- 奇數 13 套、偶數 11 套；差只有 2 套，不能支持引擎增加奇數權重。
- 這是單一品牌在特定日期的在售快照，不是銷量、全市場占比，也不是歷史沙龍統計。

## 3. 第 53 條：實體牆與本產品的結構差異

| 實體掛畫 | 本產品 |
| --- | --- |
| 固定牆高、地面與平均視線可量測 | 手機縱向滾動，沒有固定視高 |
| 左右牆界與家具建立完整外輪廓 | 沒有穩定左右牆界，內容可延伸出視口 |
| 觀者可退後同時看完整牆 | 一個視口通常只容兩三行 |
| 空間可同時被掃視，閱讀順序可往返 | 由上而下的條目時序是產品憲法，重排會改變敘事 |
| 釘、D-ring、承重、牆材與水平誤差是物理條件 | 卡片是可重排的數位矩形，沒有掛點或承重 |
| 外輪廓可相對整面牆居中 | 滾動帶只能建立「當前 2–3 行的局部輪廓」 |

因此轉譯的守則是：**保留關係，不照抄絕對尺寸；保留行內秩序，不破壞由上而下的資料順序。**

## 4. 逐條轉譯判定

| 原則 | 判定 | 產品轉譯／理由 |
| --- | --- | --- |
| M01 | **不可轉移** | 57–60 in 依賴地面與固定眼高；手機沒有同構參照。這只作「共同基準」的歷史來源，不落地成 y 常數。 |
| M02 | **需轉譯** | 把「整個羣組當一件」改成「每行／每個模板實例當一個節奏單元」，行高由該行最大卡決定。 |
| M03 | **需轉譯** | 共同水平中線改為**行內卡片幾何中心線**。本批 A/B：現行頂齊＋錯位 vs 研究中線齊。 |
| M04 | **直接適用** | 同一行先定 gap，再解出各卡 x；不得每個縫獨立隨機到看似量測錯誤。 |
| M05 | **需轉譯** | 只取「相關件更緊、不同羣組可稍鬆」的分帶概念；2–16 in 絕對值不進手機。 |
| M06 | **直接適用** | 研究／QA 先渲染 14、30、50，再人工裁決；對應紙模板先行，不是 runtime 行為。 |
| M07 | **需轉譯** | 頂線齊可保留為規整序列的候選；底線齊因向上回填、削弱自上而下節奏，不列預設，只作特殊模板提案。 |
| M08 | **直接適用（符合性對賬）** | 對應「精選件入大格」。不重造選件算法、不更換模板成員；樣張以 `M08 ✓` 標示既有大格。 |
| M09 | **直接適用但不可重排** | 只在同一模板內把大格與小格分散，不得跨條目改順序追求左右平衡。 |
| M10 | **不可硬轉移** | 沒有左右牆界，強制全牆矩形會製造補洞、改序或新增模板。最多把當前 2–3 行的局部包絡作 QA 指標。 |
| S01 | **需轉譯** | floor-to-ceiling 改為連續滾動密度；避免在每行加入大量留白，但不模擬滿牆高度。 |
| S02 | **直接適用（與 M08 合併）** | 大件帶小件已由「精選件入大格」承擔，不新增第二套錨點制度。 |
| S03 | **不可轉移** | 歷史題材等級不等於產品精選／時間排序，移植會引入不合理的內容階序。 |
| S04 | **直接適用** | 密掛依然要固定節奏；研究版固定 10 px，取消逐縫 ±35% 抖動。 |
| S05 | **需轉譯** | 只利用既有七模板中的大／小格穿插；沒有史料比例，不改模板權重。 |
| H01 | **需轉譯** | 2 in／5–8 cm 轉成密度感，而不是像素等比例；10 px／176 px = 5.68% 作產品基準。 |
| H02 | **不可作硬偏置** | 產品條目數由資料決定；24 套快照奇偶只差 2，不足以增加奇數模板權重。 |
| H03 | **直接適用於 QA** | 六張 A/B 牆就是數位 1:1 模板預演；不進 production runtime。 |
| H04 | **不可轉作權重** | 單一商家在售組合不等於使用率，更不是沙龍歷史分佈。只存檔，不訓練權重。 |
| X01 | **需轉譯** | 實體共識是齊平而非可見誤差；研究候選設 0 px，若人工要手工感，下一輪只測 0–2 px。 |

## 5. Workspace 符合性盤點與限制

這個 workspace 沒有可定位的「gallery wall 七模板引擎」：

- `PosterTitleLayout.allCases` 是封面內部的 **8 種文字版型**，不是牆面七模板。
- `PosterPreviewRenderer` 的 QA 牆是 10 欄固定網格，卡寬 176 pt、欄距 10 pt、列距 12 pt。
- workspace 中的 `0.35` 出現在 production-context 預覽的 `scaleEffect(0.35)`，不是 gap jitter。
- 找不到「精選件入大格」的資料欄位或牆面佈局實作。

因此六張樣張的 T1–T7 是**依本批 brief 重建的研究 fixture**：模板成員在 current/research 兩側完全相同，且只比較三個明示旋鈕（對齊、gap jitter、縱向錯位）。它不能冒充缺失的生產引擎截圖；若真正七模板在另一個 workspace，應把同一套 A/B 參數重跑一次再裁決。

## 6. 第 54 條：實體間隙換算

正規化必須同時有 gap 與參考框寬。來源若沒給典型框寬，只能做條件式換算，不能聲稱為來源原值。

| 來源規則 | 正規化假設 | 卡寬比 | 若套到 176 px | 判定 |
| --- | --- | ---: | ---: | --- |
| Room & Board 約 2 in | 假設 16 in 寬框 | 12.5% | 22 px | 手機過鬆，只取「固定小間隙」 |
| TAG grouped minimum 3 in | 來源同頁以 16 in 中型件作尺度例 | 18.75% | 33 px | 不直接搬 |
| TAG 16 in 中型件配 4 in | 來源完整數值 | 25% | 44 px | 不直接搬 |
| TMA salon 2–6 in | 以 16 in 作比較基準 | 12.5–37.5% | 22–66 px | 只作鬆緊分帶 |
| WallCraft 5–8 cm | 假設常見 30 cm 寬框 | 16.7–26.7% | 29–47 px | 商業指南；不直接搬 |
| 現行 QA 基準 10 px | workspace 卡寬 176 px | **5.68%** | **10 px** | 數位密度合適，建議保留 |

實體比例明顯大於數位基準，但手機一次只見 2–3 行、無退視距離；把 22–66 px 搬進去會讓條帶斷裂。建議把 5.68% 視為「數位轉譯後的等效密度」，而不是聲稱它等於 2–3 in。

## 7. 建議常數表（提案，不進生產）

| 旋鈕 | 現行／brief 值 | 研究建議 | 理由與狀態 |
| --- | --- | --- | --- |
| `gapBasePx` | 10 px | **10 px 保留** | 以 176 px QA 卡寬計 5.68%；六張修訂樣張皆用此值 |
| `gapRatio` | 未常數化 | **0.057 × cardWidth**，建議 clamp 8–12 px | 尺寸改變時比固定像素穩；尚未用真實手機寬度驗證 |
| `gapJitterAmplitude` | 候選 0.35 | **0.00 作研究首選；最多另測 0.15** | 0.35 會得 6.5–13.5 px，違反 M04／S04 的一致性；0.15 對應 8.5–11.5 px |
| `rowAlignment` | top | **`centerline` 與 `top` 並列人工裁決** | M03 支持中線；產品時序可能支持頂線，文獻無法代裁 |
| `verticalOffsetPx` | 0–10 px | **0 px 研究版；若保留手工感，測 0–2 px** | 0–10 是卡寬 0–5.68%、對 189 px 高卡是 0–5.29%，已是可見風格而非公差 |
| `anchorToLargeSlot` | 預期已存在 | **true，不變** | M08／S02 的符合性對賬；不重造 |
| `rectangularEnvelope` | 未知 | **false（全牆）／QA-only（2–3 行）** | 沒有左右牆界；不得為補矩形改序或加模板 |
| `oddGroupBias` | 未知 | **0／不新增** | H04 奇數 54.2% 不構成強證據 |
| `templateWeights` | 未在此 workspace 找到 | **不變，留人工調參** | 沒有可考的歷史沙龍分佈；家居商家快照不可替代 |

### 行內對齊裁決建議

- 若優先目標是「不同長寬比在同一行形成掛畫感」，選 **中線齊**。
- 若優先目標是「由上而下掃讀、每行起點立即可預測」，保留 **頂齊**，但應先把 0–10 px 降到 0–2 px。
- 本批樣張故意同序、同模板、同卡尺寸，讓人工只判斷上述差異；不把顏色、裁切、模板權重混入。

## 8. 第 55 條：對照樣張清單

六張圖均：

- 左：`CURRENT · TOP ALIGN + 0–10 PX OFFSET`，10 px gap 並套 `±0.35` 候選。
- 右：`RESEARCH · ROW CENTERLINE + LEVEL`，固定 10 px gap、0 px offset。
- T1–T7 成員與條目順序完全相同；沒有新增模板。
- `M08 ✓` 標示大格錨點符合性；每行差異標 `M03 · M04/S04 · X01`。
- 色卡直接裁自已凍結的 `v2-layered-a-color-50-wall.png`；灰階只去色卡片，畫布仍是 `#FAF9F5`。

| 條目數 | 彩色 | 灰階 | 尺寸 |
| ---: | --- | --- | --- |
| 14 | `Artifacts/SeventhBatchHangingResearch/hanging-ab-14-color.png` | `hanging-ab-14-grayscale.png` | 1800 × 2002 |
| 30 | `Artifacts/SeventhBatchHangingResearch/hanging-ab-30-color.png` | `hanging-ab-30-grayscale.png` | 1800 × 4153 |
| 50 | `Artifacts/SeventhBatchHangingResearch/hanging-ab-50-color.png` | `hanging-ab-50-grayscale.png` | 1800 × 7120 |

重現工具：`Analysis/SeventhBatch/generate_hanging_samples.swift`。它只讀既有 v2 artifact 並輸出研究樣張，不 import、編輯或覆寫任何 production source。

## 9. 第 56 條邊界核對

- [x] 未改 `Sources/`、`Tests/`、`Package.swift` 或 v2 palette 常數。
- [x] 未改 0.66–0.75 直幅裁切帶。
- [x] T1–T7 current/research 成員一致；沒有新增模板。
- [x] 模板權重沒有根據商業快照自動修改。
- [x] 全部新產物位於 `Analysis/` 與 `Artifacts/SeventhBatchHangingResearch/`。
- [x] 中線齊只是待裁候選，沒有進入第八批實作。

## 10. 第 57 條：降級與需人工補充的文獻

本輪網路檢索可完成 52–54 的大部分，但以下資料仍應由人工／圖書館補齊：

1. **John E. Simmons、Toni M. Kiser 編，《Museum Registration Methods》，6th ed.，American Alliance of Museums / Rowman & Littlefield，2020**：需查展覽、handling、mounting 相關章節是否真的給 centerline、spacing 或 tolerance；本輪只核到[出版社書目](https://www.bloomsbury.com/us/museum-registration-methods-9781538113103/)，沒有用付費正文冒充出處。
2. **Maria Piacente 編，《Manual of Museum Exhibitions》，3rd ed.，2022**，以及 Barry Lord、Maria Piacente 的 2nd ed.（2014）：需核 installation／design 章節的定量規則。現有[書目頁](https://books.google.com/books/about/Manual_of_Museum_Exhibitions.html?id=HohUAwAAQBAJ)不足以支撐具體數值。
3. Royal Academy Summer Exhibition 的 Selection and Hanging Committee 檔案、room elevation 或 hanging notes：用來檢查「由中心向外」是否有歷史一手規則，而非現代家居指南回推。
4. Paris Salon 的官方掛圖、livret／hanging plan 及 Lois Marie Fink 等研究：用來量化大／中／小件位置分佈。目前只把 museum 歷史說明列為有出處，不虛構比例。
5. 一份可公開引用的 preparator／registrar 安裝公差表：特別是中心線偏差、相鄰框頂線偏差、level tolerance。未取得前，0–10 px 不得標為「手工公差」。
6. 真正產品七模板引擎所在 workspace／規格：需核對模板名稱、實際卡寬、精選件欄位、gap jitter 公式與權重，替換本批的研究 fixture 後重出同組六張圖。

## 11. 人工裁決單

本批只需要兩個裁決，不應順帶改其他系統：

1. **行內基準**：A 保留頂齊（offset 降到 0–2 px）／B 採中線齊（offset 0 px）。
2. **gap jitter**：A 固定 10 px／B 保留最多 ±0.15；不建議 ±0.35。

模板權重、奇數偏置、外輪廓矩形化與新模板成員：全部維持「不裁／不改」。
