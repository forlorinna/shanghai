"""Inspect a licensed vehicle master and export a test GLB with Blender 5 bpy."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

import bpy
from mathutils import Vector


def convert(source, target, addon_path):
    if bpy.app.version < (5, 0, 0):
        raise SystemExit("Run with Blender 5 bpy")
    bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False, use_scripts=False)
    objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not objects:
        raise SystemExit("The master does not contain any mesh")
    points = [obj.matrix_world @ Vector(p) for obj in objects for p in obj.bound_box]
    extent = [round(max(p[i] for p in points)-min(p[i] for p in points), 4) for i in range(3)]
    meshes = []
    for obj in objects:
        obj.data.calc_loop_triangles()
        meshes.append({"name": obj.name, "triangles": len(obj.data.loop_triangles),
                       "materials": [slot.name for slot in obj.material_slots]})
    mcp = None
    if addon_path:
        spec = importlib.util.spec_from_file_location("verified_blender_mcp", str(addon_path))
        addon = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(addon)
        addon.register()
        try:
            server = addon.BlenderMCPServer(host="127.0.0.1",port=19889)
            info = server.get_scene_info()
            mcp = {"registered": True, "scene": info.get("name"), "objects": len(info.get("objects", []))}
        finally:
            addon.unregister()
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB",
                             export_cameras=False, export_lights=False, export_animations=False)
    with target.open("rb") as f:
        digest = hashlib.file_digest(f, "sha256").hexdigest()
    report = {"blender": bpy.app.version_string, "source_axes_extent_m": extent, "meshes": meshes,
              "blender_mcp_handler": mcp, "glb": target.name, "glb_sha256": digest}
    target.with_suffix(".json").write_text(json.dumps(report, ensure_ascii=False,indent=2)+"\n")
    print("V10_VEHICLE_CONVERTED", target, "meshes",len(meshes), "dimensions", extent)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("target", type=Path)
    parser.add_argument("--verified-mcp-addon", type=Path)
    args = parser.parse_args()
    convert(args.source,args.target,args.verified_mcp_addon)
