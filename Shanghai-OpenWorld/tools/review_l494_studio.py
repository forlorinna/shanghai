"""Render the editable L494 master with a real photography-studio HDRI."""
import argparse
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def aim(obj,target):
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()


def strip(name,where,target,power,width,length):
    data=bpy.data.lights.new(name,"AREA")
    data.shape="RECTANGLE"
    data.size=width
    data.size_y=length
    data.energy=power
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    obj.location=where
    aim(obj,target)


def render(hdri,destination,views):
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    scene.cycles.samples=24
    scene.cycles.use_denoising=False
    scene.render.resolution_x=740
    scene.render.resolution_y=480
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    scene.render.film_transparent=False
    scene.view_settings.view_transform="AgX"

    world=bpy.data.worlds.new("Photographed Studio Small 09")
    scene.world=world
    world.use_nodes=True
    environment=world.node_tree.nodes.new("ShaderNodeTexEnvironment")
    environment.image=bpy.data.images.load(str(hdri))
    bg=world.node_tree.nodes.get("Background")
    bg.inputs["Strength"].default_value=.65
    world.node_tree.links.new(environment.outputs["Color"],bg.inputs["Color"])
    strip("Long white upper reflection card",(0,0,5.50),(0,0,0),950,6.2,1.9)
    strip("Driver-side softbox",(0,4,2.7),(0,0,1.0),460,5.9,1.35)
    strip("Passenger edge softbox",(-.4,-3.9,2.8),(0,0,1.),350,4.6,1.2)
    floor=bpy.data.materials.new("Neutral studio paper")
    floor.diffuse_color=(.31,.31,.31,1)
    floor.use_nodes=True
    shader=floor.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(.28,.28,.28,1)
    shader.inputs["Roughness"].default_value=.43
    bpy.ops.mesh.primitive_plane_add(size=60,location=(0,0,-.008))
    bpy.context.object.data.materials.append(floor)

    camera=bpy.data.objects.new("Vehicle photography camera",bpy.data.cameras.new("Vehicle photography lens"))
    bpy.context.collection.objects.link(camera)
    scene.camera=camera
    camera.data.lens=54
    for name,position,target in [
        ("front",(8.3,0,1.38),(0,0,.89)),
        ("rear",(-8.3,0,1.34),(0,0,.91)),
        ("side",(0,-10.5,1.29),(0,0,.87)),
        ("front-three-quarter",(6.7,6.1,2.05),(.12,0,.84)),
        ("rear-three-quarter",(-6.9,6.0,2.00),(-.10,0,.85)),
        ("top",(.001,0,10.6),(0,0,.4)),
        ("front-detail",(3.58,-1.28,1.42),(2.24,-.50,.94)),
        ("rear-detail",(-3.58,-1.27,1.42),(-2.11,-.46,1.04)),
    ]:
        if views and name not in views:
            continue
        camera.location=position
        aim(camera,target)
        scene.render.filepath=str(destination/f"{name}.png")
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("hdri",type=Path)
    p.add_argument("destination",type=Path)
    p.add_argument("--view",action="append")
    a=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    a.destination.mkdir(parents=True,exist_ok=True)
    render(a.hdri,a.destination,a.view)
