"""Calibrate the independent OpenX Model 3 master to Tesla's reference wheelbase."""
import argparse
from pathlib import Path
import re

import bpy

ROOT = Path(__file__).resolve().parents[1]
AXLE_TARGET = 2.875
WHEEL_GROUPS = re.compile(r"Grp_Wheel_([01])_[01]$")


def ease(value):
    t = min(max(value, 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def build(source, master, output):
    bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False, use_scripts=False)
    roots = [obj for obj in bpy.context.scene.objects if WHEEL_GROUPS.fullmatch(obj.name)]
    if len(roots) != 4:
        raise ValueError("Expected four independently named wheel root assemblies")
    centers = {axle: sum(obj.matrix_world.translation.x for obj in roots
                         if WHEEL_GROUPS.fullmatch(obj.name)[1] == axle) / 2
               for axle in ("0", "1")}
    original = centers["0"] - centers["1"]
    inset = (original - AXLE_TARGET) * 0.5
    if not 0 < inset < 0.05:
        raise ValueError("The master axle positions do not match the reference asset")

    # Move the assemblies (including calipers) and smoothly transition the nearby
    # wheel openings. The bumpers, windshield and rest of the body stay fixed.
    body = bpy.data.objects["Body"]
    inverse = body.matrix_world.inverted()
    for vertex in body.data.vertices:
        point = body.matrix_world @ vertex.co
        side_weight = ease((abs(point.y) - .64) / .17)
        height_weight = 1.0 - ease((point.z - .69) / .22)
        for axle, sign in (("0", -1), ("1", 1)):
            longitudinal = 1.0 - ease((abs(point.x - centers[axle]) - .33) / .34)
            point.x += sign * inset * side_weight * height_weight * longitudinal
        vertex.co = inverse @ point
    for obj in roots:
        shift = -inset if WHEEL_GROUPS.fullmatch(obj.name)[1] == "0" else inset
        transform = obj.matrix_world.copy()
        transform.translation.x += shift
        obj.matrix_world = transform
    bpy.context.view_layer.update()
    actual = (max(obj.matrix_world.translation.x for obj in roots)
              - min(obj.matrix_world.translation.x for obj in roots))
    if abs(actual - AXLE_TARGET) > .0002:
        raise ValueError(f"Export wheelbase {actual:.6f} differs from {AXLE_TARGET}")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(master))
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                             export_cameras=False, export_lights=False, export_animations=False)
    print(f"MODEL3_WHEELBASE before={original:.6f} calibrated={actual:.6f}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT / "assets/models/source_blend/vehicles/model3_2017_openx.blend")
    parser.add_argument("--master", type=Path, default=ROOT / "assets/models/source_blend/vehicles/model3_2017_calibrated.blend")
    parser.add_argument("--output", type=Path, default=ROOT / "assets/vehicles/models/model3_v10_near.glb")
    args = parser.parse_args()
    build(args.source, args.master, args.output)
