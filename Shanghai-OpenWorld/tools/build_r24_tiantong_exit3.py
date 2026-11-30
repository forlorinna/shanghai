"""Author Tiantong Road Exit 3 in metres without embedding reference photos."""

import json
from math import cos, sin, tau
from pathlib import Path
import sys

import bpy

from blender_landmarks import PALETTE, save_landmark


ROOT = Path(__file__).resolve().parents[1]
CONTROLS = ROOT / "assets/source_dossiers/S004-tiantong-exit3/controls.json"
MATERIALS = {
    "TTFlamedGranite": ("9c9c92", .02, .72),
    "TTStoneReturn": ("787c78", .03, .69),
    "TTWarmStone": ("b5a992", .02, .54),
    "TTStoneMortar": ("686d67", .02, .91),
    "TTCanopySteel": ("636d6d", .52, .34),
    "TTCanopyGlass": ("a7c9ca", .0, .24),
    "TTSlats": ("9e9986", .33, .45),
    "TTShutterHousing": ("7c8279", .20, .50),
    "TTSignBlack": ("232625", .04, .70),
    "TTLine12": ("277a72", .0, .47),
    "TTLine10": ("8b62a7", .0, .47),
    "TTLogoRed": ("a32b37", .06, .48),
    "TTLogoIvory": ("eae8e1", .03, .48),
    "TTGuide": ("a19c82", .03, .74),
    "TTBumper": ("252626", .02, .59),
    "TTStairNosing": ("525553", .10, .65),
    "TTLamp": ("f4f0dd", .0, .45),
}


def panels(mesh, x, y_min, y_max, z_min, z_max, material):
    rows = 6 if mesh.close else 2
    cols = 5 if mesh.close else 2
    for row in range(rows):
        height = (y_max - y_min) / rows
        for col in range(cols):
            depth = (z_max - z_min) / cols
            mesh.box(material, (x, y_min + height * (row + .5), z_min + depth * (col + .5)),
                     .038, height - .014, depth - .016)


def logo(mesh, x, y, z):
    points = 36 if mesh.close else 14
    for name, radius, plane in (("TTLogoIvory", .298, z), ("TTLogoRed", .264, z - .024)):
        mesh.face(name, *((x + radius*cos(tau*i/points), y + radius*sin(tau*i/points), plane)
                         for i in range(points)))
    strokes = [(-.189, -.07), (-.116, .045), (-.061, .045), (0, -.040),
               (.081, .067), (.161, .067), (.197, .111)]
    for (a, b), (c, d) in zip(strokes, strokes[1:]):
        mesh.beam("TTLogoIvory", (x+a, y+b, z-.035), (x+c, y+d, z-.035), .018, 6)


