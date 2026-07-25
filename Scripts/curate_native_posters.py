#!/usr/bin/env python3
"""OCR-rank native-script groups so the image itself contains the requested language."""

from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path
from typing import Any


CATEGORIES = ("zh", "ja", "ko", "th", "ar")
CATEGORY_ORDER = ["zh", "ja", "ko", "th", "en", "es", "ar", "sv", "no", "zh_en", "ja_en"]
KEYWORDS = {
    "zh": ["展", "藝術", "艺术", "美術", "美术", "館", "馆", "個展", "个展"],
    "ja": ["展", "美術", "芸術", "アート", "企画", "作品"],
    "ko": ["전시", "미술", "예술", "개인전", "작가", "작품"],
    "th": ["นิทรรศการ", "ศิลปะ", "ศิลปิน", "ผลงาน", "หอศิลป์"],
    "ar": ["معرض", "الفن", "فنون", "فني", "الفني", "تشكيلي", "متحف", "الخط"],
}


def script_counts(value: str) -> dict[str, int]:
    counts = {"han": 0, "kana": 0, "hangul": 0, "thai": 0, "arabic": 0, "latin": 0}
    for character in value:
        code = ord(character)
        if 0x3400 <= code <= 0x4DBF or 0x4E00 <= code <= 0x9FFF or 0xF900 <= code <= 0xFAFF:
            counts["han"] += 1
        elif 0x3040 <= code <= 0x30FF or 0x31F0 <= code <= 0x31FF:
            counts["kana"] += 1
        elif 0xAC00 <= code <= 0xD7AF or 0x1100 <= code <= 0x11FF:
            counts["hangul"] += 1
        elif 0x0E00 <= code <= 0x0E7F:
            counts["thai"] += 1
        elif 0x0600 <= code <= 0x06FF or 0x0750 <= code <= 0x077F or 0x08A0 <= code <= 0x08FF:
            counts["arabic"] += 1
        elif 0x0041 <= code <= 0x005A or 0x0061 <= code <= 0x007A:
            counts["latin"] += 1
    return counts


def native_count(category: str, counts: dict[str, int]) -> int:
    if category == "zh":
        return counts["han"]
    if category == "ja":
        return counts["kana"] + counts["han"]
    return counts[{"ko": "hangul", "th": "thai", "ar": "arabic"}[category]]


def is_confirmed(category: str, counts: dict[str, int]) -> bool:
    if category == "ja":
        return counts["kana"] >= 1 and native_count(category, counts) >= 4
    return native_count(category, counts) >= 4


