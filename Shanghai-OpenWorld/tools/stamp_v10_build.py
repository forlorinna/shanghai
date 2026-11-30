#!/usr/bin/env python3
"""Create a reproducible build identity readable from the running game."""

import argparse
import hashlib
import json
import re
from datetime import datetime, timezone
from pathlib import Path


MAP_INPUTS = ("maps/city.json", "maps/transport_v9.json", "maps/reality/index.json")


def digest(file):
    with file.open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("commit")
    parser.add_argument("build_code", type=int)
    parser.add_argument("version_name")
    args = parser.parse_args()
    if not re.fullmatch(r"[0-9a-f]{40}", args.commit):
        parser.error("commit must be a full Git SHA")
    source = args.project
    maps = {item: digest(source / item) for item in MAP_INPUTS}
    content = {
        "build_code": args.build_code,
        "version_name": args.version_name,
        "commit": args.commit,
        "export_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "asset_manifest_sha256": digest(source / "ASSET_MANIFEST.csv"),
        "map_revision": hashlib.sha256(" ".join(maps.values()).encode()).hexdigest()[:12],
        "map_sha256": maps,
    }
    destination = source / "assets/build_identity.json"
    destination.write_text(json.dumps(content, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
