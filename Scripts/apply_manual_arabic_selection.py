#!/usr/bin/env python3
"""Apply the visually reviewed Arabic subset from search and verified-source pools."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
from pathlib import Path
from urllib.parse import urlparse

from PIL import Image


SEARCH_SELECTED = [
    3, 4, 5, 6, 7, 9, 10, 11, 12, 14, 17, 19, 23, 27, 29, 30, 32, 33, 34,
    36, 38, 44, 49, 50, 54, 60, 78, 82, 87, 89, 90, 92, 97, 100, 101, 105,
    108, 112,
]

VERIFIED_SELECTED = [
    1, 2, 5, 8, 18, 22, 24, 30, 32, 35, 36, 40,
]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("candidate_root", type=Path)
    parser.add_argument("verified_root", type=Path)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    arguments = parser.parse_args()
    candidate_root = arguments.candidate_root.resolve()
    verified_root = arguments.verified_root.resolve()
    root = arguments.root.resolve()

    candidate_records = {
        record["id"]: record
        for record in json.loads((candidate_root / "Data" / "posters.json").read_text(encoding="utf-8"))
    }
    existing = json.loads((root / "Data" / "posters.json").read_text(encoding="utf-8"))
    verified_records = {
        record["id"]: record
        for record in json.loads((verified_root / "Data" / "posters.json").read_text(encoding="utf-8"))
    }
    selected_records = [
        (candidate_root, candidate_records[f"ar_{number:03d}"], f"search_ar_{number:03d}")
        for number in SEARCH_SELECTED
    ] + [
        (verified_root, verified_records[f"verified_{number:03d}"], f"verified_{number:03d}")
        for number in VERIFIED_SELECTED
    ]

    replacements = []
    audit_items = []
    for index, (source_root, record, source_id) in enumerate(selected_records, start=1):
        filename = f"ar_{index:03d}.jpg"
        source_image = source_root / record["file"]
        destination = root / "Posters" / "ar" / filename
        shutil.copy2(source_image, destination)
        raw = destination.read_bytes()
        with Image.open(destination) as image:
            width, height = image.size
        source_page = record["source_page"]
        replacements.append({
            **record,
            "id": filename.removesuffix(".jpg"),
            "category": "ar",
            "language_label": "العربية",
            "file": f"Posters/ar/{filename}",
            "query": record.get("query", "Manually verified Arabic visual-art exhibition source"),
            "query_index": record.get("query_index", 0),
            "result_rank": record.get("result_rank", 0),
            "result_title": record.get("result_title", record.get("source_label", "Arabic art exhibition")),
            "source_domain": record.get("source_domain", urlparse(source_page).netloc.removeprefix("www.")),
            "width": width,
            "height": height,
            "image_orientation": "portrait" if height / width > 1.15 else "landscape" if width / height > 1.15 else "square",
            "sha256_original": hashlib.sha256(raw).hexdigest(),
            "rights": "Research reference only; copyright and reuse terms remain with the source.",
            "curation": "Manual visual review after Arabic OCR and source-context verification",
            "native_script_confirmed": True,
        })
        audit_items.append(
            {
                "id": filename.removesuffix(".jpg"),
                "source_id": source_id,
                "source_page": record["source_page"],
                "visual_review": "accepted",
            }
        )

    combined = [record for record in existing if record["category"] != "ar"] + replacements
    category_order = {
        key: index for index, key in enumerate(
            ["zh", "ja", "ko", "th", "en", "es", "ar", "sv", "no", "zh_en", "ja_en"]
        )
    }
    combined.sort(key=lambda record: (category_order[record["category"]], record["id"]))
    (root / "Data" / "posters.json").write_text(
        json.dumps(combined, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    audit_path = root / "Data" / "native_curation_audit.json"
    audit = json.loads(audit_path.read_text(encoding="utf-8"))
    audit["ar"] = {
        "selected": len(replacements),
        "ocr_confirmed_native_script": len(replacements),
        "fallback_count": 0,
        "manual_visual_review": len(replacements),
        "scope_note": (
            "Twelve items were recovered from pages whose copy explicitly identifies a visual-art "
            "exhibition. Arabic poster-search scarcity still required a limited adjacent set of "
            "art-fair, book-fair, calligraphy, theatre, typography, and cultural-awareness poster "
            "references; commercial product and service ads were rejected."
        ),
        "items": audit_items,
    }
    audit_path.write_text(json.dumps(audit, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"applied {len(replacements)} Arabic posters")


if __name__ == "__main__":
    main()
