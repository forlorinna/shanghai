"""Attach private, metrically registered 2D guides to a saved L494 master.

Run with Blender after check_l494_five_views.py --guides. The generated
review file links the original-source crops, which stay outside the game.
"""
import argparse
import json
from pathlib import Path
import sys

import bpy
from mathutils import Matrix

AXES = {
    "front": ((0,1,0),(0,0,1),(1,0,0)),
    "rear": ((0,-1,0),(0,0,1),(-1,0,0)),
    "left": ((-1,0,0),(0,0,1),(0,1,0)),
    "right": ((1,0,0),(0,0,1),(0,-1,0)),
    "top": ((-1,0,0),(0,1,0),(0,0,-1)),
}


def attach_guides(guides):
    collection=bpy.data.collections.new("Local OEM / Outlines orthographic guides")
    collection.hide_render=True
    bpy.context.scene.collection.children.link(collection)
    for item in json.loads((guides/"guide-registration.json").read_text()):
        name=item["view"]
        plane=bpy.data.objects.new(f"{name.title()} calibrated reference",None)
        collection.objects.link(plane)
        plane.empty_display_type="IMAGE"
        plane.data=bpy.data.images.load(str(guides/item["file"]),check_existing=True)
        w,h=plane.data.size
        cx,cy=item["origin_px"]
        mx,my=item["metres_per_px"]
        plane.empty_display_size=max(w,h)*mx
        plane.scale.y=my/mx
        plane.empty_image_offset=(-cx/w,cy/h-1)
        plane.empty_image_depth="BACK"
        plane.use_empty_image_alpha=True
        plane.color=(1,1,1,.38)
        plane.show_empty_image_perspective=False
        plane.rotation_euler=Matrix(AXES[name]).transposed().to_euler()
        plane.location=(0,0,-.012) if name=="top" else (0,0,0)
        plane.hide_render=True
        plane["guide_source"]=item["source"]
        plane["guide_is_photographic"]=name!="right"


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("guides",type=Path)
    p.add_argument("destination",type=Path)
    args=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    attach_guides(args.guides)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.destination),compress=True)
