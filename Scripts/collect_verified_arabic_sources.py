#!/usr/bin/env python3
"""Collect poster-image candidates from manually verified Arabic exhibition pages.

This supplements broad image-search discovery with source pages whose article or
event copy explicitly describes a visual-art exhibition. It intentionally keeps
several image candidates per page so the final choice can be made visually.
"""

from __future__ import annotations

import argparse
import hashlib
import html
import io
import json
import re
import ssl
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image, ImageOps, UnidentifiedImageError


USER_AGENT = (
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124 Safari/537.36"
)

SOURCES = [
    ("Fares Boukhatem retrospective", "https://www.albayan.ae/books/from-arab-library/2015-05-08-1.2370039"),
    ("Open visual-art exhibition in Tangier", "https://culturedumaroc.com/articles14517.html"),
    ("Rumman exhibition", "https://vaf.ps/media/1561.html"),
    ("Sixth Tashkiliyat Basriyat exhibition", "https://www.alfurja.com/?p=45683"),
    ("Fine-arts competition exhibition", "https://www.altreeq.com/382230"),
    ("Group visual-arts exhibition in Errachidia", "https://www.jadidinfo.com/rss-9240.html"),
    ("Amira Fadel portrait exhibition", "https://www.fineart.gov.eg/Default.aspx?ID=3128&Pagek=3"),
    ("Tunisian painting exhibition", "https://www.bibliotheque.nat.tn/BNT/doc/SYRACUSE/6777587/%D9%85%D8%B9%D8%B1%D8%B6-%D8%B1%D8%B3%D9%85?_lg=fr-FR"),
    ("Haifa Takouti solo exhibition", "https://www.fineart.gov.eg/Default.aspx?ID=3883&Pagek=3"),
    ("Artistic Experiments exhibition", "https://farts.minia.edu.eg/desofnewen.aspx?new_id=685228"),
    ("Iskander House of Arts opening", "https://tieob.com/archives/35136"),
    ("Wamdaat student art exhibition", "https://ffa.najah.edu/ar/about/announcements/2018/04/16/daao-lhdor-lmaard-lfny-omdt-laaml-tlb-ksm-lfnon-ltshkyly-2018/"),
    ("Dahab exhibition", "https://raseef22.net/article/1090963-%D8%B3%D8%A7%D9%82%D9%8A%D8%A9-%D8%A7%D9%84%D8%B5%D8%A7%D9%88%D9%8A-%D8%B5%D8%B1%D8%AD-%D8%AB%D9%82%D8%A7%D9%81%D9%8A-%D8%B9%D9%84%D9%89-%D8%A3%D8%B1%D8%B6-%D9%85%D8%B5%D8%B1%D9%8A%D8%A9"),
    ("Colorful Spaces 2 exhibition", "https://artconnection.com.sa/event/Colorful-spaces--2"),
    ("Technical-education talents exhibition", "https://about.me/dr.salwa.kotb"),
    ("Contemporary Egyptian art selections", "https://www.culturenews.info/2026/01/07/%D8%AA%D8%B8%D8%A7%D9%87%D8%B1%D8%A9-%D9%83%D8%A8%D8%B1%D9%89-%D9%84%D9%84%D9%81%D9%86-%D8%A7%D9%84%D8%AA%D8%B4%D9%83%D9%8A%D9%84%D9%8A-%D8%A7%D9%84%D9%85%D8%B5%D8%B1%D9%8A-%D9%81%D9%8A-%D8%A3%D8%AA/"),
    ("Faces and Places exhibition", "https://ibdaa-art.com/en/12626/"),
    ("Seventh amateur art exhibition", "https://artisanet.org/news.php?id=14&lng=en&pg=&prt=2"),
    ("Wanli Brothers exhibition", "https://www.fineart.gov.eg/Default.aspx?ID=3723&Pagek=3"),
    ("Miniatures exhibition", "https://www.assabahnews.tn/ar/%D8%A7%D9%84%D8%A7%D8%AE%D8%A8%D8%A7%D8%B1/%D8%AC%D9%87%D8%A7%D8%AA/94062-%D8%AF%D8%A7%D8%B1-%D8%A7%D9%84%D8%AB%D9%82%D8%A7%D9%81%D8%A9-%D8%A8%D9%86%D8%A7%D8%A8%D9%84-%D8%AA%D8%AD%D8%AA%D8%B6-%D9%85%D8%B9%D8%B1%D8%B6-%D8%A7%D9%84%D9%81%D9%86-%D8%A7%D9%84%D8%AA%D8%B4%D9%83%D9%8A%D9%84%D9%8A-%D9%85%D9%86%D9%85%D9%86%D9%85%D8%A7%D8%AA"),
    ("Color Dimensions exhibition", "https://lana.gov.ly/post.php?id=330882&lang=ar"),
    ("Ahmed Shehab exhibition", "https://www.fineart.gov.eg/Default.aspx?ID=3716&Pagek=3"),
    ("Ibdaat student exhibition", "https://ffa.najah.edu/ar/about/announcements/2018/02/13/daao-lhdor-maard-bdaat/"),
    ("We Are with You exhibition", "https://www.fineart.gov.eg/Default.aspx?ID=3720&Pagek=3"),
    ("Dripping Paints exhibition", "https://mostaql.com/portfolio/1170677-%D8%AA%D8%B5%D9%85%D9%8A%D9%85-%D8%A8%D9%88%D8%B3%D8%AA%D8%B1-%D9%84%D9%85%D8%B9%D8%B1%D8%B6-%D8%A7%D9%84%D9%81%D9%86%D9%88%D9%86"),
]


