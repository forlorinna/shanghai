"""Measure and render the exported L494 LODs in Blender, with identical cameras."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def setup():
    scene=bpy.context.scene
    scene.render.engine="BLENDER_WORKBENCH"
    scene.render.resolution_x=1000
    scene.render.resolution_y=620
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    scene.render.image_settings.color_mode="RGBA"
    scene.render.film_transparent=True
    scene.display.render_aa="16"
    scene.display.shading.light="STUDIO"
    scene.display.shading.color_type="MATERIAL"
    scene.display.shading.show_cavity=True
    scene.display.shading.cavity_type="BOTH"
    scene.view_settings.view_transform="Standard"
    camera=bpy.data.objects.new("Camera",bpy.data.cameras.new("Review orthographic"))
    scene.collection.objects.link(camera)
    scene.camera=camera
    camera.data.type="ORTHO"
    return scene,camera


def capture(scene,camera,out,point,target,size):
    camera.location=point
    camera.rotation_euler=(Vector(target)-camera.location).to_track_quat("-Z","Y").to_euler()
    camera.data.ortho_scale=size
    scene.render.filepath=str(out)
    bpy.ops.render.render(write_still=True)


def inventory():
    deps=bpy.context.evaluated_depsgraph_get()
    lo=[float("inf")]*3
    hi=[-float("inf")]*3
    triangles=0
    for item in bpy.context.scene.objects:
        if item.type!="MESH":
            continue
        evaluated=item.evaluated_get(deps)
        for corner in evaluated.bound_box:
            for i,v in enumerate(evaluated.matrix_world@Vector(corner)):
                lo[i]=min(lo[i],v)
                hi[i]=max(hi[i],v)
        evaluated.data.calc_loop_triangles()
        triangles+=len(evaluated.data.loop_triangles)
    wheels={}
    for item in bpy.context.scene.objects:
        if item.name.startswith("Grp_Wheel_Steering_Rotating_"):
            wheels[item.name]=list(item.matrix_world.translation)
    return {"extents_m":[round(b-a,5) for a,b in zip(lo,hi)],"bounds":[lo,hi],"triangle_total":triangles,"axle_points":wheels}


def review(models,out):
    out.mkdir(parents=True,exist_ok=True)
    assembly={}
    for lod in ("near","middle","traffic"):
        path=models/f"rrs_l494_exterior_{lod}.glb"
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(path))
        assembly[lod]={"sha256":sha256(path.read_bytes()).hexdigest(),**inventory()}
        s,c=setup()
        capture(s,c,out/f"{lod}-three-quarter.png",(7,6,3.25),(0,0,.85),5.62)
        if lod!="near":
            continue
        for name,position,aim,scale in [
            ("front",(8,0,1.025),(0,0,1.025),3.34),
            ("rear",(-8,0,1.025),(0,0,1.025),3.34),
            ("side",(0,8,.88),(0,0,.88),5.61),
            ("right",(0,-8,.88),(0,0,.88),5.61),
            ("top",(0,-.001,10),(0,0,.8),5.61),
        ]:
            capture(s,c,out/f"{name}.png",position,aim,scale)
        for mesh in bpy.context.scene.objects:
            if mesh.type=="MESH" and any(t in mesh.name for t in ("outer","wing","hood","bonnet","roof","bumper skin","tailgate and valance")):
                wire=mesh.modifiers.new("Surface topology presentation","WIREFRAME")
                wire.thickness=.0021
                wire.use_even_offset=False
            elif mesh.type=="MESH" and any(t in mesh.name for t in ("glass","lamp","assembly","door pull","reflector","fastening")):
                mesh.hide_render=True
        s.display.shading.color_type="SINGLE"
        s.display.shading.single_color=(.67,.72,.81)
        capture(s,c,out/"wire.png",(7,6,3.25),(0,0,.85),5.62)
    (out/"glb-audit.json").write_text(json.dumps(assembly,indent=2)+"\n",encoding="utf-8")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("models",type=Path)
    p.add_argument("output",type=Path)
    a=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    review(a.models,a.output)
