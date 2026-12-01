"""Compare exterior studies against one uniformly registered right-side drawing."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from check_l494_five_views import VIEWS


WHEELBASE = 2.92354
DRAWING_FRONT, DRAWING_REAR, DRAWING_FLOOR = 446.5, 121.5, 208
FRONT_AXLE = 1.609
ORTHO_WIDTH, AIM_Z = 5.61, .88


def compare(model_image, output):
    image = Image.open(model_image).convert("RGBA")
    width, height = image.size
    metres_per_pixel = WHEELBASE / (DRAWING_FRONT-DRAWING_REAR)
    scale = ORTHO_WIDTH/width
    source_x = np.rint(DRAWING_FRONT + ((np.arange(width)+.5-width/2)*scale-FRONT_AXLE)/metres_per_pixel).astype(int)
    source_y = np.rint(DRAWING_FLOOR - (AIM_Z-(np.arange(height)+.5-height/2)*scale)/metres_per_pixel).astype(int)
    reference = Image.new("L", (541, 288))
    ImageDraw.Draw(reference).polygon(VIEWS["right"][-1],fill=255)
    ref_mask = np.asarray(reference)[np.clip(source_y,0,287)[:,None],np.clip(source_x,0,540)[None,:]] == 255
    ref_mask &= ((source_x>=0)&(source_x<541))[None,:] & ((source_y>=0)&(source_y<288))[:,None]
    model = image.getchannel("A").point(lambda x: 255 if x>127 else 0)
    ImageDraw.floodfill(model,(0,0),127)
    candidate = np.asarray(model)!=127
    overlap = ref_mask & candidate
    union = ref_mask | candidate
    colors = np.full((*ref_mask.shape,3),248,dtype=np.uint8)
    colors[ref_mask&~candidate] = (197,80,48)
    colors[candidate&~ref_mask] = (66,117,183)
    colors[overlap] = (78,92,106)
    result = {
        "iou": round(float(overlap.sum()/union.sum()),5),
        "target": .95,
        "reference": "GetOutlines right-side low-resolution raster, manual outline; interrupted lower edge of one tyre",
        "input_render": model_image.name,
        "scale_m_per_raster_pixel": metres_per_pixel,
        "render_ortho_width_m": ORTHO_WIDTH,
        "render_aim_height_m": AIM_Z,
        "raster_datum": {"front_axle_x":DRAWING_FRONT, "rear_axle_x":DRAWING_REAR, "floor_y":DRAWING_FLOOR},
        "pixels": [width,height],
        "axes": "Uniform scale based on wheel spacing. No height fit, longitudinal warp or per-image registration.",
        "legend": {"red":"reference only", "blue":"Blender only", "graphite":"overlap"},
    }
    output.mkdir(parents=True,exist_ok=True)
    Image.fromarray(colors).save(output/"side-overlap.png")
    (output/"side-screen.json").write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps(result,ensure_ascii=False))


if __name__ == "__main__":
    arguments=argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("right_ortho",type=Path)
    arguments.add_argument("destination",type=Path)
    args=arguments.parse_args()
    compare(args.right_ortho,args.destination)
