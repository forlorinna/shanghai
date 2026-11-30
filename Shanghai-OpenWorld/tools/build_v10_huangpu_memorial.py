"""Author the three tapered ribs and walkable public plaza of the Huangpu memorial."""
import json
import math
import sys
from pathlib import Path

from blender_landmarks import PALETTE, save_landmark

ROOT = Path(__file__).resolve().parents[1]
CONTROLS = ROOT / "assets/source_dossiers/BH01-huangpu-memorial/site-controls.json"
MATERIALS = {
    "MemorialGranite": ("b0a99a", .0, .81),
    "MemorialInner": ("8c8272", .0, .86),
    "MemorialWalk": ("a5a094", .0, .86),
    "MemorialWall": ("8e8071", .0, .86),
    "MemorialJoints": ("6c6253", .0, .94),
    "MemorialRelief": ("a79b8b", .0, .83),
    "MemorialBronze": ("77705b", .52, .51),
    "MemorialLight": ("d9b187", .05, .45),
    "MemorialLawn": ("637a45", .0, .93),
    "MemorialRamp": ("a39b90", .0, .88),
    "MemorialTreads": ("a39b90", .0, .88),
}


def clamp(v, lo, hi):
    return min(max(v, lo), hi)


def ray_edge(angle, outline):
    x, z = math.cos(angle), math.sin(angle)
    hits = []
    for a, b in zip(outline, outline[1:]):
        sx, sz = b[0]-a[0], b[1]-a[1]
        det = x*sz-z*sx
        if abs(det) < 1e-8:
            continue
        u = (a[0]*z-a[1]*x)/det
        distance = (a[0]*sz-a[1]*sx)/det
        if -.0001 <= u <= 1.0001 and distance >= 0:
            hits.append(distance)
    return min(hits) if hits else math.inf


def polar(angle, y, radius):
    return radius*math.cos(angle), y, radius*math.sin(angle)


def quad(mesh, material, a, b, inner, outer, y, yy=None):
    yy = y if yy is None else yy
    mesh.face(material, polar(a,y,inner), polar(b,y,inner),
              polar(b,yy,outer), polar(a,yy,outer))


def vertical(mesh, material, a, b, low, high, rl, rh=None):
    rh = rl if rh is None else rh
    mesh.face(material, polar(a,low,rl),polar(b,low,rl),polar(b,high,rh),polar(a,high,rh))


def angular_distance(a, b):
    return abs((a-b+math.pi) % math.tau - math.pi)


def pylon(mesh, angle, floor, tower_height):
    radial = math.cos(angle), math.sin(angle)
    tangent = -radial[1], radial[0]
    # Three distinct legs leave the central shaft open almost to their tops.
    # Recessed braces resemble the stepped lower inner faces seen from the rotunda.
    for key, levels, inward, width_scale in [
            ("MemorialGranite", [floor+.22,3.0,16.0,29.8,47.4,54.9,floor+tower_height], 0.0, 1.0),
            ("MemorialInner", [5.5,16.2,28.4,47.4,54.4], 1.48, .43),
            ("MemorialInner", [18.1,29.9,41.4,50.2,57.2], 1.77, .33)]:
        rings = []
        for y in levels:
            t = clamp((y-floor)/tower_height, 0.0, 1.0)
            core = 10.8 + (1.90-10.8)*t - inward*(.96-.46*t)
            depth = (3.90-1.82*t) * (.57 if inward else 1.0)
            width = (5.36-1.66*t) * width_scale
            bevel = .14 if not inward else .045
            shape = [(-depth/2, -width/2+bevel),(-depth/2+bevel,-width/2),(depth/2-bevel,-width/2),
                     (depth/2,-width/2+bevel),(depth/2,width/2-bevel),(depth/2-bevel,width/2),
                     (-depth/2+bevel,width/2),(-depth/2,width/2-bevel)]
            rings.append([((core+r)*radial[0]+s*tangent[0],
                           y-(.65*max(0.,-2*r/depth) if y==floor+tower_height else 0.),
                           (core+r)*radial[1]+s*tangent[1]) for r,s in shape])
        for first, second in zip(rings, rings[1:]):
            for index, point in enumerate(first):
                after = (index+1) % len(first)
                if mesh.close and not inward:
                    # Real granite courses on the exposed faces with recessed 8 mm joints.
                    count = max(1, round((second[0][1]-point[1])/.66))
                    for row in range(count):
                        floor_fraction = row/count
                        ceil_fraction = (row+1)/count
                        gap = .008/max(.1,second[0][1]-point[1])
                        mix = lambda i,f: tuple(first[i][j]+(second[i][j]-first[i][j])*f for j in range(3))
                        mesh.face(key, mix(index,floor_fraction),mix(after,floor_fraction),
                                  mix(after,ceil_fraction-gap),mix(index,ceil_fraction-gap))
                        def seam(i,f):
                            a,b,c = mix(i,f)
                            return a*.9995,b,c*.9995
                        mesh.face("MemorialJoints",seam(index,ceil_fraction-gap),seam(after,ceil_fraction-gap),
                                  seam(after,ceil_fraction),seam(index,ceil_fraction))
                else:
                    mesh.face(key,point,first[after],second[after],second[index])
        mesh.face(key,*rings[-1])
        mesh.face(key,*rings[0][::-1])


