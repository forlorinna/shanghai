#!/usr/bin/env python3
"""Fetch the official public metadata used by the V7 asset selection."""
import argparse
import json
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
AGENT = "ShanghaiSkylineDevelopment/7.0 (offline Godot asset provenance)"
CACHE = ROOT / "scratch/v7/catalog"

def metadata(url, destination):
    if not destination.exists():
        request = Request(url, headers={"User-Agent": AGENT, "Accept": "application/json"})
        with urlopen(request, timeout=25) as answer:
            value = json.load(answer)
        destination.parent.mkdir(parents=True, exist_ok=True)
        temporary = destination.with_suffix(".tmp")
        temporary.write_text(json.dumps(value, ensure_ascii=False))
        temporary.replace(destination)
    return json.loads(destination.read_text())

def polyhaven(kind):
    return metadata("https://api.polyhaven.com/assets?" + urlencode({"t": kind}),
                    CACHE / f"{kind}.json")

def polyhaven_files(asset_id):
    return metadata(f"https://api.polyhaven.com/files/{asset_id}", CACHE / f"files-{asset_id}.json")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("provider", choices=["polyhaven", "ambientcg"])
    args = parser.parse_args()
    if args.provider == "polyhaven":
        for kind in ("textures", "hdris", "models"):
            print(kind, len(polyhaven(kind)))
    else:
        page = metadata("https://ambientcg.com/api/v3/assets?limit=15", CACHE / "ambientcg-v3.json")
        print("ambientCG v3 metadata fields", sorted(page))

if __name__ == "__main__":
    main()
