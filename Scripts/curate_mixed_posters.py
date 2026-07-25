#!/usr/bin/env python3
"""Replace mixed-script groups with OCR-confirmed Chinese/English and Japanese/English posters."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
from pathlib import Path
from typing import Any


def script_counts(value: str) -> dict[str, int]:
    counts = {"han": 0, "kana": 0, "latin": 0}
    for character in value:
        code = ord(character)
        if 0x3400 <= code <= 0x4DBF or 0x4E00 <= code <= 0x9FFF or 0xF900 <= code <= 0xFAFF:
            counts["han"] += 1
        elif 0x3040 <= code <= 0x30FF or 0x31F0 <= code <= 0x31FF:
            counts["kana"] += 1
        elif 0x0041 <= code <= 0x005A or 0x0061 <= code <= 0x007A:
            counts["latin"] += 1
    return counts


def load(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("temporary_root", type=Path)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--count", type=int, default=50)
    arguments = parser.parse_args()
    temporary_root = arguments.temporary_root.resolve()
    root = arguments.root.resolve()

    candidates: list[dict[str, Any]] = load(temporary_root / "Data" / "posters.json")
    analyses = {item["id"]: item for item in load(temporary_root / "Data" / "ocr_layout.json")}
    existing: list[dict[str, Any]] = load(root / "Data" / "posters.json")
    preserved = [record for record in existing if record["category"] not in {"zh_en", "ja_en"}]
    used_hashes = {
        hashlib.sha256((root / record["file"]).read_bytes()).hexdigest()
        for record in preserved
    }
    audit: dict[str, Any] = {}
    replacements: list[dict[str, Any]] = []

    for category in ("zh_en", "ja_en"):
        ranked: list[tuple[bool, float, str, dict[str, Any], dict[str, Any]]] = []
        for record in candidates:
            if record["category"] != category:
                continue
            analysis = analyses.get(record["id"], {})
            text = " ".join(line.get("text", "") for line in analysis.get("lines", []))
            counts = script_counts(text)
            required_native = counts["han"] >= 4 if category == "zh_en" else counts["kana"] >= 2
            confirmed = required_native and counts["latin"] >= 4
            score = (
                min(counts["latin"], 40) * 0.8
                + min(counts["han"], 40)
                + min(counts["kana"], 24) * 2.0
                + min(len(analysis.get("lines", [])), 14) * 0.6
                + (4 if record.get("image_orientation") == "portrait" else 0)
                - record.get("result_rank", 50) * 0.015
            )
            digest = hashlib.sha256((temporary_root / record["file"]).read_bytes()).hexdigest()
            ranked.append((confirmed, score, digest, record, analysis))
        ranked.sort(key=lambda item: (item[0], item[1]), reverse=True)
        selected = []
        for item in ranked:
            digest = item[2]
            if digest in used_hashes:
                continue
            used_hashes.add(digest)
            selected.append(item)
            if len(selected) == arguments.count:
                break
        if len(selected) != arguments.count:
            raise RuntimeError(f"Only {len(selected)} unique candidates available for {category}")
        confirmed_count = sum(item[0] for item in selected)
        audit[category] = {
            "selected": len(selected),
            "ocr_confirmed_both_scripts": confirmed_count,
            "fallback_count": len(selected) - confirmed_count,
            "items": [],
        }
        for index, (confirmed, score, digest, record, analysis) in enumerate(selected, start=1):
            filename = f"{category}_{index:03d}.jpg"
            source = temporary_root / record["file"]
            destination = root / "Posters" / category / filename
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, destination)
            updated = record | {
                "id": filename.removesuffix(".jpg"),
                "file": f"Posters/{category}/{filename}",
                "curation": "OCR-ranked mixed-script replacement",
                "mixed_script_confirmed": confirmed,
            }
            replacements.append(updated)
            text = " ".join(line.get("text", "") for line in analysis.get("lines", []))
            audit[category]["items"].append(
                {
                    "id": updated["id"],
                    "confirmed": confirmed,
                    "score": round(score, 3),
                    "script_counts": script_counts(text),
                    "source_id": record["id"],
                    "source_page": record["source_page"],
                    "sha256": digest,
                }
            )

    combined = preserved + replacements
    category_order = {key: index for index, key in enumerate(
        ["zh", "ja", "ko", "th", "en", "es", "ar", "sv", "no", "zh_en", "ja_en"]
    )}
    combined.sort(key=lambda record: (category_order[record["category"]], record["id"]))
    (root / "Data" / "posters.json").write_text(
        json.dumps(combined, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (root / "Data" / "mixed_curation_audit.json").write_text(
        json.dumps(audit, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(json.dumps({key: {k: v for k, v in value.items() if k != "items"} for key, value in audit.items()}))


if __name__ == "__main__":
    main()
