#!/usr/bin/env python3
"""Measure exported landmark GLBs and test SWFC aperture rays in Blender."""
import json
import sys
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
BUILDINGS = {"jinmao": 420.5, "swfc": 492, "shanghai": 632, "pearl": 468, "waibaidu_v9": None}
# (x start, x end, height, whether a ray should hit solid geometry).
RAYS = [
    (-10, -10, 462, False), (-5, 3, 459, False), (0, 0, 454, False),
    (4, -4, 467, False), (9, 9, 472, False), (5, -6, 470, False),
    (-8, 5, 466, False), (0, 0, 429, True), (0, 0, 488, True),
    (-31, -31, 467, True), (31, 31, 467, True),
]


def run(output):
    measurements = []
    for key, reference in BUILDINGS.items():
        for lod in (("near", "mid", "far") if key == "swfc" else ("near", "far")):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            path = ROOT / "assets/models/landmarks" / f"{key}_{lod}.glb"
            bpy.ops.import_scene.gltf(filepath=str(path))
            vertices = []
            triangles = 0
            for obj in bpy.context.scene.objects:
                if obj.type != "MESH":
                    continue
                obj.data.calc_loop_triangles()
                vertices.extend(obj.matrix_world @ v.co for v in obj.data.vertices)
                triangles += len(obj.data.loop_triangles)
            mins = [min(v[i] for v in vertices) for i in range(3)]
            maxs = [max(v[i] for v in vertices) for i in range(3)]
            measurement = {"asset": path.relative_to(ROOT).as_posix(), "triangles": triangles,
                           "min_xyz_blender": mins, "max_xyz_blender": maxs,
                           "reference_height_m": reference,
                           "model_top_delta_m": maxs[2]-reference if reference else None}
            if key == "swfc":
                rays = []
                graph = bpy.context.evaluated_depsgraph_get()
                for x0,x1,z,solid in RAYS:
                    start,end = Vector((x0,-65,z)),Vector((x1,65,z))
                    hit,*_ = bpy.context.scene.ray_cast(graph,start,(end-start).normalized(), distance=(end-start).length)
                    rays.append({"start": list(start), "end": list(end), "expected_hit":solid,
                                 "hit":hit, "pass":hit == solid})
                measurement["aperture_rays"] = rays
            measurements.append(measurement)
    Path(output).write_text(json.dumps(measurements, indent=2)+"\n")
    failures = sum(not ray["pass"] for model in measurements for ray in model.get("aperture_rays", []))
    print("MODELS", len(measurements), "SWFC_RAY_FAILURES", failures)


if __name__ == "__main__":
    run(sys.argv[sys.argv.index("--")+1])
