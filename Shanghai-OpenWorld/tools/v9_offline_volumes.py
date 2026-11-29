#!/usr/bin/env python3
"""Split a publisher-supplied PCK into verified, resumable offline volumes."""
import argparse
import hashlib
import json
import re
from pathlib import Path

BLOCK = 4 * 1024 * 1024
VERSION = "9.0.0"
MAX_VOLUME = 1024**3


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def split(source, folder, limit):
    if not 0 < limit <= MAX_VOLUME:
        raise ValueError("Volume size must be between 1 byte and 1 GiB")
    if source.suffix.lower() != ".pck":
        raise ValueError("Expected a Godot PCK file")
    folder.mkdir(parents=True, exist_ok=True)
    manifest = {"schema": 1, "game_version": VERSION, "pck": source.name,
                "bytes": source.stat().st_size, "sha256": digest(source), "volumes": []}
    with source.open("rb") as stream:
        if stream.read(4) != b"GDPC":
            raise ValueError("Invalid Godot resource pack magic")
        stream.seek(0)
        index = 1
        while stream.tell() < manifest["bytes"]:
            remaining = min(limit, manifest["bytes"] - stream.tell())
            name = f"volume-{index:05d}.bin"
            temp = folder / (name + ".tmp")
            checksum = hashlib.sha256()
            with temp.open("wb") as volume:
                unread = remaining
                while unread:
                    data = stream.read(min(unread, BLOCK))
                    if not data:
                        raise OSError("Source changed during split")
                    volume.write(data)
                    checksum.update(data)
                    unread -= len(data)
            temp.replace(folder / name)
            manifest["volumes"].append({"filename": name, "bytes": remaining, "sha256": checksum.hexdigest()})
            index += 1
    temporary = folder / "manifest.json.tmp"
    temporary.write_text(json.dumps(manifest, indent=2) + "\n")
    temporary.replace(folder / "manifest.json")


def assemble(folder, destination):
    manifest = json.loads((folder / "manifest.json").read_text())
    if manifest["schema"] != 1 or manifest["game_version"] != VERSION:
        raise ValueError("Incompatible offline volume manifest")
    volumes = manifest["volumes"]
    for index, volume in enumerate(volumes, 1):
        name = volume["filename"]
        size = volume["bytes"]
        if name != f"volume-{index:05d}.bin" or not 0 < size <= MAX_VOLUME:
            raise ValueError(f"Invalid manifest volume {name!r}")
        if not re.fullmatch("[0-9a-f]{64}", volume["sha256"]):
            raise ValueError(f"Invalid digest for {name}")
    if not volumes or sum(row["bytes"] for row in volumes) != manifest["bytes"]:
        raise ValueError("Volume sizes do not match the final PCK")
    temp = destination.with_name(destination.name + ".partial")
    position = 0
    with temp.open("a+b") as result:
        built_bytes = result.tell()
        for volume in volumes:
            part = folder / volume["filename"]
            end = position + volume["bytes"]
            if end <= built_bytes:
                result.seek(position)
                remaining = volume["bytes"]
                checksum = hashlib.sha256()
                while remaining:
                    data = result.read(min(BLOCK, remaining))
                    checksum.update(data)
                    remaining -= len(data)
                if checksum.hexdigest() == volume["sha256"]:
                    position = end
                    continue
            result.seek(position)
            result.truncate()
            if not part.is_file() or part.stat().st_size != volume["bytes"] or digest(part) != volume["sha256"]:
                raise ValueError(f"Missing or corrupt resource volume: {part.name}")
            with part.open("rb") as source:
                while data := source.read(BLOCK):
                    result.write(data)
            position = end
        result.truncate(position)
    if temp.stat().st_size != manifest["bytes"] or digest(temp) != manifest["sha256"]:
        raise ValueError("Reconstructed PCK digest mismatch")
    temp.replace(destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True, dest="command")
    write = commands.add_parser("split")
    write.add_argument("pck", type=Path)
    write.add_argument("folder", type=Path)
    write.add_argument("--size", type=int, default=MAX_VOLUME)
    read = commands.add_parser("assemble")
    read.add_argument("folder", type=Path)
    read.add_argument("pck", type=Path)
    args = parser.parse_args()
    if args.command == "split":
        split(args.pck, args.folder, args.size)
    else:
        assemble(args.folder, args.pck)


if __name__ == "__main__":
    main()
