#!/usr/bin/env python3
"""Build contact sheets, a browsable catalog, CSV, and collection statistics."""

from __future__ import annotations

import argparse
import csv
import html
import json
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFont, ImageOps


CATEGORY_ORDER = ["zh", "ja", "ko", "th", "en", "es", "ar", "sv", "no", "zh_en", "ja_en"]


def load_json(path: Path, fallback: Any) -> Any:
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else fallback


def contact_sheets(root: Path, records: list[dict[str, Any]]) -> None:
    sheets = root / "Catalog" / "contact-sheets"
    sheets.mkdir(parents=True, exist_ok=True)
    grouped: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for record in records:
        grouped[record["category"]].append(record)

    cell_width, cell_height = 220, 330
    columns, rows = 5, 5
    font = ImageFont.load_default(size=16)
    small_font = ImageFont.load_default(size=13)
    for category in CATEGORY_ORDER:
        items = grouped.get(category, [])
        for page_index in range(0, len(items), columns * rows):
            page = items[page_index : page_index + columns * rows]
            canvas = Image.new("RGB", (columns * cell_width, rows * cell_height), "#e8e6e1")
            draw = ImageDraw.Draw(canvas)
            for index, record in enumerate(page):
                row, column = divmod(index, columns)
                x, y = column * cell_width, row * cell_height
                image = Image.open(root / record["file"]).convert("RGB")
                thumbnail = ImageOps.contain(image, (cell_width - 18, cell_height - 54))
                paste_x = x + (cell_width - thumbnail.width) // 2
                paste_y = y + 8
                canvas.paste(thumbnail, (paste_x, paste_y))
                label_y = y + cell_height - 41
                draw.text((x + 9, label_y), record["id"], fill="#151515", font=font)
                analysis = record.get("analysis", {})
                details = " · ".join(
                    item for item in [
                        analysis.get("title_orientation"),
                        analysis.get("title_length_bucket"),
                        analysis.get("title_alignment"),
                    ] if item and item != "unrecognized"
                )
                draw.text((x + 9, label_y + 19), details[:31], fill="#4a4a4a", font=small_font)
            number = page_index // (columns * rows) + 1
            canvas.save(sheets / f"{category}_{number}.jpg", "JPEG", quality=90, optimize=True)


def build_html(root: Path, records: list[dict[str, Any]], labels: dict[str, str]) -> None:
    grouped: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for record in records:
        grouped[record["category"]].append(record)
    sections: list[str] = []
    for category in CATEGORY_ORDER:
        cards: list[str] = []
        for record in grouped.get(category, []):
            analysis = record.get("analysis", {})
            tags = " ".join(
                f"<span>{html.escape(str(value))}</span>"
                for value in [
                    analysis.get("title_orientation", "not analyzed"),
                    analysis.get("title_length_bucket", ""),
                    analysis.get("title_alignment", ""),
                    record.get("image_orientation", ""),
                ]
                if value
            )
            local_path = "../" + record["file"]
            cards.append(
                f"""
                <article>
                  <a class="image" href="{html.escape(local_path)}"><img loading="lazy" src="{html.escape(local_path)}" alt="{html.escape(record['id'])}"></a>
                  <div class="body">
                    <strong>{html.escape(record['id'])}</strong>
                    <div class="tags">{tags}</div>
                    <p>{html.escape(analysis.get('title_text') or record.get('result_title', ''))}</p>
                    <a href="{html.escape(record['source_page'])}">原始頁面 ↗</a>
                  </div>
                </article>
                """
            )
        sections.append(
            f"<section id='{category}'><h2>{html.escape(labels.get(category, category))} <small>{len(cards)}</small></h2>"
            f"<div class='grid'>{''.join(cards)}</div></section>"
        )
    document = f"""<!doctype html>
<html lang="zh-Hant"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>藝術展覽海報字體排版研究集</title>
<style>
:root {{ color-scheme: light; font-family: -apple-system, BlinkMacSystemFont, "Noto Sans TC", sans-serif; color:#171714; background:#f1f0eb }}
body {{ margin:0; }} header {{ padding:48px clamp(20px,6vw,96px); background:#171714; color:#fff }}
h1 {{ max-width:900px; font-size:clamp(36px,7vw,84px); line-height:.94; margin:0 0 24px }}
header p {{ max-width:760px; line-height:1.55; color:#d7d3ca }} nav {{ display:flex; gap:8px; flex-wrap:wrap; margin-top:28px }}
nav a,.tags span {{ border:1px solid currentColor; border-radius:999px; padding:4px 9px; text-decoration:none; font-size:12px }}
main {{ padding:32px clamp(14px,4vw,64px) 96px }} section {{ scroll-margin-top:20px; margin-top:64px }}
h2 {{ font-size:32px; border-bottom:2px solid; padding-bottom:10px }} h2 small {{ font-weight:400; opacity:.5 }}
.grid {{ display:grid; grid-template-columns:repeat(auto-fill,minmax(190px,1fr)); gap:18px }} article {{ background:#fff; box-shadow:0 1px 8px #0001 }}
.image {{ display:grid; height:300px; place-items:center; background:#dedcd5 }} img {{ max-width:100%; max-height:100%; object-fit:contain }}
.body {{ padding:12px }} .body p {{ height:2.7em; overflow:hidden; font-size:13px; line-height:1.35 }} .body>a {{ font-size:13px; color:#1749a3 }}
.tags {{ display:flex; gap:4px; flex-wrap:wrap; margin-top:8px }} .tags span {{ font-size:10px; padding:2px 6px; color:#555 }}
</style></head><body><header><h1>藝術展覽海報<br>字體排版研究集</h1>
<p>11 組語言／混排樣本。每張圖保留來源連結；圖片僅供內部排版研究，著作權與再利用條款依各原始來源。</p>
<nav>{''.join(f'<a href="#{key}">{html.escape(labels.get(key,key))}</a>' for key in CATEGORY_ORDER)}</nav></header>
<main>{''.join(sections)}</main></body></html>"""
    catalog = root / "Catalog"
    catalog.mkdir(parents=True, exist_ok=True)
    (catalog / "index.html").write_text(document, encoding="utf-8")


