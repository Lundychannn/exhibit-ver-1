#!/usr/bin/env python3
"""Collect a reproducible, source-linked exhibition-poster reference set.

The files are for typography research. Their original rights remain with the
linked creators and publishers; every record keeps both the image URL and the
page on which it was found.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import html
import io
import json
import re
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable

from PIL import Image, ImageOps, UnidentifiedImageError


USER_AGENT = (
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124 Safari/537.36"
)

TARGETS: dict[str, dict[str, Any]] = {
    "zh": {
        "label": "中文",
        "queries": [
            "艺术展览 海报 设计",
            "当代艺术 个展 海报",
            "美术馆 展览 主视觉 海报",
            "藝術展覽 海報 設計",
            "當代藝術 展覽 主視覺",
            "藝術家 個展 海報",
            "展览海报 竖排 标题",
            "美術展 海報 直排 標題",
        ],
        "keywords": ["艺术", "藝術", "美术", "美術", "展览", "展覽", "个展", "個展", "海报", "海報"],
        "ocr": "zh-Hans",
    },
    "ja": {
        "label": "日本語",
        "queries": [
            "美術展 ポスター デザイン",
            "展覧会 ポスター グラフィック",
            "現代美術 個展 ポスター",
            "美術館 企画展 ポスター",
            "展覧会 縦書き ポスター",
            "アート 展示 ポスター",
            "芸術祭 ポスター デザイン",
        ],
        "keywords": ["美術", "展覧", "展示", "個展", "芸術", "アート", "ポスター"],
        "ocr": "ja-JP",
    },
    "ko": {
        "label": "한국어",
        "queries": [
            "미술 전시 포스터 디자인",
            "현대미술 전시회 포스터",
            "미술관 기획전 포스터",
            "작가 개인전 포스터",
            "예술 전시 포스터 타이포그래피",
            "전시회 세로쓰기 포스터",
            "아트 페어 포스터 디자인",
        ],
        "keywords": ["미술", "전시", "전시회", "미술관", "개인전", "예술", "포스터"],
        "ocr": "ko-KR",
    },
    "th": {
        "label": "ไทย",
        "queries": [
            "โปสเตอร์ นิทรรศการ ศิลปะ",
            "ออกแบบโปสเตอร์ นิทรรศการศิลปะ",
            "โปสเตอร์ นิทรรศการ ศิลปะร่วมสมัย",
            "โปสเตอร์ แสดงผลงาน ศิลปิน",
            "โปสเตอร์ หอศิลป์ นิทรรศการ",
            "โปสเตอร์ เทศกาลศิลปะ typography",
            "art exhibition poster Thai typography",
        ],
        "keywords": ["โปสเตอร์", "นิทรรศการ", "ศิลปะ", "ศิลปิน", "หอศิลป์", "exhibition"],
        "ocr": "th-TH",
    },
    "en": {
        "label": "English",
        "queries": [
            "contemporary art exhibition poster typography",
            "museum art exhibition poster graphic design",
            "artist solo exhibition poster",
            "gallery exhibition poster experimental typography",
            "art exhibition poster long title",
            "art show poster vertical typography",
            "modern art exhibition visual identity poster",
        ],
        "keywords": ["art", "exhibition", "gallery", "museum", "artist", "poster", "show"],
        "ocr": "en-US",
    },
    "es": {
        "label": "Español",
        "queries": [
            "cartel exposición de arte diseño",
            "cartel exposición arte contemporáneo",
            "cartel museo exposición tipografía",
            "cartel muestra individual artista",
            "afiche exposición artística diseño",
            "cartel festival de arte tipografía",
            "cartel exposición título largo",
        ],
        "keywords": ["cartel", "afiche", "exposición", "exposicion", "muestra", "arte", "artística", "artistica"],
        "ocr": "es-ES",
    },
    "ar": {
        "label": "العربية",
        "queries": [
            "site:behance.net معرض فني بوستر عربي",
            "site:behance.net Arabic art exhibition poster typography",
            "site:pinterest.com معرض فني بوستر عربي",
            "site:instagram.com معرض فني افتتاح",
            "site:facebook.com دعوة معرض فني",
            "دعوة معرض فن تشكيلي تصميم بوستر",
            "ملصق افتتاح معرض الفن العربي",
            "بوستر معرض الخط العربي تصميم",
        ],
        "keywords": ["ملصق", "بوستر", "معرض", "فني", "الفن", "فنون", "تشكيلي", "exhibition"],
        "ocr": "ar-SA",
    },
    "sv": {
        "label": "Svenska",
        "queries": [
            "affisch konstutställning design",
            "utställningsaffisch konstmuseum",
            "affisch samtidskonst utställning",
            "konstnär separatutställning affisch",
            "museiutställning affisch typografi",
            "konsthall utställning grafisk affisch",
            "svensk konstutställning poster",
        ],
        "keywords": ["affisch", "utställning", "utstallning", "konst", "konstmuseum", "konsthall", "poster"],
        "ocr": "sv-SE",
    },
    "no": {
        "label": "Norsk",
        "queries": [
            "plakat kunstutstilling design",
            "utstillingsplakat kunstmuseum",
            "plakat samtidskunst utstilling",
            "kunstner separatutstilling plakat",
            "museumsutstilling plakat typografi",
            "kunsthall utstilling grafisk plakat",
            "norsk kunstutstilling poster",
        ],
        "keywords": ["plakat", "utstilling", "kunst", "kunstmuseum", "kunsthall", "poster"],
        "ocr": "nb-NO",
    },
    "zh_en": {
        "label": "中英混排",
        "queries": [
            "展览 海报 中文 English 艺术",
            "當代藝術 展覽 海報 English",
            "美术馆 展览 海报 中文 英文",
            "藝術節 主視覺 海報 中文 English",
            "毕业展 海报 中文 English",
            "台灣 美術館 展覽 主視覺 海報 英文",
            "香港 藝術展 海報 中文 English",
            "藝術家 個展 海報 English 中文",
        ],
        "keywords": ["艺术", "藝術", "展览", "展覽", "美术", "美術", "海报", "海報", "bilingual", "exhibition"],
        "ocr": "zh-Hans,en-US",
    },
    "ja_en": {
        "label": "日英混排",
        "queries": [
            "展覧会 ポスター 英語 日本語 美術館",
            "現代美術 展覧会 poster English 日本",
            "美術館 企画展 ポスター 英文",
            "芸術祭 ポスター English 日本語",
            "卒業制作展 ポスター English 日本語",
            "グラフィック 展覧会 ポスター 日本語 English",
            "Tokyo art exhibition poster Japanese typography",
            "現代美術 個展 ポスター 英文",
        ],
        "keywords": ["美術", "展覧", "展示", "芸術", "ポスター", "bilingual", "exhibition"],
        "ocr": "ja-JP,en-US",
    },
}

BLOCKED_DOMAINS = {
    "alamy.com",
    "dreamstime.com",
    "gettyimages.com",
    "istockphoto.com",
    "shutterstock.com",
    "stock.adobe.com",
}
BLOCKED_TERMS = {
    "porn",
    "nude",
    "sex",
    "xxx",
    "hentai",
    "free download nude",
}


@dataclass(frozen=True)
class Candidate:
    category: str
    query: str
    query_index: int
    rank: int
    title: str
    image_url: str
    source_page: str
    thumbnail_url: str


def request_bytes(url: str, *, referer: str | None = None, timeout: int = 25) -> bytes:
    headers = {"User-Agent": USER_AGENT, "Accept": "*/*"}
    if referer:
        headers["Referer"] = referer
    request = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read()


def duckduckgo_results(query: str, category: str, query_index: int) -> list[Candidate]:
    search_url = "https://duckduckgo.com/?" + urllib.parse.urlencode({"q": query})
    search_html = request_bytes(search_url).decode("utf-8", errors="replace")
    matches = re.findall(r"vqd=[\"']?([\d-]+)", search_html)
    if not matches:
        raise RuntimeError(f"DuckDuckGo did not return a vqd token for {query!r}")
    endpoint = "https://duckduckgo.com/i.js?" + urllib.parse.urlencode(
        {"l": "wt-wt", "o": "json", "q": query, "vqd": matches[0], "f": "size:Large"}
    )
    payload = json.loads(request_bytes(endpoint, referer=search_url).decode("utf-8"))
    output: list[Candidate] = []
    for rank, result in enumerate(payload.get("results", []), start=1):
        image_url = html.unescape(result.get("image", "")).strip()
        source_page = html.unescape(result.get("url", "")).strip()
        if not image_url or not source_page:
            continue
        output.append(
            Candidate(
                category=category,
                query=query,
                query_index=query_index,
                rank=rank,
                title=unicodedata.normalize("NFC", html.unescape(result.get("title", "")).strip()),
                image_url=image_url,
                source_page=source_page,
                thumbnail_url=html.unescape(result.get("thumbnail", "")).strip(),
            )
        )
    return output


def source_domain(url: str) -> str:
    return (urllib.parse.urlparse(url).hostname or "").lower().removeprefix("www.")


def candidate_is_relevant(candidate: Candidate, spec: dict[str, Any]) -> bool:
    searchable = f"{candidate.title} {candidate.source_page}".casefold()
    if any(term in searchable for term in BLOCKED_TERMS):
        return False
    domain = source_domain(candidate.source_page)
    if any(domain == blocked or domain.endswith(f".{blocked}") for blocked in BLOCKED_DOMAINS):
        return False
    return any(keyword.casefold() in searchable for keyword in spec["keywords"])


def dhash(image: Image.Image) -> int:
    gray = ImageOps.grayscale(image).resize((9, 8), Image.Resampling.LANCZOS)
    pixels = list(gray.getdata())
    value = 0
    for row in range(8):
        for column in range(8):
            left = pixels[row * 9 + column]
            right = pixels[row * 9 + column + 1]
            value = (value << 1) | int(left > right)
    return value


def hamming_distance(lhs: int, rhs: int) -> int:
    return (lhs ^ rhs).bit_count()


def decode_candidate(candidate: Candidate) -> tuple[Candidate, Image.Image, bytes] | None:
    try:
        raw = request_bytes(candidate.image_url, referer=candidate.source_page)
        if len(raw) < 18_000:
            return None
        image = Image.open(io.BytesIO(raw))
        image.load()
        image = ImageOps.exif_transpose(image)
        if image.width < 300 or image.height < 300:
            return None
        if image.width * image.height < 240_000:
            return None
        aspect = image.width / image.height
        if not 0.42 <= aspect <= 1.65:
            return None
        return candidate, image, raw
    except (OSError, ValueError, UnidentifiedImageError, urllib.error.URLError):
        return None


def ordered_candidates(category: str, spec: dict[str, Any]) -> list[Candidate]:
    per_query: list[list[Candidate]] = []
    for query_index, query in enumerate(spec["queries"]):
        try:
            results = duckduckgo_results(query, category, query_index)
            per_query.append([item for item in results if candidate_is_relevant(item, spec)])
        except Exception as error:  # The other queries can still fill the target.
            print(f"warning: {category} query failed: {query!r}: {error}")
        time.sleep(0.2)

    # Round-robin avoids letting one query or one visual style dominate.
    output: list[Candidate] = []
    seen_urls: set[str] = set()
    maximum = max((len(items) for items in per_query), default=0)
    for index in range(maximum):
        for items in per_query:
            if index >= len(items):
                continue
            candidate = items[index]
            normalized = candidate.image_url.split("?")[0]
            if normalized in seen_urls:
                continue
            seen_urls.add(normalized)
            output.append(candidate)
    return output


def normalize_for_output(image: Image.Image) -> Image.Image:
    image = image.convert("RGBA")
    canvas = Image.new("RGBA", image.size, "white")
    canvas.alpha_composite(image)
    image = canvas.convert("RGB")
    image.thumbnail((1800, 1800), Image.Resampling.LANCZOS)
    return image


def collect_category(
    root: Path,
    category: str,
    target_count: int,
    global_hashes: list[int],
    global_sha256: set[str],
) -> list[dict[str, Any]]:
    spec = TARGETS[category]
    destination = root / "Posters" / category
    destination.mkdir(parents=True, exist_ok=True)
    candidates = ordered_candidates(category, spec)
    print(f"{category}: {len(candidates)} relevant candidates")

    records: list[dict[str, Any]] = []
    cursor = 0
    batch_size = 18
    while len(records) < target_count and cursor < len(candidates):
        batch = candidates[cursor : cursor + batch_size]
        cursor += batch_size
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
            decoded = list(executor.map(decode_candidate, batch))
        for result in decoded:
            if result is None or len(records) >= target_count:
                continue
            candidate, image, raw = result
            raw_sha256 = hashlib.sha256(raw).hexdigest()
            fingerprint = dhash(image)
            if raw_sha256 in global_sha256:
                continue
            if any(hamming_distance(fingerprint, existing) <= 5 for existing in global_hashes):
                continue

            output = normalize_for_output(image)
            index = len(records) + 1
            filename = f"{category}_{index:03d}.jpg"
            output.save(destination / filename, "JPEG", quality=88, optimize=True, progressive=True)
            global_hashes.append(fingerprint)
            global_sha256.add(raw_sha256)
            orientation = (
                "portrait" if output.height > output.width * 1.08
                else "landscape" if output.width > output.height * 1.08
                else "square"
            )
            records.append(
                {
                    "id": filename.removesuffix(".jpg"),
                    "category": category,
                    "language_label": spec["label"],
                    "file": f"Posters/{category}/{filename}",
                    "query": candidate.query,
                    "query_index": candidate.query_index,
                    "result_rank": candidate.rank,
                    "result_title": candidate.title,
                    "source_page": candidate.source_page,
                    "image_url": candidate.image_url,
                    "source_domain": source_domain(candidate.source_page),
                    "width": output.width,
                    "height": output.height,
                    "image_orientation": orientation,
                    "dhash": f"{fingerprint:016x}",
                    "sha256_original": raw_sha256,
                    "rights": "Research reference only; copyright and reuse terms remain with the source.",
                }
            )
            print(f"  {category} {index:02d}/{target_count}: {candidate.title[:72]}")
    if len(records) < target_count:
        print(f"warning: {category} only produced {len(records)} of {target_count}")
    return records


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--count", type=int, default=50)
    parser.add_argument("--categories", nargs="*", choices=TARGETS.keys(), default=list(TARGETS))
    arguments = parser.parse_args()

    root = arguments.root.resolve()
    all_records: list[dict[str, Any]] = []
    global_hashes: list[int] = []
    global_sha256: set[str] = set()
    for category in arguments.categories:
        all_records.extend(
            collect_category(root, category, arguments.count, global_hashes, global_sha256)
        )
        write_json(root / "Data" / "posters.json", all_records)

    manifest = {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "collection_method": "DuckDuckGo image discovery; local validation and perceptual deduplication",
        "target_per_category": arguments.count,
        "categories": {
            key: {
                "label": TARGETS[key]["label"],
                "count": sum(record["category"] == key for record in all_records),
                "queries": TARGETS[key]["queries"],
                "ocr_languages": TARGETS[key]["ocr"].split(","),
            }
            for key in arguments.categories
        },
        "total": len(all_records),
        "rights_notice": (
            "Downloaded images are an internal typography-research reference set. "
            "Copyright and permission to reuse remain with each linked source."
        ),
    }
    write_json(root / "Data" / "manifest.json", manifest)
    print(f"done: {len(all_records)} posters")


if __name__ == "__main__":
    main()