def fetch(url: str, *, referer: str | None = None) -> bytes:
    url = urllib.parse.quote(url, safe=":/?&=%#;+@,")
    headers = {"User-Agent": USER_AGENT, "Accept": "*/*"}
    if referer:
        headers["Referer"] = referer
    request = urllib.request.Request(url, headers=headers)
    context = ssl._create_unverified_context() if url.startswith("https://") else None
    with urllib.request.urlopen(request, timeout=12, context=context) as response:
        return response.read()


def image_urls(page_url: str, document: str) -> list[str]:
    candidates: list[tuple[int, str]] = []
    for match in re.finditer(r"<meta[^>]+(?:property|name)=[\"'](?:og:image|twitter:image(?::src)?)[\"'][^>]+>", document, re.I):
        content = re.search(r"content=[\"']([^\"']+)", match.group(0), re.I)
        if content:
            candidates.append((0, content.group(1)))
    for match in re.finditer(r"<img[^>]+>", document, re.I):
        tag = match.group(0)
        for attribute in ("data-original", "data-src", "data-lazy-src", "src"):
            value = re.search(rf"{attribute}=[\"']([^\"']+)", tag, re.I)
            if value:
                candidates.append((1, value.group(1)))
                break
    for match in re.finditer(r"https?(?:\\/|/)[^\"'<> ]+?\.(?:jpe?g|png|webp)(?:\?[^\"'<> ]*)?", document, re.I):
        candidates.append((2, match.group(0)))

    output: list[str] = []
    seen: set[str] = set()
    for _, value in sorted(candidates, key=lambda item: item[0]):
        value = html.unescape(value).replace("\\/", "/").strip()
        url = urllib.parse.urljoin(page_url, value)
        lower = url.lower()
        if any(term in lower for term in ("logo", "favicon", "icon", "avatar", "sprite", "pixel", "emoji")):
            continue
        if url not in seen:
            seen.add(url)
            output.append(url)
    return output


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    images = output / "images"
    images.mkdir(parents=True, exist_ok=True)

    records = []
    hashes: set[str] = set()
    serial = 0
    for source_index, (label, page_url) in enumerate(SOURCES, start=1):
        try:
            document = fetch(page_url).decode("utf-8", errors="replace")
        except Exception as error:
            print(f"source {source_index:02d} failed: {error}")
            continue
        accepted = 0
        for image_url in image_urls(page_url, document):
            if accepted >= 4:
                break
            try:
                raw = fetch(image_url, referer=page_url)
                digest = hashlib.sha256(raw).hexdigest()
                if digest in hashes:
                    continue
                with Image.open(io.BytesIO(raw)) as opened:
                    image = ImageOps.exif_transpose(opened).convert("RGB")
                    width, height = image.size
                    if width < 300 or height < 300 or width * height < 180_000:
                        continue
                    if width / height > 3.2 or height / width > 4.2:
                        continue
                    serial += 1
                    filename = f"verified_{serial:03d}.jpg"
                    image.thumbnail((1800, 1800), Image.Resampling.LANCZOS)
                    image.save(images / filename, quality=90, optimize=True)
                hashes.add(digest)
                accepted += 1
                records.append({
                    "id": filename.removesuffix(".jpg"),
                    "file": f"images/{filename}",
                    "source_label": label,
                    "source_page": page_url,
                    "image_url": image_url,
                    "width": width,
                    "height": height,
                })
            except (OSError, UnidentifiedImageError, ValueError) as error:
                print(f"image skipped: {image_url[:90]} ({error})")
        print(f"source {source_index:02d}: {accepted} candidates")

    (output / "candidates.json").write_text(
        json.dumps(records, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"saved {len(records)} candidates")


if __name__ == "__main__":
    main()