def write_csv(root: Path, records: list[dict[str, Any]]) -> None:
    fields = [
        "id", "category", "language_label", "file", "result_title", "source_page", "image_url",
        "source_domain", "width", "height", "image_orientation", "title_text", "title_characters",
        "title_words", "title_length_bucket", "title_orientation", "title_alignment", "text_coverage",
        "horizontal_line_count", "vertical_line_count", "rights",
    ]
    with (root / "Data" / "posters.csv").open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, extrasaction="ignore")
        writer.writeheader()
        for record in records:
            flattened = record | record.get("analysis", {})
            writer.writerow(flattened)


def statistics(records: list[dict[str, Any]]) -> dict[str, Any]:
    output: dict[str, Any] = {"total": len(records), "categories": {}}
    for category in CATEGORY_ORDER:
        items = [record for record in records if record["category"] == category]
        output["categories"][category] = {
            "count": len(items),
            "image_orientation": dict(Counter(item.get("image_orientation") for item in items)),
            "title_orientation": dict(Counter(item.get("analysis", {}).get("title_orientation") for item in items)),
            "title_alignment": dict(Counter(item.get("analysis", {}).get("title_alignment") for item in items)),
            "title_length_bucket": dict(Counter(item.get("analysis", {}).get("title_length_bucket") for item in items)),
            "unrecognized": sum(not item.get("analysis", {}).get("title_text") for item in items),
            "top_source_domains": Counter(item.get("source_domain") for item in items).most_common(8),
        }
    return output


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    arguments = parser.parse_args()
    root = arguments.root.resolve()
    poster_records: list[dict[str, Any]] = load_json(root / "Data" / "posters.json", [])
    analyses: list[dict[str, Any]] = load_json(root / "Data" / "ocr_layout.json", [])
    by_id = {item["id"]: item for item in analyses}
    records = [record | {"analysis": by_id.get(record["id"], {})} for record in poster_records]
    manifest = load_json(root / "Data" / "manifest.json", {"categories": {}})
    labels = {key: value.get("label", key) for key, value in manifest.get("categories", {}).items()}
    for category in CATEGORY_ORDER:
        category_records = [record for record in poster_records if record["category"] == category]
        details = manifest.setdefault("categories", {}).setdefault(category, {})
        details["label"] = labels.get(category, category)
        details["count"] = len(category_records)
        details["queries"] = list(dict.fromkeys(record["query"] for record in category_records))
    manifest["total"] = len(poster_records)
    manifest["finalized_at"] = datetime.now(timezone.utc).isoformat()
    manifest["validation"] = {
        "native_script_audit": "Data/native_curation_audit.json",
        "mixed_script_audit": "Data/mixed_curation_audit.json",
        "ocr_layout": "Data/ocr_layout.json",
    }
    (root / "Data" / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    (root / "Data" / "posters_enriched.json").write_text(
        json.dumps(records, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (root / "Data" / "statistics.json").write_text(
        json.dumps(statistics(records), ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    write_csv(root, records)
    contact_sheets(root, records)
    build_html(root, records, labels)
    print(f"catalog built for {len(records)} posters")


if __name__ == "__main__":
    main()
