"""Build service plant, ventilation stacks and skylights in Blender."""
import math
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))

from blender_landmarks import save_landmark, radial_point

ASSETS = Path(__file__).resolve().parents[1] / "assets/models"

def air_plant(mesh):
    mesh.box("Plinth",(0,.10,0),2.35,.20,1.48)
    mesh.loft([.20,.28,1.12,1.22],lambda y,a: (
        math.copysign((1.09 if y in (.28,1.12) else .99),math.cos(a+math.pi/4)),
        y,math.copysign(.62 if y in (.28,1.12) else .54,math.sin(a+math.pi/4))),4,"Steel",True)
    for x in (-.53,.53):
        mesh.lathe("Silver",x,0,[(1.20,.44),(1.26,.44),(1.28,.41)],20)
        for i in range(10):
            a=i*math.tau/10
            mesh.beam("Steel",(x,1.30,0),(x+math.cos(a)*.39,1.30,math.sin(a)*.39),.015,4)
    for z in (-.631,.631):
        for i in range(10):
            y=.31+i*.076
            mesh.box("Silver",(0,y,z),2.02,.021,.052)
    for x in (-.65,.65):
        mesh.beam("Copper",(x,.32,.66),(x,.14,1.11),.035,6)

def skylight(mesh):
    mesh.box("Plinth",(0,.11,0),2.30,.22,1.57)
    for i in range(6 if mesh.close else 3):
        n=6 if mesh.close else 3
        left=-1.03+2.06*i/n
        right=left+2.06/n
        mesh.face("Glazing",(left,.27,-.67),(right,.27,-.67),(right,.76,0),(left,.76,0))
        mesh.face("Glazing",(left,.76,0),(right,.76,0),(right,.27,.67),(left,.27,.67))
        for x in (left,right):
            mesh.beam("Silver",(x,.27,-.68),(x,.77,0),.036,5)
            mesh.beam("Silver",(x,.77,0),(x,.27,.68),.036,5)
    mesh.beam("Steel",(-1.07,.78,0),(1.07,.78,0),.038,5)
    for x in (-1.04,1.04):
        mesh.face("Steel",(x,.24,-.70),(x,.77,0),(x,.24,.70))

def vent_bank(mesh):
    mesh.box("Plinth",(0,.11,0),2.30,.22,1.57)
    for x in (-.74,0,.70):
        mesh.lathe("Steel",x,.04,[(.18,.25),(.57,.25),(.65,.16),(1.15,.16)],12)
        mesh.lathe("Silver",x,.04,[(1.06,.14),(1.13,.29),(1.20,.29),(1.34,.035)],16)
    for z in (-.65,.65):
        mesh.beam("Steel",(-.92,.23,z),(.92,.23,z),.038,5)

def run():
    for name, geometry in [("air_plant",air_plant),("skylight",skylight),("vent_bank",vent_bank)]:
        for detail in ("near","far"):
            save_landmark(name, detail, geometry, ASSETS / "buildings", ASSETS / "source_blend")

if __name__ == "__main__":
    run()
