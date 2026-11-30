"""Create the public facade and the unobstructed first descent at Exit 2."""
import json
from math import cos, pi, sin
from pathlib import Path
import sys

import bpy

from blender_landmarks import PALETTE, save_landmark

ROOT = Path(__file__).resolve().parents[1]
CONTROLS = ROOT / "assets/source_dossiers/S003-pudong14-exit2/controls.json"
LOCAL_MATERIALS = {
    "ExitPanelGrey": ("686e73", .36, .59),
    "ExitPanelCharcoal": ("363e42", .30, .64),
    "ExitMullionSilver": ("9eaaaf", .54, .48),
    "ExitSoffit": ("4f5659", .33, .60),
    "ExitStone": ("999b95", .04, .76),
    "ExitSignBlack": ("191f23", .15, .68),
    "ExitLogoRed": ("be243c", .10, .53),
    "ExitLogoWhite": ("ebe6dc", .03, .64),
    "ExitTactile": ("bdb282", .03, .63),
    "ExitLamp": ("e7eff1", .05, .28),
    "ExitFenceBase": ("8a8273", .03, .74),
}


def facade(mesh, c):
    width, height = c["front_width_m"], c["front_height_m"]
    half, door_top = c["opening_width_m"] / 2, c["opening_height_m"]
    lod = mesh.close
    # Recessed weather seams expose a continuous underlying wall, not daylight.
    wing_spans = [(-width / 2, -half), (half, width / 2)]
    for left, right in wing_spans:
        center = (left + right) / 2
        mesh.box("ExitPanelCharcoal", (center, height/2, .30), right-left, height, .55)
        for row in range(5 if lod else 1):
            y0, y1 = height * row / (5 if lod else 1), height * (row + 1) / (5 if lod else 1)
            for col in range(2 if lod else 1):
                n = 2 if lod else 1
                x0, x1 = (left + (right-left)*(col+i)/n for i in range(2))
                mesh.box("ExitPanelGrey", ((x0+x1)/2,(y0+y1)/2,.025),
                         x1-x0-.017, y1-y0-.012, .055)
    # Lintel and paint fascia stay above the public opening.
    mesh.box("ExitPanelGrey",(0,(height+door_top)/2,.29),2*half,height-door_top,.60)
    mesh.box("ExitMullionSilver",(0,height+.035,.34),width+.08,.07,.68)
    mesh.box("ExitSignBlack",(0,door_top+.22,-.055),3.86,.385,.08)
    for side in (-1,1):
        # Photo shows folded grey reveals, including the thin silver jamb trim.
        mesh.box("ExitSoffit",(side*(half+.11),door_top/2,.75),.22,door_top,1.45)
        mesh.box("ExitMullionSilver",(side*(half-.012),door_top/2,.142),.038,door_top,.043)
    # Depth of the roof and rear return follow the first part of the physical ramp.
    mesh.box("ExitPanelGrey",(0,height-.04,2.92),width,.18,5.28)
    slope = c["initial_ramp_drop_per_m"]
    for side in (-1,1):
        mesh.box("ExitPanelGrey",(side*(width/2-.06),height/2,2.85),.12,height,5.08)
        for start, end in ((.52,2.8),(2.8,5.22),(5.22,7.1)):
            x = side*(half+.055)
            mesh.face("ExitSoffit",(x,-slope*start,start),(x,-slope*end,end),
                      (x,door_top-slope*end,end),(x,door_top-slope*start,start))
            if lod:
                mesh.beam("ExitMullionSilver",(side*1.72,.86-slope*start,start),
                          (side*1.72,.86-slope*end,end),.027,9)
    for start, end in ((.1,2.7),(2.7,5.18),(5.18,7.1)):
        y0, y1 = door_top-slope*start, door_top-slope*end
        mesh.face("ExitSoffit",(-half,y0,start),(-half,y1,end),(half,y1,end),(half,y0,start))
        if lod:
            for x in (-1.18,1.18):
                mesh.beam("ExitLamp",(x,y0-.035,start+.16),(x,y1-.035,end-.16),.026,6)
    # Painted approach kerbs and metal bollards leave a central 1.7 m lane.
    for x in (-1.65,-.89,.89,1.65):
        mesh.lathe("ExitMullionSilver", x, -.34, [(0,.10),(.06,.080),(.75,.06),(.82,.051),(.83,.038)],
                   16 if lod else 7)
    mesh.box("ExitStone",(0,-.056,-2.13),width+.22,.11,4.26)
    for side in (-1,1):
        x=side*(width/2-.06)
        base = .56 if side < 0 else 0.0
        if base:
            mesh.box("ExitFenceBase",(x,base/2,-2.14),.34,base,4.03)
        for index in range(25 if lod else 11):
            step = .16 if lod else .36
            z = -4.1 + step * index
            rail_top = 1.32 if side < 0 else 2.45 + .58*(-z/4.1)
            mesh.box("ExitMullionSilver",(x,(rail_top+base)/2,z),.055,rail_top-base,.06)
        levels = (.63,1.27) if side < 0 else (.18,1.36)
        for level in levels:
            mesh.box("ExitMullionSilver",(x,level,-2.14),.09,.048,4.06)
        if side > 0:
            mesh.beam("ExitMullionSilver",(x,2.45,-.09),(x,3.024,-4.1),.037,6)
    if lod:
        for row in range(13):
            for x in (-.13,-.043,.043,.13):
                mesh.lathe("ExitTactile",x,-.15-row*.246,[(.003,.020),(.019,.015),(.023,.010)],6)
    # Native mesh symbol, avoiding photographic signage textures.
    x, y = -3.25, 1.96
    for label, radius, depth in (("ExitLogoWhite",.345,-.081),("ExitLogoRed",.297,-.109)):
        count = 48 if lod else 14
        mesh.face(label,*((x+radius*cos(i*2*pi/count),y+radius*sin(i*2*pi/count),depth)
                          for i in range(count)))
    for dy in (-.075,.005):
        for a,b in zip([(-.215,0),(-.143,.079),(-.071,.079),(0,-.016),(.071,.079),(.143,.079)],
                       [(-.143,.079),(-.071,.079),(0,-.016),(.071,.079),(.143,.079),(.215,0)]):
            mesh.beam("ExitLogoWhite",(x+a[0],y+a[1]+dy,-.122),(x+b[0],y+b[1]+dy,-.122),.022,5)
    mesh.box("ExitMullionSilver",(-2.27,1.43,-.05),.32,.58,.04)


def build(destination, reset_scene=True):
    controls = json.loads(CONTROLS.read_text())
    PALETTE.update(LOCAL_MATERIALS)
    destination = Path(destination)
    output = destination/"metro"
    output.mkdir(parents=True, exist_ok=True)
    master = destination/"source_blend"
    master.mkdir(parents=True, exist_ok=True)
    if reset_scene:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    for lod in ("near","far"):
        save_landmark("pudong14_exit2",lod,lambda mesh: facade(mesh,controls),output,master,reset_scene=False)


if __name__ == "__main__":
    build(Path(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else ROOT/"assets/models")
