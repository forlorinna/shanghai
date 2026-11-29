#!/usr/bin/env python3
"""Package Godot frame captures, isolated lighting tests and model statistics."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
build = root / "builds/v0.8"
screens = build / "screenshots"
comparison = build / "comparison"
baseline = comparison / "v07-geometry"
rows = [
    ("Street, same hour", root/"builds/v0.7/screenshots/01-street.png",screens/"12-matched-street.png"),
    ("Pearl Tower, geometry only",baseline/"04-pearl-near.png",screens/"04-pearl-near.png"),
    ("Shanghai Tower, geometry only",baseline/"08-glass.png",screens/"08-glass.png"),
    ("SWFC roof, geometry only",baseline/"11-rooftop.png",screens/"11-rooftop.png"),
]
w, h = 630, 354
canvas = Image.new("RGB",(2*w+24,(h+29)*len(rows)+36),"#101921")
draw = ImageDraw.Draw(canvas)
draw.text((12,10),"V0.7", fill="#ffffff")
draw.text((w+14,10),"V0.8", fill="#ffffff")
for i,(title,before,after) in enumerate(rows):
    y = 28+i*(h+29)
    for x,file in zip((12,w+14),(before,after)):
        with Image.open(file) as image:
            canvas.paste(image.convert("RGB").resize((w,h),Image.Resampling.LANCZOS),(x,y))
    draw.text((12,y+h+5),title,fill="#e1e7e9")
canvas.save(comparison/"V07-V08-comparison.png",optimize=True)
output = build / "Shanghai-OpenWorld-v0.8.0-screenshots.zip"
with ZipFile(output,"w",ZIP_DEFLATED) as archive:
    archive.write(root/"docs/V08-VISUAL-REPORT.md","VISUAL-REPORT.md")
    archive.write(build/"model-stats.json","model-stats.json")
    archive.write(rows[0][1],"comparison/v07-street.png")
    for folder in (screens,comparison,build/"lighting",build/"mobile-screenshots"):
        for file in sorted(folder.rglob("*")):
            if file.suffix in (".png",".json"):
                archive.write(file,file.relative_to(build))
with ZipFile(output) as archive:
    assert archive.testzip() is None
