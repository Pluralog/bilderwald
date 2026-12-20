#!/usr/bin/env python3
"""Fetch a photo from Wikimedia Commons and record it, with its attribution, in animals.json.

Examples:
  # Replace the photo of an existing animal
  python3 scripts/fetch_photo.py badger "https://commons.wikimedia.org/wiki/File:Meles_meles_(50208147127).jpg"

  # Add a new animal (texts go into the given language, default: de)
  python3 scripts/fetch_photo.py red-fox "https://commons.wikimedia.org/wiki/File:Vulpes_vulpes_ssp_fulvus.jpg" \
      --name "Fuchs" --scientific "Vulpes vulpes" --sentence "Das ist der Fuchs. Er hat einen buschigen Schwanz."

  # Add an English translation to an existing animal
  python3 scripts/fetch_photo.py badger --lang en --name "Badger" --sentence "This is the badger."

  # Move the crop centre (0 = left/top, 1 = right/bottom) or zoom in on a small animal
  python3 scripts/fetch_photo.py badger --focus 0.4 0.6
  python3 scripts/fetch_photo.py red-deer --zoom 2

Python standard library only. Licenses other than CC0, public domain, CC BY and CC BY-SA are rejected.
"""

import argparse
import html
import json
import re
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONTENT = ROOT / "Bilderwald" / "Content"
ANIMALS_JSON = CONTENT / "animals.json"
PHOTOS = CONTENT / "Photos"
API = "https://commons.wikimedia.org/w/api.php"
USER_AGENT = "BilderwaldContentTool/1.0 (children's app, image credits)"
MAX_SIDE = 2400  # long side in pixels; enough for a 13-inch iPad
CHANGES = {"de": "verkleinert und zugeschnitten", "en": "resized and cropped"}

ALLOWED = re.compile(r"^(CC0.*|Public domain|PD.*|CC BY(-SA)? [0-9.]+.*)$", re.IGNORECASE)


def strip_html(value: str) -> str:
    value = re.sub(r"<[^>]+>", "", value)
    value = html.unescape(value)
    return re.sub(r"\s+", " ", value).strip()


def file_title(url: str) -> str:
    path = urllib.parse.unquote(urllib.parse.urlparse(url).path)
    last = path.rsplit("/", 1)[-1]
    for prefix in ("File:", "Datei:", "Fichier:", "Archivo:"):
        if last.startswith(prefix):
            return "File:" + last[len(prefix):].replace("_", " ")
    sys.exit(f"No file name found in URL: {url}")


def query(title: str) -> dict:
    params = {
        "action": "query", "format": "json", "prop": "imageinfo", "titles": title,
        "iiprop": "url|size|extmetadata", "iiurlwidth": str(MAX_SIDE),
        "iiextmetadatafilter": "Artist|LicenseShortName|LicenseUrl|Attribution",
    }
    request = urllib.request.Request(API + "?" + urllib.parse.urlencode(params), headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        data = json.load(response)
    page = next(iter(data["query"]["pages"].values()))
    if "imageinfo" not in page:
        sys.exit(f"File not found: {title}")
    return page


def download(url: str, target: Path) -> None:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=120) as response:
        target.write_bytes(response.read())
    # Commons only serves fixed thumbnail sizes, so scale down locally (sips ships with every Mac).
    if shutil.which("sips"):
        subprocess.run(["sips", "-Z", str(MAX_SIDE), "-s", "formatOptions", "82", str(target)],
                       check=True, capture_output=True)


def license_text_url(url: str) -> str:
    """Link to the full license text (legal code), not the short summary."""
    url = url.replace("http://", "https://").rstrip("/") + "/"
    if "creativecommons.org/" in url and not url.endswith("legalcode/"):
        url += "legalcode"
    return url.rstrip("/") if url.endswith("legalcode/") else url


def is_allowed(license_name: str) -> bool:
    parts = license_name.upper().replace(" ", "-").split("-")
    return bool(ALLOWED.match(license_name)) and "NC" not in parts and "ND" not in parts


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("id", help="animal id: lowercase English, words joined by hyphens, e.g. red-fox")
    p.add_argument("url", nargs="?", help="file page URL on Wikimedia Commons or Wikipedia")
    p.add_argument("--lang", default="de", help="language code for --name and --sentence (default: de)")
    p.add_argument("--name", help="display name (required for new animals)")
    p.add_argument("--sentence", help="one short sentence for children")
    p.add_argument("--more-info", help="longer text, read aloud when the photo is tapped")
    p.add_argument("--scientific", help="scientific name")
    p.add_argument("--focus", nargs=2, type=float, metavar=("X", "Y"), help="crop centre, 0 to 1")
    p.add_argument("--zoom", type=float, help="crop magnification: 1 = whole photo, 2 = half the width")
    a = p.parse_args()

    data = json.loads(ANIMALS_JSON.read_text(encoding="utf-8"))
    animal = next((x for x in data["animals"] if x["id"] == a.id), None)
    if animal is None:
        if not a.name or not a.url:
            sys.exit(f"There is no animal '{a.id}' yet. Pass --name and a URL to add one.")
        animal = {"id": a.id, "name": {}, "scientificName": a.scientific or "", "sentence": {}}
        data["animals"].append(animal)

    if a.name:
        animal.setdefault("name", {})[a.lang] = a.name
    if a.sentence:
        animal.setdefault("sentence", {})[a.lang] = a.sentence
    if a.more_info:
        animal.setdefault("moreInfo", {})[a.lang] = a.more_info
    if a.scientific:
        animal["scientificName"] = a.scientific

    if a.url:
        page = query(file_title(a.url))
        info = page["imageinfo"][0]
        meta = {k: v["value"] for k, v in info.get("extmetadata", {}).items()}
        license_name = strip_html(meta.get("LicenseShortName", ""))
        if not is_allowed(license_name):
            sys.exit(f"License '{license_name}' is not allowed in the app (only CC0, public domain, CC BY, CC BY-SA).")

        author = strip_html(meta.get("Attribution") or meta.get("Artist", "unknown"))
        file_name = f"{a.id}.jpg"
        PHOTOS.mkdir(parents=True, exist_ok=True)
        download(info.get("thumburl") or info["url"], PHOTOS / file_name)

        animal["photo"] = {
            "file": file_name,
            "focusX": 0.5,
            "focusY": 0.5,
            "zoom": 1.0,
            "title": page["title"].removeprefix("File:"),
            "author": author,
            "license": license_name,
            "licenseUrl": license_text_url(meta.get("LicenseUrl", "")),
            "source": info["descriptionurl"],
            "changes": dict(CHANGES),
        }
        print(f"Downloaded {file_name} · {author} · {license_name}")
        print("Please check 'author' in animals.json: it is copied verbatim from the file page.")

    if a.focus or a.zoom:
        if "photo" not in animal:
            sys.exit("Fetch a photo first, then set focus or zoom.")
        if a.focus:
            animal["photo"]["focusX"], animal["photo"]["focusY"] = (min(max(v, 0.0), 1.0) for v in a.focus)
        if a.zoom:
            animal["photo"]["zoom"] = max(a.zoom, 1.0)

    ANIMALS_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Updated {ANIMALS_JSON.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
