#!/usr/bin/env python3
"""Acquire a verified CC0 painted-metal scan for bridge steel."""
import json
from pathlib import Path

import fetch_assets as downloader
from asset_catalog import ROOT, polyhaven, polyhaven_files
from prepare_textures import validate_jpg

KEY = "rusty_painted_metal"

def main():
    downloader.STAGING = Path("/dev/shm/shanghai-v9-downloads")
    asset = polyhaven("textures")[KEY]
    specs = polyhaven_files(KEY)
    row = {"asset_id": KEY, "provider": "Poly Haven", "source_url": f"https://polyhaven.com/a/{KEY}",
           "license": "CC0-1.0", "authors": list(asset["authors"]),
           "runtime_binding": "waibaidu_v9 / painted truss steel", "files": []}
    for stem, channel in {"albedo":"Diffuse", "normal":"nor_gl", "arm":"arm"}.items():
        spec = specs[channel]["1k"]["jpg"]
        data = downloader.fetch(spec)
        dimensions = validate_jpg(data, 1024)
        path = ROOT / "assets/runtime/textures" / f"v7_bridge_steel_{stem}.jpg"
        row["files"].append(downloader.write_asset(path, data) | {
            "url": spec["url"], "dimensions": dimensions, "source_md5": spec["md5"], "channel": stem})
    (ROOT/"docs/v9-bridge-material.json").write_text(json.dumps(row, ensure_ascii=False, indent=2)+"\n")
    print(f"Verified {len(row['files'])} {KEY} channels")


if __name__ == "__main__":
    main()
