"""Builds assets/data/catalog.json from source.py.

For every photo it fetches the original size from the Unsplash CDN (imgix
`fm=json`), a tiny thumbnail to encode a BlurHash and a dominant colour.
For every trip it fetches five years of daily weather from the Open-Meteo
archive and averages it per month, for the "best time to go" chart.
Open-Meteo weights long requests as many calls, so requests are spaced out
to stay inside the free per-minute and per-hour limits.

Usage:
    pip install pillow blurhash-python
    python3 tool/catalog/build_catalog.py

Results are cached in tool/catalog/.cache.json, so re-runs are fast.
"""

import io
import json
import os
import sys
import time
import urllib.error
import urllib.request
from datetime import date

from PIL import Image
import blurhash

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)

import source  # noqa: E402

CACHE_PATH = os.path.join(HERE, ".cache.json")
OUT_PATH = os.path.join(ROOT, "assets", "data", "catalog.json")
CDN = "https://images.unsplash.com/photo-"
CLIMATE_YEARS = (2021, 2025)
CLIMATE_SPACING_S = 12


def load_cache():
    if os.path.exists(CACHE_PATH):
        with open(CACHE_PATH) as f:
            return json.load(f)
    return {"photos": {}, "climate": {}}


def fetch(url, binary=False, attempts=5):
    req = urllib.request.Request(url, headers={"User-Agent": "elsewhere-catalog-builder/1.0"})
    for attempt in range(attempts):
        try:
            with urllib.request.urlopen(req, timeout=90) as resp:
                data = resp.read()
            return data if binary else json.loads(data)
        except (urllib.error.URLError, ConnectionError, TimeoutError) as e:
            if attempt == attempts - 1:
                raise
            wait = 15 * 2 ** attempt
            print(f"  retry in {wait}s after {e}")
            time.sleep(wait)


def photo_meta(cache, key):
    pid = source.P[key]
    if pid not in cache["photos"]:
        meta = fetch(f"{CDN}{pid}?fm=json")
        thumb = fetch(f"{CDN}{pid}?w=96&q=60&fm=jpg", binary=True)
        img = Image.open(io.BytesIO(thumb)).convert("RGB")
        r, g, b = img.resize((1, 1), Image.LANCZOS).getpixel((0, 0))
        # blurhash.encode closes the image it is given, so hand it a copy.
        bh = blurhash.encode(img.copy(), x_components=4, y_components=3)
        cache["photos"][pid] = {
            "w": int(meta["PixelWidth"]),
            "h": int(meta["PixelHeight"]),
            "blurHash": bh,
            "color": f"#{r:02x}{g:02x}{b:02x}",
        }
        print(f"  photo {key}: {cache['photos'][pid]['w']}x{cache['photos'][pid]['h']}")
    fx, fy = source.FOCUS.get(key, (0.5, 0.5))
    return {"id": pid, **cache["photos"][pid], "fx": fx, "fy": fy}


def climate(cache, trip):
    key = f"{trip['lat']},{trip['lng']}"
    if key not in cache["climate"]:
        url = (
            "https://archive-api.open-meteo.com/v1/archive"
            f"?latitude={trip['lat']}&longitude={trip['lng']}"
            f"&start_date={CLIMATE_YEARS[0]}-01-01&end_date={CLIMATE_YEARS[1]}-12-31"
            "&daily=temperature_2m_max,temperature_2m_min,precipitation_sum&timezone=auto"
        )
        daily = fetch(url)["daily"]
        sums = {m: {"hi": [], "lo": [], "rain": {}} for m in range(1, 13)}
        for day, hi, lo, rain in zip(daily["time"], daily["temperature_2m_max"],
                                     daily["temperature_2m_min"], daily["precipitation_sum"]):
            d = date.fromisoformat(day)
            bucket = sums[d.month]
            if hi is not None:
                bucket["hi"].append(hi)
            if lo is not None:
                bucket["lo"].append(lo)
            if rain is not None:
                bucket["rain"].setdefault(d.year, 0.0)
                bucket["rain"][d.year] += rain
        avg = lambda xs: round(sum(xs) / len(xs), 1) if xs else None  # noqa: E731
        cache["climate"][key] = {
            "high": [avg(sums[m]["hi"]) for m in range(1, 13)],
            "low": [avg(sums[m]["lo"]) for m in range(1, 13)],
            "rain": [avg(list(sums[m]["rain"].values())) for m in range(1, 13)],
        }
        print(f"  climate {trip['id']}: highs {cache['climate'][key]['high']}")
        time.sleep(CLIMATE_SPACING_S)
    return cache["climate"][key]


def main():
    cache = load_cache()
    trips = []
    try:
        for t in source.TRIPS:
            trip = dict(t)
            trip["hero"] = photo_meta(cache, t["hero"])
            trip["gallery"] = [photo_meta(cache, k) for k in t["gallery"]]
            trip["climate"] = climate(cache, t)
            trips.append(trip)
        collections = [
            {**c, "cover": photo_meta(cache, c["cover"]), "tripIds": c["trips"]}
            for c in source.COLLECTIONS
        ]
        for c in collections:
            c.pop("trips")
        scenes = {name: photo_meta(cache, key) for name, key in source.SCENES.items()}
    finally:
        with open(CACHE_PATH, "w") as f:
            json.dump(cache, f, indent=1, sort_keys=True)

    ids = {t["id"] for t in trips}
    for c in collections:
        missing = set(c["tripIds"]) - ids
        assert not missing, f"collection {c['id']} references unknown trips {missing}"

    catalog = {
        "version": 1,
        "categories": source.CATEGORIES,
        "roomTiers": source.ROOM_TIERS,
        "globalExtras": source.GLOBAL_EXTRAS,
        "trips": trips,
        "collections": collections,
        "scenes": scenes,
    }
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    with open(OUT_PATH, "w") as f:
        json.dump(catalog, f, ensure_ascii=False, indent=1)
    print(f"Wrote {OUT_PATH}: {len(trips)} trips, {len(collections)} collections, "
          f"{len({p['id'] for t in trips for p in [t['hero'], *t['gallery']]})} trip photos")


if __name__ == "__main__":
    main()
