#!/usr/bin/env python3
"""Download only the V7 scan sets with specific art assignments."""
import csv
import hashlib
import json
from pathlib import Path
import subprocess
import time

from asset_catalog import AGENT, ROOT, polyhaven, polyhaven_files
from prepare_textures import package_gltf, validate_jpg

TEXTURES = {
    "granite_tile_03": ("granite_news", "Bund 17 facade"),
    "granite_tile_02": ("granite_bank", "Bund 24 facade"),
    "concrete_slab_wall_02": ("slab_citi", "Citigroup tower podium"),
    "asphalt_05": ("roads", "Reality tile driving surfaces"),
    "pavement_06": ("sidewalk", "Reality tile walkways"),
    "grey_roof_tiles_02": ("historic_roof", "Bund 17 and Bund 24 roofs"),
    "metal_plate": ("brushed_meta", "Office mullion surface"),
    "painted_plaster_wall": ("plaster_news", "Bund 17 inset balcony"),
}
SKIES = {
    "qwantani_dawn_puresky": "dawn", "qwantani_noon_puresky": "day",
    "overcast_soil_puresky": "overcast", "belfast_sunset_puresky": "sunset",
    "qwantani_moon_noon_puresky": "night",
}
MODELS = {"street_lamp_01": "prop", "planter_box_02": "prop", "shrub_02": "vegetation"}
DEST = ROOT/"assets/runtime"
MANIFEST = ROOT/"docs/v7-asset-downloads.json"
STAGING = ROOT/"scratch/v7/catalog/downloads"

def fetch(spec):
    url = spec["url"]
    if not url.startswith(("https://dl.polyhaven.org/", "https://cdn.polyhaven.com/")):
        raise ValueError("Unexpected download provider")
    STAGING.mkdir(parents=True,exist_ok=True)
    partial = STAGING / f'{spec["md5"]}.part'
    if not partial.exists() or partial.stat().st_size != spec["size"]:
        time.sleep(.16)
        command = ["curl","--fail","--silent","--show-error","--location","--retry","2",
            "--retry-delay","1","--max-time","45","--user-agent",AGENT]
        try:
            subprocess.run(command+["--continue-at","-","--output",str(partial),url],check=True)
        except subprocess.CalledProcessError as exc:
            if exc.returncode != 33:
                raise
            partial.unlink(missing_ok=True)
            subprocess.run(command+["--output",str(partial),url],check=True)
    data = partial.read_bytes()
    if len(data)!=spec["size"] or hashlib.md5(data).hexdigest()!=spec["md5"]:
        partial.unlink(missing_ok=True)
        raise ValueError("Upstream size or MD5 mismatch")
    return data

def write_asset(path, data):
    path.parent.mkdir(parents=True,exist_ok=True)
    stage=path.with_suffix(".verified")
    stage.write_bytes(data)
    stage.replace(path)
    return {"path":str(path.relative_to(ROOT)),"bytes":len(data),"sha256":hashlib.sha256(data).hexdigest()}

def main():
    catalog={key:polyhaven(key) for key in ("textures","hdris","models")}
    records=[]
    assignments=[("textures",k,v) for k,v in TEXTURES.items()]+[("hdris",k,v) for k,v in SKIES.items()]+[("models",k,v) for k,v in MODELS.items()]
    for kind,key,role in assignments:
        row={"asset_id":key,"provider":"Poly Haven","source_url":f"https://polyhaven.com/a/{key}",
             "author":", ".join(catalog[kind][key]["authors"]),"license":"CC0-1.0","kind":kind,
             "role":role,"files":[],"status":"found"}
        records.append(row)
        try:
            specs=polyhaven_files(key)
            if kind=="textures":
                stem,_=role
                for local,channel in {"albedo":"Diffuse","normal":"nor_gl","arm":"arm"}.items():
                    spec=specs[channel]["1k"]["jpg"]
                    data=fetch(spec)
                    resolution=validate_jpg(data,1024)
                    row["files"].append(write_asset(DEST/"textures"/f"v7_{stem}_{local}.jpg",data)|
                                        {"url":spec["url"],"upstream_md5":spec["md5"],"resolution":resolution,"channel":local})
            elif kind=="hdris":
                spec=specs["hdri"]["1k"]["exr"]
                data=fetch(spec)
                if data[:4]!=b"\x76\x2f\x31\x01":
                    raise ValueError("Unexpected OpenEXR magic")
                row["files"].append(write_asset(DEST/"hdri"/f"{role}.exr",data)|{"url":spec["url"],"upstream_md5":spec["md5"],"resolution":[1024,512]})
            else:
                spec=specs["gltf"]["1k"]["gltf"]
                data=package_gltf(spec,fetch)
                row["files"].append(write_asset(DEST/("vegetation" if role=="vegetation" else "props")/f"{key}.glb",data)|
                                    {"url":spec["url"],"upstream_md5":spec["md5"],"source_dependencies":spec["include"]})
            row["status"]="verified_download"
            print("PASS",key,flush=True)
        except (KeyError,ValueError,subprocess.SubprocessError, OSError) as error:
            row["status"]="failed"
            row["reason"]=str(error)
            print("FAIL",key,row["reason"],flush=True)
        MANIFEST.write_text(json.dumps(records,indent=2,ensure_ascii=False)+"\n")
    with (ROOT/"docs/v7-asset-downloads.csv").open("w",newline="") as output:
        table=csv.writer(output)
        table.writerow(["asset_id","provider","license","author","status","path","sha256","download_url"])
        for row in records:
            for file in row["files"] or [{}]:
                table.writerow([row["asset_id"],row["provider"],row["license"],row["author"],row["status"],
                                file.get("path"),file.get("sha256"),file.get("url")])

if __name__=="__main__":
    main()
