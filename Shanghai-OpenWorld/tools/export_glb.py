"""Blender CLI: blender -b source.blend -P tools/export_glb.py -- target.glb."""
import sys
from pathlib import Path
import bpy

target=Path(sys.argv[sys.argv.index("--")+1]).resolve()
if target.suffix.lower() != ".glb":
    raise ValueError("The export must have a .glb suffix")
bpy.ops.export_scene.gltf(filepath=str(target),export_format="GLB",export_yup=True,
                          export_tangents=True,export_cameras=False,export_lights=False)