def stairs(mesh, angle, start, end, h1, h2):
    normal = math.cos(angle), math.sin(angle)
    side = -normal[1], normal[0]

    def pos(distance, y, cross):
        return distance*normal[0]+cross*side[0], y, distance*normal[1]+cross*side[1]

    half = 2.4
    mesh.face("MemorialRamp", pos(start,h1,-half),pos(end,h2,-half),
              pos(end,h2,half),pos(start,h1,half))
    count = max(2,round(abs(h2-h1)/.17))
    for step in range(count):
        start_r = start+(end-start)*step/count
        end_r = start+(end-start)*(step+1)/count
        y0 = h1+(h2-h1)*step/count
        y = y0 + max(0., (h2-h1)/count)
        mesh.face("MemorialTreads", pos(start_r,y,-half),pos(end_r,y,-half),
                  pos(end_r,y,half),pos(start_r,y,half))
        mesh.face("MemorialTreads", pos(start_r,y0,-half),pos(start_r,y0,half),
                  pos(start_r,y,half),pos(start_r,y,-half))
    for sign in (-1,1):
        if mesh.close:
            mesh.beam("MemorialBronze", pos(start,h1+1.,sign*2.45),pos(end,h2+1.,sign*2.45),.038,6)
            for index in range(5):
                k = index/4
                s = start+(end-start)*k
                y = h1+(h2-h1)*k
                mesh.beam("MemorialBronze",pos(s,y,sign*2.45),pos(s,y+1.,sign*2.45),.034,5)


def wreath(mesh, angle, y, radius):
    outward = (math.cos(angle), math.sin(angle))
    across = -outward[1], outward[0]
    cx, _, cz = polar(angle, y, radius)
    for branch in range(2):
        sign = 1 if branch else -1
        for leaf in range(13):
            phase = leaf*math.pi/23
            u,v = sign*math.sin(phase)*.68, -math.cos(phase)*.78
            def at(u0,y0,d):
                return cx+across[0]*u0-outward[0]*d,y+y0,cz+across[1]*u0-outward[1]*d
            mesh.face("MemorialRelief", at(u,v,.01),at(u+sign*.20,v+.04,.07),
                      at(u+sign*.27,v+.18,.13),at(u+sign*.075,v+.12,.16))
            mesh.face("MemorialRelief", at(u,v,.01),at(u+sign*.075,v+.12,.16),
                      at(u-sign*.068,v+.14,.045))
            if leaf:
                mesh.beam("MemorialRelief",at(u,v,.02),
                          at(sign*math.sin(phase-math.pi/23)*.68,-math.cos(phase-math.pi/23)*.78,.05),.026,4)