def ticket_facade(mesh, control):
    opening = control["opening_width_m"]
    top = control["opening_height_m"]
    half = opening / 2
    roof = control["roof_y"]
    near = control["front_of_canopy_z"]
    back = control["back_of_canopy_z"]
    canopy = control["canopy_half_width_m"]
    d = back - near
    # The station occupies the rear of a roofed forecourt attached to the city block.
    # The east side has a full-height return, the opposite is a lighter stone pier.
    mesh.box("TTStoneMortar", (canopy-.07, roof/2, (near+back)/2), .19, roof, d)
    panels(mesh, canopy-.170, .0, roof-.12, near, back, "TTFlamedGranite")
    mesh.box("TTWarmStone", (-canopy+.12, roof/2, near+.33), .62, roof, .72)
    mesh.box("TTWarmStone", (-canopy+.12, roof/2, back-.06), .62, roof, .47)
    mesh.box("TTStoneReturn", (-canopy+.42, 1.37, (near+back)/2), .085, 2.61, d)
    panels(mesh, -canopy+.48, .0, 2.6, near+.68, back, "TTWarmStone")
    for side in (-1, 1):
        mid = side * (half + canopy) / 2
        mesh.box("TTStoneMortar", (mid, roof*.5, back+.08), canopy-half, roof, .34)
        count = 6 if mesh.close else 2
        for row in range(count):
            height = roof/count
            mesh.box("TTFlamedGranite" if side==1 else "TTWarmStone",
                     (mid, height*(row+.5), back-.103), canopy-half-.017, height-.014, .05)
        mesh.box("TTStoneReturn", (side*(half+.105), top*.5, back+.36), .21, top, .55)
    mesh.box("TTStoneMortar", (0, (top+roof)/2, back+.12), opening, roof-top, .40)
    for row in range(4 if mesh.close else 2):
        mesh.box("TTFlamedGranite", (0, top+.125+row*.28, back-.097), opening-.016, .263, .06)
    # Raised open shutter is a short roll below the red logo and green message board.
    mesh.box("TTShutterHousing", (0, 2.556, back-.145), opening+.11, .265, .18)
    for index in range(7 if mesh.close else 2):
        mesh.box("TTSlats", (0, 2.448+index*.028, back-.242), opening-.03, .021, .033)
    mesh.box("TTSignBlack", (0, 3.027, back-.155), opening-.70, .216, .105)
    mesh.box("TTSignBlack", (0, 2.288, back+.625), opening-.136, .239, .097)
    mesh.box("TTLine10", (1.60, 2.29, back+.568), .139, .141, .014)
    mesh.box("TTLine12", (1.45, 2.29, back+.568), .139, .141, .014)
    logo(mesh, -2.34, 3.185, back-.180)

    # Deep rows of canopy glass, thin panel supports and the thicker outer I frame.
    bars = [-canopy, -2.24, -.74, .74, 2.24, canopy]
    for x in bars:
        width = .19 if abs(x)==canopy else .085
        mesh.box("TTCanopySteel", (x, roof-.085, (near+back)/2), width, .19, d)
        if mesh.close:
            mesh.box("TTCanopySteel", (x, roof-.184, (near+back)/2), width*1.12, .038, d)
    for z in (near, near+1.17, near+2.35, back):
        mesh.box("TTCanopySteel", (0, roof-.072, z), canopy*2.04, .19, .14)
    for left, right in zip(bars, bars[1:]):
        for start, end in ((near+.093,near+1.09),(near+1.243,near+2.27),(near+2.42,back-.077)):
            mesh.box("TTCanopyGlass", ((left+right)/2, roof+.015, (start+end)/2),
                     right-left-.086, .023, end-start)
    if mesh.close:
        for x in (-1.17,.04,1.19):
            mesh.beam("TTCanopySteel", (x,roof-.155,-.69), (x,2.998,-.69), .017, 7)
            mesh.box("TTLamp", (x, 2.953,-.69), .107, .088, .108)
        mesh.box("TTSignBlack", (2.08, 1.69, back-.143), .139, .299, .084)

    # Three real risers and a shallow public landing. Collision follows a smooth
    # accessible diagonal, with the visual nosings independent of movement.
    entrance_y = control["entrance_height_m"]
    stair_begin = -3.48
    span = .36
    stair_width = 6.30
    for index in range(3):
        y = -entrance_y + entrance_y * (index + 1) / 3
        z = stair_begin + span*(index+.5)
        mesh.box("TTFlamedGranite", (0, y-.082,z), stair_width,.164,span+.006)
        mesh.box("TTStairNosing", (0, y-.006,z-span*.47), stair_width+.014,.015,.05)
    mesh.box("TTFlamedGranite", (0,-.063,-1.20), stair_width,.122,2.40)
    if mesh.close:
        for i in range(11):
            for x in (-.12,-.04,.04,.12):
                mesh.lathe("TTGuide", x, -.37-.14*i, [(0,.018),(.006,.014)], 6)
        for i in range(25):
            mesh.lathe("TTGuide", (i-12)*.078, -2.08, [(0,.019),(.006,.014)], 6)

    # First leg under the open shutter. Open pedestrian/descent volume remains
    # independent from the visual return walls and stainless steel escalator beds.
    gradient = control["descent_drop_per_m"]
    for side in (-1, 1):
        x = side*(half+.007)
        mesh.face("TTStoneReturn",(x,-.12,.23),(x,-gradient*7.4,7.4),
                  (x,2.43-gradient*7.4,7.4),(x,2.43,.23))
        for rail_x in [side*1.66, side*.29]:
            for name,y,r in [("TTCanopySteel",.65,.055),("TTBumper",.77,.044)]:
                mesh.beam(name, (rail_x,y-gradient*2.1,2.1),(rail_x,y-gradient*7.65,7.65),r,9 if mesh.close else 5)
            if mesh.close:
                for z in (2.14,3.65,5.18,6.72):
                    local_y = -gradient*z
                    mesh.beam("TTCanopySteel",(rail_x,local_y,z),(rail_x,local_y+.605,z),.035,6)
    for x in (-1.09,1.09):
        mesh.beam("TTLamp",(x,2.16,.67),(x,2.32-gradient*7.0,7.0),.035,6)


def build(output_dir, reset_scene=True):
    controls = json.loads(CONTROLS.read_text())
    PALETTE.update(MATERIALS)
    output = Path(output_dir)
    if reset_scene:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    for lod in ("near", "far"):
        save_landmark("tiantong_exit3", lod, lambda m: ticket_facade(m, controls),
                      output/"metro", output/"source_blend", reset_scene=False)


if __name__ == "__main__":
    index = sys.argv.index("--")
    build(Path(sys.argv[index + 1]))
