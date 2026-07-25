# Exhibition Poster Layout Research Set

這個工作區包含 550 張以藝術展覽為核心的海報參考圖、逐張來源、中繼資料、OCR 排版分析，以及一個可直接整合的 SwiftUI 自動封面排版元件。

## 內容

| 組別 | 數量 | 目錄 |
| --- | ---: | --- |
| 中文、日文、韓文、泰文、英文、西班牙文、阿拉伯文、瑞典文、挪威文 | 各 50 | `Posters/<language>/` |
| 中英混排、日英混排 | 各 50 | `Posters/zh_en/`、`Posters/ja_en/` |

阿拉伯語組因公開可索引的純藝術展覽海報較少，另以人工來源語境審核補入少量藝術博覽會、書展、書法、劇場、字體與文化倡議海報，用來保存阿拉伯文的實際排版多樣性；範圍與逐張決策記錄在 `Data/native_curation_audit.json`。

- `Catalog/index.html`：可依語種瀏覽全部海報及原始來源。
- `Catalog/contact-sheets/`：每 25 張一頁的視覺檢查表。
- `Data/posters.json`：圖片尺寸、搜尋詞、原始頁面、圖片網址、雜湊與研究用途聲明。
- `Data/posters_enriched.json`、`Data/posters.csv`：合併 OCR 排版標籤後的版本。
- `Data/statistics.json`：各語種的方向、對齊、標題長度與來源統計。
- `Analysis/LayoutRules.md`：從樣本提煉出的排版規則與 SwiftUI 對照。
- `Analysis/PosterSystemFinalSpecification.md`：已凍結的唯一接入規格；常數或行為衝突時以此文件為準。
- `Analysis/TwelfthBatchTypographyResearch.md`：無襯線／襯線雙聲道的隔離研究、授權、glyph bounds、體積與遷移評估；不是 production 規格。
- `Sources/ExhibitionPosterLayout/`：SwiftUI 視圖與純值排版規劃器。
- `Artifacts/TwelfthBatchTypographyResearch/`：第十二批 30 件牆、全成員表、分派對照與量測資料。
- `Artifacts/palette-muted-50-wall.png`：按覆蓋順序排列的 50 格灰調 QA 大牆。
- `Artifacts/palette-muted-50-wall-hue-sorted.png`：按最終色相排序的 50 格 QA 大牆。

## SwiftUI 用法

需求為 iOS 17+ 或 macOS 14+。將 package 加入專案後：

```swift
import ExhibitionPosterLayout
import SwiftUI

let appGold = Color(red: 0.66, green: 0.50, blue: 0.22)

ExhibitionPosterCover(
    title: "未完成的風景",
    secondaryTitle: "Landscapes in Progress",
    eyebrow: "Contemporary Art",
    footer: "18 JUL — 20 SEP 2026",
    language: .chineseEnglish,
    seed: 4,
    palette: .mutedPalette(
        title: "未完成的風景",
        seed: 4,
        accent: appGold
    ),
    aspectRatio: .landscapeFourToThree,
    usesBackgroundGradient: true
)
.frame(maxWidth: 420)
```

也可以使用同名的 view function：

```swift
exhibitionPosterCover(
    title: "The Shape of Time and Other Possible Futures",
    language: .english,
    seed: 8
)
```

`palette` 未傳入時會使用 `PosterPalette.mutedPalette(title:seed:)`；也可用 `PosterPalette(background:titleColor:accent:)` 完整注入 App design token。預設比例是 2:3，呼叫端可改傳 `.landscapeFourToThree`。漸層預設關閉。背景母題、花紋、尺寸與位置也由相同的 `title + seed` 決定，不使用系統亂數。

`.automatic` 可以偵測漢字、假名、韓文、泰文、阿拉伯文與拉丁字母；純漢字會交由 `NLLanguageRecognizer` 區分中日文，辨識失敗才退回中文。顯式傳入的 `language` 永遠具有最高優先。西班牙文、瑞典文與挪威文都使用拉丁字母，若要套用各自的對齊分布，請明確傳入 `.spanish`、`.swedish` 或 `.norwegian`。相同標題與 `seed` 永遠得到相同排版與預設配色。

中文主標使用 package 內嵌的 Source Han Serif TW Bold，並依序退回 Songti TC 與系統字型；日文使用 Hiragino Mincho ProN，無 `.serif` design 推測。字型授權保存在 `Sources/ExhibitionPosterLayout/Resources/Fonts/OFL.txt`。

## 驗證與重建

```sh
swift test
swift run PosterPreviewRenderer Artifacts
```

完整蒐集流程位於 `Scripts/`：搜尋下載、尺寸檢查、感知雜湊去重、Apple Vision OCR、字種驗證、混排驗證、縮圖索引與統計都可分開重跑。搜尋引擎的結果會隨時間改變，因此 `Data/posters.json` 保存了這次實際選入項目的來源，而不是只保存查詢詞。

## 圖片權利

圖片是內部字體與版面研究參考集，不代表已取得再發佈或商業使用授權。每張圖片的著作權與再利用條款仍屬原始創作者／發布者；在任何公開或商業成品使用前，請逐張查看 `source_page` 並取得必要授權。Swift 原始碼與本專案自行產生的分析、索引及預覽不受第三方海報圖片授權狀態影響。
