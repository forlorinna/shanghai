"""Verify delivered SWFC LOD dimensions and bidirectional crown clearance in Blender."""
from argparse import ArgumentParser
import hashlib
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def inspect(source):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    tower_objects = [obj for obj in bpy.context.scene.objects
                     if obj.type=="MESH" and not obj.name.startswith("SWFCPodium")]
    positions = [obj.matrix_world @ vertex.co for obj in tower_objects for vertex in obj.data.vertices]
    base = [vertex for vertex in positions if abs(vertex.z) < .001]
    top = max(p.z for p in positions)
    square_side = []
    for side in [1,-1]:
        stations = [(p.x+p.y*side)*2**-.5 for p in base]
        square_side.append(max(stations)-min(stations))
    measured = []
    graph = bpy.context.evaluated_depsgraph_get()
    for x,z,expected in [(0,458,False), (23,450,False),(-27,469,False),
                         (0,442,True),(0,474,True),(31,463,True),(-32,465,True),
                         (0,160,True)]:
        for sign in [-1,1]:
            result = bpy.context.scene.ray_cast(graph,Vector((x,-sign*58,z)),Vector((0,sign,0)),distance=116.)
            measured.append({"horizontal_x_m":x,"height_m":z,"direction":sign,
                             "expected_hit":expected,"hit":result[0]})
    all_meshes = [obj for obj in bpy.context.scene.objects if obj.type=="MESH"]
    for obj in all_meshes:
        obj.data.calc_loop_triangles()
    triangles = sum(len(obj.data.loop_triangles) for obj in all_meshes)
    assert abs(top-492.) < .01
    assert all(abs(s-58.) < .08 for s in square_side)
    assert all(ray["expected_hit"]==ray["hit"] for ray in measured), measured
    return {"asset":source.name,"triangles":triangles,"crest_m":top,
            "base_square_sides_m":square_side,
            "sha256":hashlib.sha256(source.read_bytes()).hexdigest(),
            "rays":measured}


if __name__=="__main__":
    parser=ArgumentParser(description=__doc__)
    parser.add_argument("model_folder", type=Path)
    parser.add_argument("report", type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    lods=[inspect(args.model_folder / f"swfc_{lod}.glb") for lod in ("near","mid","far")]
    assert lods[0]["triangles"] > lods[1]["triangles"] > lods[2]["triangles"]
    args.report.write_text(json.dumps({"blender":bpy.app.version_string,"models":lods},indent=2)+"\n")
    print("SWFC_BLENDER_PASS",len(lods),"LODs",sum(len(lod["rays"]) for lod in lods),"rays",
          [lod["triangles"] for lod in lods])
