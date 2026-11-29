"""Blender CLI: blender -b -P tools/import_city_mesh.py -- source.obj anchor.json output.glb."""
import hashlib
import json
import math
from pathlib import Path
import sys
import bpy

src, metadata, output=map(Path,sys.argv[sys.argv.index("--")+1:])
spec=json.loads(metadata.read_text())
if not spec.get("license") or not spec.get("author") or not spec.get("url"):
    raise ValueError("Record source, author, and specific offline rights before importing")
with src.open("rb") as store:
    if hashlib.file_digest(store,"sha256").hexdigest()!=spec["sha256"]:
        raise ValueError("Source checksum mismatch")
scale=float(spec["meters_per_unit"])
if not math.isfinite(scale) or scale<=0.0 or spec["crs"]!="WGS84 anchor, meters east/north/up":
    raise ValueError("Register the asset to the supported local ENU axes before import")
lon,lat,alt=map(float,spec["anchor"])
if not 121.480<=lon<=121.515 or not 31.225<=lat<=31.247 or not math.isfinite(alt):
    raise ValueError("The anchor is outside the shipped map")
bpy.ops.wm.read_factory_settings(use_empty=True)
if src.suffix.lower()==".obj":
    bpy.ops.wm.obj_import(filepath=str(src.resolve()),forward_axis="NEGATIVE_Y",up_axis="Z")
elif src.suffix.lower() in (".gltf",".glb"):
    bpy.ops.import_scene.gltf(filepath=str(src.resolve()))
else:
    raise ValueError("Expected a registered GLB/glTF or ENU OBJ")
from mathutils import Matrix
origin=((lon-121.498)*111319.0*math.cos(math.radians(31.236)),(lat-31.236)*111312.0,alt)
for model in bpy.context.scene.objects:
    if model.parent is None:
        model.matrix_world=Matrix.Translation(origin)@Matrix.Scale(scale,4)@model.matrix_world
bpy.data.texts.new("ATTRIBUTION").write(json.dumps(spec,indent=2))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(output.with_suffix(".blend").resolve()),compress=True)
bpy.ops.export_scene.gltf(filepath=str(output.resolve()),export_format="GLB",export_yup=True)