def load(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("temporary_root", type=Path)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--count", type=int, default=50)
    parser.add_argument("--categories", nargs="*", choices=CATEGORIES, default=list(CATEGORIES))
    arguments = parser.parse_args()
    temporary_root = arguments.temporary_root.resolve()
    root = arguments.root.resolve()

    candidates: list[dict[str, Any]] = load(temporary_root / "Data" / "posters.json")
    analyses = {item["id"]: item for item in load(temporary_root / "Data" / "ocr_layout.json")}
    audit: dict[str, Any] = {}
    replacements: list[dict[str, Any]] = []

    selected_categories = tuple(arguments.categories)
    for category in selected_categories:
        ranked: list[
            tuple[bool, bool, bool, bool, bool, float, dict[str, Any], dict[str, Any], dict[str, int], int]
        ] = []
        for record in candidates:
            if record["category"] != category:
                continue
            analysis = analyses.get(record["id"], {})
            text = " ".join(line.get("text", "") for line in analysis.get("lines", []))
            counts = script_counts(text)
            keyword_hits = sum(text.count(keyword) for keyword in KEYWORDS[category])
            confirmed = is_confirmed(category, counts)
            strict_relevance = confirmed
            if category == "ar":
                source_text = record.get("result_title", "")
                strict_relevance = confirmed and "معرض" in source_text and any(
                    keyword in source_text
                    for keyword in ["الفن", "فنون", "فني", "الفني", "تشكيلي", "متحف", "الخط", "لوحات"]
                )
            poster_like = confirmed and len(analysis.get("lines", [])) >= 3 \
                and float(analysis.get("text_coverage", 0)) >= 0.01
            blocked_source_terms = [
                "خصومات", "مدرس", "رمضان", "فيلم", "المخدرات", "تسويقي", "دعوه",
                "دورة تدريبية", "الكتاب", "book fair", "science poster", "زيوت", "كفالة",
                "تهنئة", "التسجيل", "wedding", "مهرجان المسرح",
            ]
            source_allowed = category != "ar" or not any(
                term.casefold() in record.get("result_title", "").casefold()
                for term in blocked_source_terms
            )
            eligible_poster = poster_like and source_allowed
            relevant_poster = eligible_poster and (strict_relevance or keyword_hits > 0)
            score = (
                min(native_count(category, counts), 100) * 0.45
                + min(keyword_hits, 6) * (11 if category in {"th", "ar"} else 5)
                + min(len(analysis.get("lines", [])), 16) * 0.55
                + (5 if record.get("image_orientation") == "portrait" else 0)
                + min(float(analysis.get("text_coverage", 0)), 0.24) * 20
                - record.get("result_rank", 50) * 0.01
            )
            ranked.append(
                (
                    relevant_poster, eligible_poster, poster_like, strict_relevance, confirmed,
                    score, record, analysis, counts, keyword_hits,
                )
            )
        ranked.sort(key=lambda item: (item[0], item[1], item[2], item[3], item[4], item[5]), reverse=True)
        selected = ranked[: arguments.count]
        relevant_poster_count = sum(item[0] for item in selected)
        eligible_poster_count = sum(item[1] for item in selected)
        poster_like_count = sum(item[2] for item in selected)
        strict_count = sum(item[3] for item in selected)
        confirmed_count = sum(item[4] for item in selected)
        audit[category] = {
            "selected": len(selected),
            "ocr_confirmed_native_script": confirmed_count,
            "fallback_count": len(selected) - confirmed_count,
            "strict_exhibition_art_relevance": strict_count,
            "poster_like_text_density": poster_like_count,
            "eligible_poster": eligible_poster_count,
            "relevant_poster": relevant_poster_count,
            "with_exhibition_keyword_in_image": sum(item[9] > 0 for item in selected),
            "items": [],
        }
        for index, (
            relevant_poster,
            eligible_poster,
            poster_like,
            strict_relevance,
            confirmed,
            score,
            record,
            analysis,
            counts,
            keyword_hits,
        ) in enumerate(selected, start=1):
            filename = f"{category}_{index:03d}.jpg"
            shutil.copy2(temporary_root / record["file"], root / "Posters" / category / filename)
            updated = record | {
                "id": filename.removesuffix(".jpg"),
                "file": f"Posters/{category}/{filename}",
                "curation": "OCR-ranked native-script replacement",
                "native_script_confirmed": confirmed,
            }
            replacements.append(updated)
            audit[category]["items"].append(
                {
                    "id": updated["id"],
                    "confirmed": confirmed,
                    "strict_relevance": strict_relevance,
                    "poster_like": poster_like,
                    "eligible_poster": eligible_poster,
                    "relevant_poster": relevant_poster,
                    "score": round(score, 3),
                    "keyword_hits": keyword_hits,
                    "script_counts": counts,
                    "source_id": record["id"],
                    "source_page": record["source_page"],
                }
            )

    existing: list[dict[str, Any]] = load(root / "Data" / "posters.json")
    preserved = [record for record in existing if record["category"] not in set(selected_categories)]
    combined = preserved + replacements
    order = {key: index for index, key in enumerate(CATEGORY_ORDER)}
    combined.sort(key=lambda record: (order[record["category"]], record["id"]))
    (root / "Data" / "posters.json").write_text(
        json.dumps(combined, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    audit_path = root / "Data" / "native_curation_audit.json"
    prior_audit = load(audit_path) if audit_path.exists() else {}
    prior_audit.update(audit)
    audit_path.write_text(
        json.dumps(prior_audit, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    summary = {
        key: {field: value for field, value in details.items() if field != "items"}
        for key, details in audit.items()
    }
    print(json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    main()
