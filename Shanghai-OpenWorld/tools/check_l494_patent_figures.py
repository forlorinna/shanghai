"""Inspect registration consistency across JLR's US D718,188 design figures."""
import argparse
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

import numpy as np
from scipy import ndimage
from PIL import Image, ImageFilter


# Boxes use the 760px-high page for both end views and 900px-wide
# landscape pages for the right and top views, uniformly resized.
CROPS = {
    "front": ("ends", (145,109,447,346)),
    "rear": ("ends", (146,399,447,658)),
    "right": ("right", (102,205,750,457)),
    "top": ("top", (112,192,754,495)),
}
# Estimated centres read on the patent illustration at tyre level. Their
# independent calibration uses the US brochure distances and is diagnostic.
HORIZONTAL_DATUMS = {
    "front": ((178.,413.), 1689.1, "front wheel track"),
    "rear": ((178.,412.), 1684.02, "rear wheel track"),
    "right": ((236.,635.), 2923.54, "wheelbase"),
}


def outline(page, box):
    cropped = page.crop(box)
    # Join the patent's fine stipple; then fill closed holes such as white rims.
    dark = cropped.point(lambda pixel: 255 if pixel < 196 else 0)
    closed = np.array(dark.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))) != 0
    labels, _ = ndimage.label(closed)
    counts = np.bincount(labels.ravel())
    counts[0] = 0
    if not np.any(counts):
        raise ValueError(f"No illustration in {box}")
    return ndimage.binary_fill_holes(labels==np.argmax(counts))


def inspect(pages, output):
    output.mkdir(parents=True, exist_ok=True)
    result = {"patent":"US D718,188 S1, figures 11–14", "views":{}}
    for name, (sheet, box) in CROPS.items():
        image = pages[sheet]
        mask = outline(image, box)
        indexes = np.argwhere(mask)
        low = indexes.min(axis=0)
        high = indexes.max(axis=0)
        w, h = int(high[1]-low[1]+1), int(high[0]-low[0]+1)
        info = {"bounds_in_resized_page_px":[int(low[1])+box[0],int(low[0])+box[1],
                                         int(high[1])+box[0],int(high[0])+box[1]],
                "mask_width_px":w,"mask_height_px":h}
        if name in HORIZONTAL_DATUMS:
            (x0, x1), length, datum = HORIZONTAL_DATUMS[name]
            scale = length/(x1-x0)
            info.update({"datum":datum,"datum_x_px":[x0,x1],"mm_per_pixel":round(scale,4),
                         "inferred_width_mm":round(w*scale,1),"inferred_height_mm":round(h*scale,1)})
        result["views"][name]=info
        Image.fromarray(np.uint8(mask)*255).save(output/f"patent-{name}-mask.png")
    result["limitation"] = ("Figures are labelled design views, with no dimensional scale. "
                             "Track anchors on the stippled tyres are estimates. "
                             "Inferred front and rear heights differ, so this check does not certify a physical contour.")
    (output/"patent-registration.json").write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps(result))


def read_figures(pdf):
    with TemporaryDirectory() as scratch:
        path = Path(scratch)
        subprocess.run(["pdfimages", "-f", "11", "-l", "13", str(pdf), str(path/"figure")],check=True)
        pages = {}
        for i,name in enumerate(("right","ends","top")):
            image = Image.open(path/f"figure-{i:03}.pbm").convert("L")
            if name != "ends":
                image = image.rotate(-90,expand=True)
            image.thumbnail((900,760))
            pages[name] = image
        return pages


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("patent_pdf", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    inspect(read_figures(args.patent_pdf),args.output)
