#!/usr/bin/env python3
"""Render paired orthographic model views from an exported project GLB."""
import argparse
from pathlib import Path
import sys
import math

import bpy
from mathutils import Vector


def aim(obj, center):
    obj.rotation_euler = (Vector(center) - obj.location).to_track_quat('-Z', 'Y').to_euler()


def render(source, output, directions, height=492, samples=12):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.world = bpy.data.worlds.new("Neutral inspection lighting")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes['Background'].inputs['Color'].default_value = (.33,.42,.57,1)
    scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value = .55
    scene.view_settings.view_transform = 'AgX'
    camera_data = bpy.data.cameras.new("Fixed metre-scale orthographic reference")
    camera_data.type = 'ORTHO'
    camera_data.clip_end = 2500
    camera = bpy.data.objects.new("Camera",camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    sun = bpy.data.lights.new("Sun","SUN")
    sun.energy = 2.0
    lamp = bpy.data.objects.new("Sun",sun)
    scene.collection.objects.link(lamp)
    lamp.location = (180,-320,630)
    aim(lamp,(0,0,155))
    output.mkdir(parents=True,exist_ok=True)
    scene.render.image_settings.file_format = 'PNG'
    scene.render.resolution_percentage = 100
    for label in directions:
        scene.render.resolution_x,scene.render.resolution_y = (440,680)
        if label == "crown":
            camera.location = (65,-140,height+45)
            camera_data.ortho_scale = 114
            aim(camera,(0,0,height-27))
            scene.render.resolution_x,scene.render.resolution_y = (540,440)
        elif label == "entry":
            camera.location = (45,-120,1.7)
            camera_data.ortho_scale = 88
            aim(camera,(0,0,17))
            scene.render.resolution_x,scene.render.resolution_y = (540,440)
        elif label == "roof":
            camera.location = (0,0,850)
            camera_data.ortho_scale = 114
            camera.rotation_euler = (0.0,0.0,0.0)
            scene.render.resolution_x,scene.render.resolution_y = (540,440)
        else:
            angle = int(label)*math.pi/4
            camera.location = (math.sin(angle)*820,-math.cos(angle)*820,246)
            camera_data.ortho_scale = 560
            aim(camera,(0,0,246))
        scene.render.filepath = str(output/f"{label}.png")
        bpy.ops.render.render(write_still=True)
        print(f"BLENDER_RENDER {label} {scene.render.filepath}", flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument("glb", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("directions", nargs="+")
    parser.add_argument("--height", type=float, default=492.0)
    parser.add_argument("--samples", type=int, default=12)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    render(args.glb,args.output,args.directions,args.height,args.samples)
