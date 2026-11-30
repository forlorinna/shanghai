"""Compare the L494 p60 side image and an orthographic Blender alpha render.

The brochure image is a projected photograph, so this is a screening metric.
It does not certify dimensions or the reconstructed exterior surfaces.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def compare(brochure, rendered, output):
    reference = Image.open(brochure).convert("RGB").resize((1600, 1152))
    source = np.asarray(reference, dtype=float)
    model = Image.open(rendered).convert("RGBA")
    scale_x = 2.92354 / (465.5 - 191.0)
    scale_z = 1.78054 / (382.0 - 219.0)
    # Translation and scaling are locked to the two axle positions and the roof/ground references.
    x = np.linspace(2.68, -2.68, 1000)
    z = np.linspace(1.96, -.025, 380)
    px_x = np.clip(np.rint(191 + (1.609 - x) / scale_x).astype(int), 0, 1599)
    px_y = np.clip(np.rint(382 - z / scale_z).astype(int), 0, 1151)
    grey = np.min(source[px_y[:,None],px_x[None,:],:],axis=2)
    part = grey < 228
    shadow_off_wheels = ((px_y[:,None] > 362)
                         & (abs(px_x[None,:]-191)>38)
                         & (abs(px_x[None,:]-465.5)>38))
    part &= ~shadow_off_wheels
    # A threshold can leave holes where the clearcoat catches the studio light.
    def fill_open_outline(mask):
        binary = Image.fromarray((mask*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
        ImageDraw.floodfill(binary,(0,0),127)
        return np.asarray(binary) != 127
    known = fill_open_outline(part) & ~shadow_off_wheels
    coord_x = np.clip(np.rint(model.width*(.5-x/5.61)).astype(int),0,model.width-1)
    coord_y = np.clip(np.rint(model.height*.5-(z-.88)*model.width/5.61).astype(int),0,model.height-1)
    measured = fill_open_outline(np.asarray(model.getchannel("A"))[coord_y[:,None],coord_x[None,:]] > 100)
    common = known & measured
    union = known | measured
    palette = np.full((*union.shape,3),248,dtype=np.uint8)
    palette[known & ~measured]=(194,76,43)
    palette[measured & ~known]=(63,116,191)
    palette[common]=(86,99,107)
    overlay = Image.fromarray(palette)
    output.mkdir(parents=True,exist_ok=True)
    overlay.save(output/"side-screening.png")
    stats={"side_corrected_projection_iou":round(float(common.sum()/union.sum()),4),
           "correspondence":"Brochure p60 side image and Blender orthographic alpha; wheel centres and height used for registration.",
           "limitations":"Source projection, photo segmentation, shadows and ground differ. This value does not verify production surface tolerance.",
           "legend":{"clay_gray":"overlap","orange":"brochure only","blue":"model only"}}
    (output/"side-screening.json").write_text(json.dumps(stats,indent=2)+"\n")
    print(stats)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("brochure",type=Path)
    p.add_argument("render",type=Path)
    p.add_argument("output",type=Path)
    a=p.parse_args()
    compare(a.brochure,a.render,a.output)