def plaza(mesh, controls):
    steps = 192 if mesh.close else 76
    outline = controls["park_ring"]
    outer_max = controls["public_roof_diameter_m"]/2
    floor_y, rim_y, walls = .12, 3.88, controls["historical_relief_height_m"]
    west = math.atan2(*controls["public_walk_west"][0][::-1])
    south = math.atan2(*controls["public_walk_south"][0][::-1])
    for i in range(steps):
        a,b = i*math.tau/steps,(i+1)*math.tau/steps
        mid = (a+b)/2.
        r1 = min(outer_max,ray_edge(a,outline)-.65)
        r2 = min(outer_max,ray_edge(b,outline)-.65)
        gap = any(angular_distance(mid,d)<.122 for d in (west,south))
        mesh.face("MemorialWalk", (0.,floor_y,0.), polar(a,floor_y,20.9), polar(b,floor_y,20.9))
        if gap:
            continue
        mesh.face("MemorialWalk",polar(a,rim_y,21.13),polar(b,rim_y,21.13),
                  polar(b,rim_y,r2),polar(a,rim_y,r1))
        vertical(mesh,"MemorialWall",a,b,floor_y, min(floor_y+walls,rim_y),20.65,21.13)
        mesh.face("MemorialWall",polar(a,.11,r1),polar(b,.11,r2),polar(b,rim_y,r2),polar(a,rim_y,r1))
        for lo,hi in [(floor_y+.05,floor_y+.24),(rim_y-.16,rim_y+.13)]:
            vertical(mesh,"MemorialGranite",a,b,lo,hi,20.57 if lo<1. else 21.07,20.61 if lo<1. else 21.15)
        if mesh.close:
            t = (b-a)*.45
            vertical(mesh,"MemorialJoints",mid-.003,mid+.003,.40,rim_y-.12,20.70,21.04)
            if (i//4)%2 == 1 and i%4 == 1:
                wreath(mesh,mid,1.77,20.94)
            if i%6 == 3:
                vertical(mesh,"MemorialLight",mid-t*.30,mid+t*.30,rim_y-.39,rim_y-.35,21.00)
    for a in (west,south):
        stairs(mesh,a,41.0,28.0,.12,rim_y)
        stairs(mesh,a,21.18,12.2,rim_y,floor_y)
        quad(mesh,"MemorialWalk",a-.124,a+.124,21.15,28.,rim_y)
    # Two stone tiers and the broad inscribed-beam silhouette on the west approach.
    mesh.lathe("MemorialGranite",0,0,[(floor_y+.011,13.2),(.27,13.2),(.33,12.95),(.45,12.95)],72 if mesh.close else 36)
    for n in range(3):
        pylon(mesh, -math.pi/8+n*math.tau/3,.45,controls["pylon_height_m"])
    forward = math.cos(west),math.sin(west)
    side = -forward[1],forward[0]

    def loc(d,y,x):
        return forward[0]*d+side[0]*x,y,forward[1]*d+side[1]*x

    def plate(y, top, d, half_width):
        mesh.face("MemorialGranite",loc(d,y,-half_width),loc(d,y,half_width),
                  loc(d,top,half_width),loc(d,top,-half_width))
        mesh.face("MemorialInner",loc(d-.46,y,-half_width),loc(d-.46,y,half_width),
                  loc(d-.46,top,half_width),loc(d-.46,top,-half_width))
        mesh.face("MemorialGranite",loc(d,y,-half_width),loc(d-.46,y,-half_width),
                  loc(d-.46,y,half_width),loc(d,y,half_width))
        mesh.face("MemorialGranite",loc(d,top,-half_width),loc(d-.46,top,-half_width),
                  loc(d-.46,top,half_width),loc(d,top,half_width))
        for width in (-half_width,half_width):
            mesh.face("MemorialGranite",loc(d,y,width),loc(d-.46,y,width),
                      loc(d-.46,top,width),loc(d,top,width))

    plate(2.61,3.31,10.4,16.7)
    plate(.46,2.64,9.84,8.9)
    # Original low planting terraces where the mapped west footway opens to the park.
    for lateral in (-13.0,13.0):
        center = loc(32.0,.32,lateral)
        mesh.lathe("MemorialGranite",center[0],center[2],[(.10,3.82),(.22,3.82),(.53,3.7),(.64,3.60)],30)
        mesh.lathe("MemorialLawn",center[0],center[2],[(.64,3.44),(.79,3.21),(.89,2.91)],30)


def build(output, reset_scene=True):
    controls = json.loads(CONTROLS.read_text())
    previous = PALETTE.copy()
    PALETTE.update(MATERIALS)
    try:
        for lod in ("near","far"):
            save_landmark("huangpu_memorial",lod,lambda mesh: plaza(mesh,controls),
                          output/"landmarks",output/"source_blend",reset_scene=reset_scene)
    finally:
        PALETTE.clear()
        PALETTE.update(previous)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:]
    build(Path(args[0]) if args else ROOT/"assets/models")
