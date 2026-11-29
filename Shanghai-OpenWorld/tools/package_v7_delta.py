#!/usr/bin/env python3
"""Create a source overlay on the existing V4 archive plus V5 overlay."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile
import hashlib
import zlib

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT/"builds/reality-v4/Shanghai-Reality-V4.0-source.zip"
V5 = ROOT/"builds/reality-v5/Shanghai-Skyline-V5.0-source-delta.zip"
OUT = ROOT/"builds/reality-v7/Shanghai-Skyline-V7.0-source-delta.zip"
FOLDERS = ("assets","docs","game","maps","scenes","scripts","systems","tests","shaders","ui")
FILES = ("project.godot","export_presets.cfg","ASSET_MANIFEST.csv","ASSET_MANIFEST.csv.import",
         "BUILDING_MASTERLIST.csv","LEGACY_ASSET_AUDIT.csv","README.md","V7_REALITY_REPORT.md","LICENSES.md","PROGRESS.md")

def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file,"sha256").hexdigest()

def main():
    sources=[ROOT/name for name in FILES]
    sources.extend(p for folder in FOLDERS for p in (ROOT/folder).rglob("*") if p.is_file())
    sources.extend(p for p in (ROOT/"tools").iterdir() if p.is_file() and p.suffix in {".gd",".py",".sh"})
    with ZipFile(BASE) as base, ZipFile(V5) as v5, ZipFile(OUT,"w",compression=ZIP_DEFLATED,compresslevel=6) as output:
        before={i.filename.removeprefix("Shanghai-Reality-V4.0/"):i for i in base.infolist()}
        before.update({i.filename:i for i in v5.infolist()})
        for file in sorted(sources):
            rel=file.relative_to(ROOT).as_posix()
            if "__pycache__" in file.parts or file.suffix in {".pyc",".p12",".jks",".keystore",".verified"}:
                continue
            size=file.stat().st_size
            known=before.get(rel)
            if known and size==known.file_size and zlib.crc32(file.read_bytes())==known.CRC:
                continue
            output.write(file,rel)
        output.writestr("APPLY-V7.txt",
            "Extract the V4 source archive. Apply the V5.0 source delta and then this V7 overlay to the folder containing project.godot.\n"
            "Replace existing files at each step. Import through the Godot 4.7.2 editor before running.\n"
            f"V4 source SHA-256 {digest(BASE)}\nV5 delta SHA-256 {digest(V5)}\n"
            "V7 includes the current tiles and contents; a full scene rebake is optional. Private signing files are excluded.\n")
    with ZipFile(OUT) as output:
        assert output.testzip() is None
        names=output.namelist()
        assert "assets/models/source_blend/news17.blend" in names
        assert not any(x.endswith((".p12",".keystore","/password")) for x in names)
        print(len(names),"verified files;",OUT.stat().st_size,"bytes")

if __name__=="__main__":
    main()
