#!/usr/bin/env python3
"""Fetch permitted Poly Haven material channels and model dependencies by published checksum."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
SCANS = {"bark_platanus": "bark", "white_sandstone_blocks_02": "ashlar", "concrete_tiles_02": "concrete_pavers"}

def fetch(url, target, expected=None):
    if urlparse(url).scheme != "https" or urlparse(url).hostname not in (
        "api.polyhaven.com", "dl.polyhaven.org"
    ):
        raise ValueError(f"Unexpected asset host: {url}")
    target.parent.mkdir(parents=True, exist_ok=True)
    raw = subprocess.check_output(["curl","-fsSL","--retry","2","--max-time","90",url])
    if expected and (len(raw) != expected["size"] or hashlib.md5(raw).hexdigest() != expected["md5"]):
        raise ValueError(f"Upstream asset integrity check failed: {url}")
    target.write_bytes(raw)
    return {"url":url, "file":str(target.relative_to(ROOT)), "sha256":hashlib.sha256(raw).hexdigest()}

def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--model", default="jacaranda_tree")
    args = cli.parse_args()
    ledger = []
    staging = ROOT / "scratch/reality/downloads"
    runtime = ROOT / "assets/textures/reality"
    archive = ROOT / "assets/materials/pbr/reality_source"
    archive.mkdir(parents=True, exist_ok=True)
    (archive / ".gdignore").touch()
    for slug, local in SCANS.items():
        entry = staging / f"{slug}.json"
        fetch(f"https://api.polyhaven.com/files/{slug}",entry)
        meta = json.loads(entry.read_text())
        for resolution,directory in (("1k",runtime),("2k",archive)):
            for channel, role in (("Diffuse","albedo"),("nor_gl","normal"),("arm","arm")):
                original = meta[channel][resolution]["jpg"]
                ledger.append(fetch(original["url"],directory/f"{local}_{role}.jpg",original))
    entry = staging / f"{args.model}.json"
    fetch(f"https://api.polyhaven.com/files/{args.model}",entry)
    mesh = json.loads(entry.read_text())["gltf"]["1k"]["gltf"]
    folder = staging / args.model
    ledger.append(fetch(mesh["url"],folder/f"{args.model}.gltf",mesh))
    for file, source in mesh["include"].items():
        relative=Path(file)
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError(file)
        ledger.append(fetch(source["url"],folder/relative,source))
    (staging/"sha256.json").write_text(json.dumps(ledger,indent=2)+"\n")

if __name__ == "__main__":
    main()
