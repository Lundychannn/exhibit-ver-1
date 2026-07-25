#!/usr/bin/env python3
"""Auditable OCR-proxy analysis for the 550-poster bilingual subset.

This script deliberately reports a candidate subset, not ground-truth typography roles.
The catalog has OCR line boxes but no role, font-weight, or letter-spacing labels.
"""

from __future__ import annotations

import argparse
import json
import re
import statistics
from pathlib import Path

CJK = re.compile(r"[\u3040-\u30ff\u3400-\u9fff]")
LATIN = re.compile(r"[A-Za-z]")
MIXED_CATEGORIES = {"zh_en", "ja_en"}
MIN_SECONDARY_CONFIDENCE = 0.5
MAX_VERTICAL_CENTER_DISTANCE = 0.18


def script_counts(value: str) -> tuple[int, int]:
    return len(CJK.findall(value)), len(LATIN.findall(value))


def center_y(line: dict[str, object]) -> float:
    return float(line["y"]) + float(line["height"]) / 2


def is_opposite_script_candidate(line: dict[str, object], wants_latin: bool) -> bool:
    if line.get("orientation") != "horizontal":
        return False
    if float(line.get("confidence", 0)) < MIN_SECONDARY_CONFIDENCE:
        return False
    cjk_count, latin_count = script_counts(str(line.get("text", "")))
    if wants_latin:
        return latin_count >= 5 and cjk_count == 0
    return cjk_count >= 2 and latin_count == 0


def percentile(values: list[float], fraction: float) -> float:
    ordered = sorted(values)
    position = (len(ordered) - 1) * fraction
    lower = int(position)
    upper = min(lower + 1, len(ordered) - 1)
    weight = position - lower
    return ordered[lower] * (1 - weight) + ordered[upper] * weight


def analyze(records: list[dict[str, object]]) -> dict[str, object]:
    mixed = [record for record in records if record.get("category") in MIXED_CATEGORIES]
    candidates: list[dict[str, object]] = []
    exclusions = {
        "no_exact_horizontal_title_line": 0,
        "ambiguous_primary_script": 0,
        "no_nearby_high_confidence_opposite_script_line": 0,
    }

    for record in mixed:
        analysis = record.get("analysis", {})
        if not isinstance(analysis, dict):
            exclusions["no_exact_horizontal_title_line"] += 1
            continue
        title = str(analysis.get("title_text", ""))
        lines = analysis.get("lines", [])
        if not isinstance(lines, list):
            exclusions["no_exact_horizontal_title_line"] += 1
            continue
        primary_matches = [
            line
            for line in lines
            if isinstance(line, dict)
            and line.get("orientation") == "horizontal"
            and line.get("text") == title
        ]
        if not primary_matches:
            exclusions["no_exact_horizontal_title_line"] += 1
            continue
        primary = max(primary_matches, key=lambda line: float(line["height"]))
        primary_cjk, primary_latin = script_counts(title)
        if primary_cjk == primary_latin:
            exclusions["ambiguous_primary_script"] += 1
            continue
        wants_latin = primary_cjk > primary_latin
        nearby: list[tuple[float, dict[str, object]]] = []
        for line in lines:
            if not isinstance(line, dict) or not is_opposite_script_candidate(line, wants_latin):
                continue
            distance = abs(center_y(line) - center_y(primary))
            if distance <= MAX_VERTICAL_CENTER_DISTANCE:
                nearby.append((distance, line))
        if not nearby:
            exclusions["no_nearby_high_confidence_opposite_script_line"] += 1
            continue
        distance, secondary = min(
            nearby,
            key=lambda pair: (pair[0], -float(pair[1]["height"])),
        )
        ratio = float(secondary["height"]) / float(primary["height"])
        secondary_text = str(secondary["text"])
        candidates.append(
            {
                "id": record.get("id"),
                "category": record.get("category"),
                "primary_text": title,
                "secondary_text": secondary_text,
                "secondary_script": "latin" if wants_latin else "cjk",
                "line_height_ratio": ratio,
                "vertical_center_distance": distance,
                "latin_all_caps": (
                    secondary_text.upper() == secondary_text if wants_latin else None
                ),
            }
        )

    ratios = [float(candidate["line_height_ratio"]) for candidate in candidates]
    latin = [candidate for candidate in candidates if candidate["secondary_script"] == "latin"]
    caps = [candidate for candidate in latin if candidate["latin_all_caps"] is True]
    return {
        "catalog_count": len(records),
        "declared_mixed_subset_count": len(mixed),
        "declared_mixed_categories": {
            category: sum(record.get("category") == category for record in mixed)
            for category in sorted(MIXED_CATEGORIES)
        },
        "method": {
            "primary": "analysis.title_text exact horizontal OCR line",
            "secondary": "nearest opposite-script horizontal OCR line",
            "minimum_secondary_confidence": MIN_SECONDARY_CONFIDENCE,
            "maximum_vertical_center_distance": MAX_VERTICAL_CENTER_DISTANCE,
            "minimum_glyphs": {"latin_letters": 5, "cjk_glyphs": 2},
        },
        "candidate_count": len(candidates),
        "exclusions": exclusions,
        "line_height_ratio": {
            "q1": percentile(ratios, 0.25),
            "median": statistics.median(ratios),
            "q3": percentile(ratios, 0.75),
            "secondary_smaller_count": sum(ratio < 1 for ratio in ratios),
            "secondary_at_most_0_75_count": sum(ratio <= 0.75 for ratio in ratios),
        },
        "latin_secondary": {
            "count": len(latin),
            "all_caps_count": len(caps),
        },
        "unavailable_from_catalog": ["font_weight", "letter_spacing", "semantic_role_labels"],
        "candidates": candidates,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "catalog",
        nargs="?",
        type=Path,
        default=Path("Data/posters_enriched.json"),
    )
    parser.add_argument("--summary-only", action="store_true")
    arguments = parser.parse_args()
    records = json.loads(arguments.catalog.read_text(encoding="utf-8"))
    result = analyze(records)
    if arguments.summary_only:
        result.pop("candidates")
    print(json.dumps(result, ensure_ascii=False, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
