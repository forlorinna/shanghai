"""Derive the IONIQ 5 traffic mesh from the licensed runtime export.

Run with Blender in background mode. Preserve wheel pivots and exterior
material slots while removing parts that cannot be seen through the tinted glazing.
"""
import sys
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = ROOT / "assets/vehicles/models/ioniq5_v10.glb"
DEFAULT_TARGET = ROOT / "assets/vehicles/models/ioniq5_v10_traffic.glb"


def triangle_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def build(source, target):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    excluded_prefixes = ("Brake_Caliper", "Interior_", "Steering_Wheel")
    bpy.ops.object.select_all(action="DESELECT")
    count = 0
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        if obj.name.startswith(excluded_prefixes):
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        triangles = triangle_count(obj)
        if triangles > 500:
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            modifier = obj.modifiers.new("Traffic mesh simplification", "DECIMATE")
            modifier.ratio = 0.38
            bpy.ops.object.modifier_apply(modifier=modifier.name)
            obj.select_set(False)
        count += triangle_count(obj)
    for material in bpy.data.materials:
        if "glass" not in material.name.lower() or not material.node_tree:
            continue
        for node in material.node_tree.nodes:
            if node.type == "BSDF_PRINCIPLED":
                node.inputs["Alpha"].default_value = 1.0
                node.inputs["Base Color"].default_value = (0.024, 0.041, 0.057, 1.0)
                node.inputs["Roughness"].default_value = 0.24
                node.inputs["Transmission Weight"].default_value = 0.0
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_animations=False)
    print(f"IONIQ_TRAFFIC triangles={count} path={target}")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    build(Path(args[0]) if args else DEFAULT_SOURCE, Path(args[1]) if len(args) > 1 else DEFAULT_TARGET)
