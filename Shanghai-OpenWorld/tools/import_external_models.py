"""Import a license-reviewed local GLB, FBX or OBJ as an editable Blender file."""
import argparse
import sys
from pathlib import Path
import bpy

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("model", type=Path)
parser.add_argument("source", type=Path)
parser.add_argument("--attribution", required=True, type=Path)
args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
if not args.attribution.read_text(encoding="utf-8").strip():
    parser.error("Provide the source URL, author and license in the attribution file")
bpy.ops.wm.read_factory_settings(use_empty=True)
model=str(args.model.resolve())
match args.model.suffix.lower():
    case ".glb" | ".gltf":
        bpy.ops.import_scene.gltf(filepath=model)
    case ".fbx":
        bpy.ops.import_scene.fbx(filepath=model)
    case ".obj":
        bpy.ops.wm.obj_import(filepath=model)
    case _:
        parser.error("Expected GLB, glTF, FBX or OBJ")
bpy.data.texts.new("ATTRIBUTION").write(args.attribution.read_text(encoding="utf-8"))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(args.source.resolve()),compress=True)
