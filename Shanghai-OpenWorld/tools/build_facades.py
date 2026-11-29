"""Modular window surrounds for buildings with regular bay spacing."""
import sys
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parent))
from blender_landmarks import save_landmark

ASSETS = Path(__file__).resolve().parents[1] / "assets/models"

def historic_bay(mesh):
    for side in (-1,1):
        x=side*.77
        mesh.box("Limestone",(x,1.15,.08),.20,2.3,.18)
        mesh.box("Limestone",(x,.14,.15),.30,.22,.30)
        mesh.box("Limestone",(x,2.24,.17),.30,.17,.32)
    mesh.box("Limestone",(0,.04,.22),1.85,.08,.40)
    mesh.box("Limestone",(0,.11,.16),1.78,.07,.28)
    import math
    for i in range(16 if mesh.close else 8):
        count=16 if mesh.close else 8
        a=i*math.pi/count+.008
        b=(i+1)*math.pi/count-.008
        for z in (.07,.27):
            mesh.face("Limestone",*((r*math.cos(t),2.18+r*math.sin(t),z)
                for r,t in ((.68,a),(.83,a),(.83,b),(.68,b))))
    mesh.box("Plinth",(0,2.97,.23),.20,.20,.39)

def metal_bay(mesh):
    mesh.box("Glazing",(0,1.60,.035),1.71,2.99,.05)
    for x in (-.88,0,.88):
        mesh.box("Steel",(x,1.6,.095),.055,3.2,.09)
    for y in (.04,.62,3.12):
        mesh.box("Silver",(0,y,.106),1.84,.055,.12)
    mesh.box("Steel",(0,.29,.130),1.70,.40,.09)

if __name__ == "__main__":
    for name, geometry in [("historic_bay",historic_bay),("metal_bay",metal_bay)]:
        for detail in ("near","far"):
            save_landmark(name,detail,geometry,ASSETS/"buildings",ASSETS/"source_blend")
