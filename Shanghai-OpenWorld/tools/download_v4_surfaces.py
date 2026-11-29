#!/usr/bin/env python3
"""Fetch the CC0 scans used by Reality V4, verifying the upstream file manifest."""
import hashlib
from io import BytesIO
import json
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = {
    "pavement_05": ("bund_setts", "Jan Burghardt"),
    "granite_wall": ("bund_granite", "Dimitrios Savva"),
}

def download(url):
    request = Request(url, headers={"User-Agent": "Shanghai Open World asset pipeline/4.0 (CC0 materials)"})
    with urlopen(request, timeout=45) as response:
        return response.read()

def main():
    target = ROOT / "assets/textures/reality"
    evidence = []
    for source, (local, author) in ASSETS.items():
        api = f"https://api.polyhaven.com/files/{source}"
        metadata = json.loads(download(api))
        for local_channel, upstream in {"albedo": "Diffuse", "normal": "nor_gl", "arm": "arm"}.items():
            spec = metadata[upstream]["2k"]["jpg"]
            path = target / f"{local}_{local_channel}.jpg"
            data = path.read_bytes() if path.exists() else download(spec["url"])
            assert data[:3] == b"\xff\xd8\xff" and len(data) == spec["size"], path
            assert hashlib.md5(data).hexdigest() == spec["md5"], path
            with Image.open(BytesIO(data)) as img:
                resolution = img.size
                assert max(resolution) == 2048, (path, resolution)
                img.verify()
            path.write_bytes(data)
            evidence.append(dict(asset_id=source, author=author, license="CC0-1.0",
                                 source=f"https://polyhaven.com/a/{source}", url=spec["url"], api=api,
                                 path=str(path.relative_to(ROOT)), bytes=len(data), resolution=resolution,
                                 upstream_md5=spec["md5"], sha256=hashlib.sha256(data).hexdigest()))
            print(path.name, len(data), flush=True)
    (ROOT / "docs/v4-surface-downloads.json").write_text(json.dumps(evidence, indent=2)+"\n")

if __name__ == "__main__":
    main()
