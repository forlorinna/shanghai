"""Fetch Poly Haven CC0 PBR inputs and verify each upstream checksum."""
import hashlib
import json
from pathlib import Path
from subprocess import check_output

root = Path(__file__).resolve().parents[1]
textures = root / "assets/textures/v07"
cache = root / "scratch/v07"
textures.mkdir(parents=True, exist_ok=True)
cache.mkdir(parents=True, exist_ok=True)
maps = [
    ("granite_wall", "granite", "2k"),
    ("sandstone_blocks_08", "sandstone", "2k"),
    ("concrete_floor_03", "concrete", "1k"),
    ("grey_roof_tiles_02", "roof", "1k"),
    ("dark_brick_wall", "brick", "1k"),
    ("painted_metal_shutter", "metal", "1k"),
]
def download(url):
    return check_output(["curl","-fsSL","--retry","2","--max-time","60",url])

def fetch(entry, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.exists() and hashlib.md5(destination.read_bytes()).hexdigest() == entry["md5"]:
        return
    content = download(entry["url"])
    assert len(content) == entry["size"] and hashlib.md5(content).hexdigest() == entry["md5"], destination
    destination.write_bytes(content)
    print(destination.relative_to(root), hashlib.sha256(content).hexdigest(), flush=True)

def files(asset):
    return json.loads(download("https://api.polyhaven.com/files/" + asset))

for asset, name, resolution in maps:
    available = files(asset)
    for key, ending in [("Diffuse","albedo"),("nor_gl","normal"),("arm","arm")]:
        try:
            entry = available[key][resolution]["jpg"]
        except KeyError:
            if key != "arm":
                raise
            # Some older scans publish the packed map under rough_ao or ORM.
            entry = available[key][resolution]["png"]
        fetch(entry, textures / f"{name}_{ending}.jpg" if entry["url"].endswith(".jpg")
              else textures / f"{name}_{ending}.png")

model = "modular_airduct_rectangular_01"
scene = files(model)["gltf"]["1k"]["gltf"]
fetch(scene, cache / model / (model + ".gltf"))
for relative, item in scene["include"].items():
    fetch(item, cache / model / relative)
