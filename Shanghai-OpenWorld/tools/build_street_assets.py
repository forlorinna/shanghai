"""Construct a grooved ductile-iron drainage cover with actual casting relief."""
import math
import sys
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parent))
from blender_landmarks import save_landmark

def drainage(mesh):
    count=36 if mesh.close else 16
    mesh.lathe("Silver",0,0,[(.009,.328),(.015,.328),(.019,.318),(.019,.295)],count)
    mesh.lathe("Steel",0,0,[(.006,.307),(.015,.301),(.015,.286)],count)
    for j in range(-7,8,1 if mesh.close else 2):
        z=j*.035
        span=math.sqrt(.280**2-z*z)
        for i in range(-7,8,1 if mesh.close else 2):
            x=i*.035
            if abs(x)<span:
                mesh.box("Steel",(x,.019,z),.019,.013,.016)

if __name__ == "__main__":
    assets=Path(__file__).resolve().parents[1]/"assets/models"
    for detail in ("near","far"):
        save_landmark("drainage",detail,drainage,assets/"street",assets/"source_blend")
