"""Blender CLI: blender -b source.blend -P tools/generate_lod.py -- low.glb .35."""
import sys
from pathlib import Path
import bpy

args=sys.argv[sys.argv.index("--")+1:]
ratio=float(args[1])
if not 0.0 < ratio < 1.0:
    raise ValueError("LOD ratio must lie between 0 and 1")
for item in bpy.context.scene.objects:
    if item.type == "MESH" and len(item.data.polygons)>30:
        modifier=item.modifiers.new("LOD reduction","DECIMATE")
        modifier.ratio=ratio
bpy.ops.export_scene.gltf(filepath=str(Path(args[0]).resolve()),export_format="GLB",
                          export_apply=True,export_cameras=False,export_lights=False)
