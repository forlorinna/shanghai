#!/usr/bin/env python3
"""Refresh source metadata without downloading unverified city archives."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

SOURCES={
    "dayu_figshare_d1":("https://api.figshare.com/v2/articles/34523802","Coverage and georeferencing unconfirmed"),
    "dayu_figshare_d2":("https://api.figshare.com/v2/articles/34522161","Coverage and georeferencing unconfirmed"),
    "urban_scene_3d":("https://vcc.tech/UrbanScene3D","License prohibits redistribution"),
    "shanghai_3d_registry":("https://raw.githubusercontent.com/BubbleBrainBB/shanghai-3d/main/docs/DATA_SOURCES.md","Map footprints are not scans"),
    "oam_shanghai":("https://api.openaerialmap.org/meta?bbox=121.48,31.225,121.515,31.247&limit=20","Raster catalog; inspect capture license and geometry permit separately"),
    "s3m_reference":("https://api.github.com/repos/R0ngk41/Geospatial-Data-Integration/contents","Repository discovery only")
}
def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output",type=Path,default=Path("scratch/reality/discovery"))
    args=cli.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    report={}
    for name,(url,status) in SOURCES.items():
        item={"url":url,"assessment":status}
        try:
            raw=subprocess.check_output(["curl","-fsSL","--max-time","25",url],stderr=subprocess.PIPE)
            (args.output/name).write_bytes(raw)
            item.update({"bytes":len(raw),"metadata_sha256":hashlib.sha256(raw).hexdigest()})
        except subprocess.CalledProcessError as exc:
            item["error"]=exc.stderr.decode(errors="replace").strip()
        report[name]=item
    (args.output/"results.json").write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2))

if __name__=="__main__":
    main()
