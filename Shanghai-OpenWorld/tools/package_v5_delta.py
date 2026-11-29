#!/usr/bin/env python3
"""Build the source overlay for the retained, known V4 source archive."""
import argparse
import hashlib
from pathlib import Path
import zlib
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parents[1]
baseline = root / "builds/reality-v4/Shanghai-Reality-V4.0-source.zip"
prefix = "Shanghai-Reality-V4.0/"
roots = ["assets","docs","game","maps","scenes","scripts","systems","tests","shaders","ui"]
top = ["ASSET_MANIFEST.csv","BUILDING_MASTERLIST.csv","BUND_BUILDING_REGISTER.csv",
       "LUJIAZUI_BUILDING_REGISTER.csv","LEGACY_ASSET_AUDIT.csv","README.md","PROGRESS.md",
       "LICENSES.md","DATASET_DISCOVERY_REPORT.md","V5_VISUAL_AUDIT.md","project.godot","export_presets.cfg"]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    sources = [root/name for name in top] + [p for folder in roots for p in (root/folder).rglob("*") if p.is_file()]
    sources += [p for p in (root/"tools").glob("*") if p.is_file() and p.suffix in (".py",".sh",".gd")]
    with baseline.open("rb") as source:
        expected = hashlib.file_digest(source,"sha256").hexdigest()
    with ZipFile(baseline) as old, ZipFile(args.output,"w",compression=ZIP_DEFLATED,compresslevel=7) as delta:
        reference = {info.filename.removeprefix(prefix):info for info in old.infolist()}
        for path in sorted(sources):
            name = path.relative_to(root).as_posix()
            if name.startswith("maps/reality/") and path.suffix == ".scn" and path.stem not in {"-5_-2","-5_-3","skyline"}:
                continue
            if "__pycache__" in path.parts or path.suffix in (".pyc",".p12",".keystore",".jks"):
                continue
            data = path.read_bytes()
            before = reference.get(name)
            if before is not None and before.file_size == len(data) and before.CRC == zlib.crc32(data):
                continue
            delta.write(path,name)
        delta.writestr("APPLY-V5.txt",
            "Extract Shanghai-Reality-V4.0-source.zip first, then extract this archive over the folder containing project.godot.\n"
            "All overlay paths are relative to that folder. Replace existing files.\n"
            f"Required V4 source ZIP SHA-256: {expected}\n"
            "The overlay includes the changed Bund scenes and skyline. Other baked tiles remain from V4.\n"
            "For a full rebake run tools/bake_map.gd with --reality in Godot with a display.\n"
            "Open the resulting project in Godot 4.7.2. Private signing files are excluded.\n")
    with ZipFile(args.output) as archive:
        assert archive.testzip() is None
        print(f"{len(archive.namelist())} verified entries; {args.output.stat().st_size:,} bytes")

if __name__=="__main__":
    main()
