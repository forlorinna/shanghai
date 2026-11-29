#!/usr/bin/env python3
"""Build the two-span Waibaidu truss based on the 1977 archive elevation."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from blender_landmarks import save_landmark

ROOT = Path(__file__).resolve().parents[1]
SPAN = 106.7
DECK_WIDTH = 11.2
WALK_WIDTH = 3.6
GIRDER_X = DECK_WIDTH / 2
# Normalized point heights digitized from the published elevation, with an
# assumed 8.2 m crown above the game deck. The plate sizes are visual estimates.
HEIGHTS = (0, .63, .79, .88, .96, 1, 1, .96, .88, .79, .63, 0)


def plate(mesh, material, a, b, width, depth):
    dx, dy, dz = (b[i] - a[i] for i in range(3))
    length = math.sqrt(dx**2 + dy**2 + dz**2)
    tangent = (dx / length, dy / length, dz / length)
    normal = (1, 0, 0) if abs(tangent[0]) < .5 else (0, 1, 0)
    cross = (tangent[1] * normal[2] - tangent[2] * normal[1],
             tangent[2] * normal[0] - tangent[0] * normal[2],
             tangent[0] * normal[1] - tangent[1] * normal[0])
    ul = math.sqrt(sum(component**2 for component in cross))
    u = tuple(component / ul * width * .5 for component in cross)
    v = (tangent[1]*u[2]-tangent[2]*u[1], tangent[2]*u[0]-tangent[0]*u[2], tangent[0]*u[1]-tangent[1]*u[0])
    v = tuple(component * depth / width for component in v)
    points = [tuple(p[i] + j*u[i] + k*v[i] for i in range(3))
              for p in (a, b) for j, k in ((-1,-1),(1,-1),(1,1),(-1,1))]
    for indices in ((3,2,1,0), (4,5,6,7), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7)):
        mesh.face(material, *(points[i] for i in indices))


def waibaidu(m):
    for index in range(2):
        span_length = SPAN / 2
        zs = [(index-1)*span_length + span_length*i/11 for i in range(12)]
        for sign in (-1, 1):
            x = sign*GIRDER_X
            upper = [(x, .52+8.2*h, z) for h,z in zip(HEIGHTS,zs)]
            lower = [(x, .24, z) for z in zs]
            for i in range(11):
                plate(m,"Steel",upper[i],upper[i+1],.44,.30)
                plate(m,"Steel",lower[i],lower[i+1],.38,.30)
                if 0 < i < 11:
                    plate(m,"Silver",lower[i],upper[i],.22,.18)
                if 0 < i < 10:
                    plate(m,"Steel",upper[i],lower[i+1],.18,.17)
                    plate(m,"Steel",lower[i],upper[i+1],.15,.13)
                rail = x + sign * 3.50
                plate(m,"Silver",(rail,1.20,zs[i]),(rail,1.20,zs[i+1]),.10,.11)
                plate(m,"Steel",(rail,.25,zs[i]),(rail,.25,zs[i+1]),.08,.08)
                for offset in range(12 if m.close else 3):
                    z = zs[i] + (zs[i+1]-zs[i]) * offset / (12 if m.close else 3)
                    plate(m,"Steel",(rail,.15,z),(rail,1.23,z),.043,.055)
                if m.close:
                    for point in (upper[i],lower[i]):
                        for y in (-.11,.11):
                            for z in (-.13,0,.13):
                                a=(x+sign*.14,point[1]+y,point[2]+z)
                                b=(x+sign*.18,point[1]+y,point[2]+z)
                                m.beam("Silver",a,b,.027,8)
            m.box("Plinth",(sign*6.5,-1.38,(index-1)*span_length),5.0,2.95,3.1)
        for i in range(1,11):
            h=.52+8.2*HEIGHTS[i]
            plate(m,"Steel",(-GIRDER_X,h,zs[i]),(GIRDER_X,h,zs[i]),.26,.31)
            if i < 10:
                j = .52 + 8.2*HEIGHTS[i+1]
                plate(m,"Silver",(-GIRDER_X,h,zs[i]),(GIRDER_X,j,zs[i+1]),.13,.15)
                plate(m,"Silver",(GIRDER_X,h,zs[i]),(-GIRDER_X,j,zs[i+1]),.13,.15)
    m.box("Plinth",(0,-2.0,0),18.1,4.2,3.3)
    for z in (-SPAN/2,SPAN/2):
        m.box("Plinth",(0,-1.6,z),18.7,3.1,3.8)


if __name__ == "__main__":
    for lod in ("near","far"):
        save_landmark("waibaidu_v9", lod, waibaidu, ROOT / "assets/models/landmarks",
                      ROOT / "assets/models/source_blend")
