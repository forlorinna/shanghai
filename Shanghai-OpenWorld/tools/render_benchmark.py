#!/usr/bin/env python3
"""Render the fixed Godot camera suite on an X server and make a matched comparison sheet."""
import argparse
import json
from pathlib import Path
import subprocess
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[1]

def contact_sheet(folder):
    shots=sorted(folder.glob("*.png"))
    cols=3
    width,height=320,180
    sheet=Image.new("RGB",(cols*(width+8),((len(shots)+cols-1)//cols)*(height+25)),"#13202b")
    pen=ImageDraw.Draw(sheet)
    for i,path in enumerate(shots):
        x=(i%cols)*(width+8)
        y=(i//cols)*(height+25)
        with Image.open(path) as image:
            sheet.paste(image.resize((width,height), Image.Resampling.LANCZOS),(x,y))
        pen.text((x+4,y+height+4),path.stem,fill="white")
    sheet.save(folder.parent/"contact-sheet.jpg",quality=85)
    before,after=[folder/f"25-{mode}.png" for mode in ("performance","reality")]
    if before.exists() and after.exists():
        with Image.open(before) as base, Image.open(after) as upgrade:
            comparison=Image.new("RGB",(base.width*2,base.height+32),"#13202b")
            comparison.paste(base,(0,32))
            comparison.paste(upgrade,(base.width,32))
            pen=ImageDraw.Draw(comparison)
            pen.text((12,10),"Performance World",fill="white")
            pen.text((base.width+12,10),"Reality World",fill="white")
            comparison.save(folder.parent/"comparison.png")

def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output",type=Path,default=ROOT/"builds/reality-v2/screenshots")
    cli.add_argument("--renderer",choices=["gl_compatibility","mobile","forward_plus"],default="gl_compatibility")
    cli.add_argument("--resolution",default="960x540")
    cli.add_argument("--only",default="")
    cli.add_argument("--sheet-only",action="store_true")
    args=cli.parse_args()
    if not args.sheet_only:
        subprocess.run([str(ROOT/"tools/godot.sh"),"--rendering-method",args.renderer,
            "--resolution",args.resolution,"--audio-driver","Dummy","--script","tests/render_reality.gd","--",
            str(args.output.resolve()),args.only],cwd=ROOT,check=True,timeout=330)
    entries=json.loads((args.output/"metrics.json").read_text())
    if not args.only and len(entries)!=26:
        raise SystemExit(f"Expected 26 documented benchmark frames, got {len(entries)}")
    contact_sheet(args.output)

if __name__=="__main__":
    main()
