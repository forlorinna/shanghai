"""Asymmetric, double-skin Shanghai Tower reconstruction in project metres."""
from bisect import bisect_right
import json
from math import atan2, cos, dist, pi, radians, sin, tau
from pathlib import Path
import sys

from blender_landmarks import PALETTE, save_landmark

ROOT = Path(__file__).resolve().parents[1]
CONTROL = json.loads((ROOT/"assets/source_dossiers/A003-shanghai-tower/controls.json").read_text())
# 144 divisions in the designer's typical curtain Wall A. Crown termination
# and intervening functional levels are interpretations, not as-built measurements.
ZONES = (0., 24., 81., 144., 205., 269., 332., 398., 467., 531., 580.)
CORE_RADII = (34., 34., 32.8, 31.25, 30.05, 28.35, 26.70, 25.3, 24., 22., 20.)
HEIGHTS = (0., 90., 180., 270., 360., 405., 450., 495., 540., 565., 587.4, 611., 632.)
SCALES = (1., .961, .887, .795, .706, .665, .620, .58, .555, .529, .513, .501, .496)
CROWN_START = 580.
FRAME_ZONES = (76., 139., 200., 263., 326., 392., 460., 524., 575.)
PALETTE.update({
    "TowerSkin": ("718794", .12, .255), "TowerSkinFrit": ("8c9da2", .08, .32),
    "TowerJoint": ("81929b", .42, .43), "TowerInner": ("4e6674", .10, .31),
    "TowerLouvre": ("465967", .36, .52), "TowerSteel": ("a6acaa", .55, .41),
    "TowerEntryGlass": ("7a9aa1", .06, .20), "TowerRoof": ("5f6b6c", 0., .78),
    "TowerGold": ("ba873b", .42, .39), "TowerPodiumGlass": ("4f6f77", .09, .24),
    "TowerGarden": ("68754c", 0., .88), "TowerPaving": ("a3aaa4", 0., .73),
})


def mix(a, b, t):
    return a + (b-a)*t


def between(a, b, t):
    return tuple(mix(x,y,t) for x,y in zip(a,b))


def linear(xs, ys, x):
    i = max(0, min(len(xs)-2, bisect_right(xs,x)-1))
    return mix(ys[i],ys[i+1],(x-xs[i])/(xs[i+1]-xs[i]))


def point_list_length(points):
    return [dist(a,b) for a,b in zip(points,points[1:]+points[:1])]


class Section:
    """Walk the mapped lower perimeter at uniform longitudinal panel spacing."""
    def __init__(self, footprint):
        self.vertices = [tuple(p) for p in footprint]
        self.center = tuple(sum(p[k] for p in footprint)/len(footprint) for k in (0,1))
        self.cumulative = [0.]
        for length in point_list_length(self.vertices):
            self.cumulative.append(self.cumulative[-1]+length)
        self.width = self.cumulative[-1]

    def point(self, u):
        measured = (u%1.)*self.width
        i = min(len(self.vertices)-1, bisect_right(self.cumulative,measured)-1)
        t = (measured-self.cumulative[i])/(self.cumulative[i+1]-self.cumulative[i])
        before = self.vertices[(i-1)%len(self.vertices)]
        a = self.vertices[i]
        b = self.vertices[(i+1)%len(self.vertices)]
        after = self.vertices[(i+2)%len(self.vertices)]
        # Hermite tangents round the large arcs while preserving both shoulders
        # of the documented re-entrant V notch at points 3 and 4.
        if 2 <= i <= 5:
            return between(a,b,t)
        tangent = lambda p,q: tuple((y-x)*.25 for x,y in zip(p,q))
        v1, v2 = tangent(before,b),tangent(a,after)
        return tuple((2*t**3-3*t*t+1)*a[k]+(t**3-2*t*t+t)*v1[k]+
                     (-2*t**3+3*t*t)*b[k]+(t**3-t*t)*v2[k] for k in range(2))


OUTER = Section(CONTROL["sections"][0]["local_xz_m"])


def shell(u, height, offset=0.):
    x,z = OUTER.point(u)
    x -= OUTER.center[0]
    z -= OUTER.center[1]
    scale = linear(HEIGHTS,SCALES,height)
    scale += offset / max(10.,(x*x+z*z)**.5)
    angle = radians(120.)*height/632.
    return (OUTER.center[0]+(x*cos(angle)-z*sin(angle))*scale,
            height,
            OUTER.center[1]+(x*sin(angle)+z*cos(angle))*scale)


def collar(u):
    # The high western crest, lower opposite shoulder and a recessed roof
    # deck are anchored by the three mapped crest traces and verified imagery.
    x,_,z = shell(u,632.)
    rise = min(1.,max(0.,(-x+8.)/28.))
    crest = rise*rise*(3.-2.*rise)
    return 607.+25.*crest


def ring(mesh, material, lower, upper):
    for i, p in enumerate(lower):
        k = (i+1)%len(lower)
        mesh.face(material,p,lower[k],upper[k],upper[i])


def loop(sides, y, inset=0.):
    return [shell(i/sides,y,inset) for i in range(sides)]


def radial(radius, height, theta):
    return (OUTER.center[0]+cos(theta)*radius,height,OUTER.center[1]+sin(theta)*radius)


def build_shell(mesh, detail):
    sides, interval = {"near":(144,4.5),"mid":(72,13.5),"far":(36,32.)}[detail]
    floors = sorted({0.,3.0,16.,24.,CROWN_START,
                     *[min(float(n)*interval,CROWN_START) for n in range(1,int(CROWN_START/interval)+1)],
                     *FRAME_ZONES})
    for bottom,top in zip(floors,floors[1:]):
        for k in range(sides):
            u,v=k/sides,(k+1)/sides
            # Top control points are displaced relative to the floor below;
            # each unit consequently occupies a separate canted glass plane.
            a,b=shell(u,bottom),shell(v,bottom)
            c,d=shell(v,top),shell(u,top)
            is_entry = detail == "near" and top<=16.
            material = "TowerEntryGlass" if is_entry else "TowerSkin"
            mesh.face(material,a,b,c,d)
            if detail == "near":
                # 110 mm vertical joint / 75 mm horizontal face strips. Faces
                # sit just beyond the shell rather than crossing its glass plane.
                du = min(.00032, .08/OUTER.width)
                mesh.face("TowerJoint",shell(u-du,bottom,.049),shell(u+du,bottom,.049),
                          shell(u+du,top,.049),shell(u-du,top,.049))
                mesh.face("TowerSteel",shell(u,top-.101,.070),shell(v,top-.101,.070),
                          shell(v,top+.006,.070),shell(u,top+.006,.070))
        if top in FRAME_ZONES:
            if detail=="near":
                ring(mesh,"TowerSkinFrit",loop(sides,top-1.5,.039),loop(sides,top-.24,.044))
            ring(mesh,"TowerLouvre",loop(sides,top-.22,.04),loop(sides,top+1.08,.04))
            if detail != "far":
                ring(mesh,"TowerSteel",loop(sides,top+1.07,.13),loop(sides,top+1.28,.14))
    # Vertical cap modeled as a ribbon above the observation level rather
    # than a flat roof on the main floorplate.
    previous = loop(sides,CROWN_START)
    for t in ((.22,.4,.6,.8,1.) if detail!="far" else (.4,.7,1.)):
        upper = [shell(u/sides,mix(CROWN_START,collar(u/sides),t)) for u in range(sides)]
        if t == 1.:
            high = max(range(sides),key=lambda i:upper[i][1])
            upper[high] = shell(high/sides,632.)
        ring(mesh,"TowerSkin",previous,upper)
        previous=upper
    interior_top = [(mix(OUTER.center[0],x,.88),y-.63,mix(OUTER.center[1],z,.88)) for x,y,z in previous]
    ring(mesh,"TowerSteel",interior_top,previous)
    deck = [(mix(OUTER.center[0],x,.86),601.1,mix(OUTER.center[1],z,.86)) for x,_,z in previous]
    ring(mesh,"TowerLouvre",deck,interior_top)
    mesh.face("TowerRoof",*deck)
    if detail != "far":
        for y,radius in ((603.,15.8),(606.8,14.3)):
            mesh.lathe("TowerRoof",*OUTER.center,[(y-.12,radius),(y+.12,radius)],36)
        if detail=="near":
            for n in range(0,sides,4):
                x,y,z=interior_top[n]
                lower=(mix(x,OUTER.center[0],.18),602.0,mix(z,OUTER.center[1],.18))
                mesh.beam("TowerSteel",(x,y-.18,z),lower,.17,4)


def build_inner_wall(mesh, detail):
    if detail != "near":
        return
    # Keep the inner circular envelope physically separate at the lobby and
    # nine outer atmosphere zones. Add shaded slab edges behind its glazing.
    for i,(bottom,top) in enumerate(zip(ZONES,ZONES[1:])):
        radius = CORE_RADII[i]
        if i==0:
            height_list = [(0.,radius),(5.1,radius),(10.2,radius),(16.2,radius),(top,radius)]
        else:
            height_list = [(bottom+1.05,radius),(top-1.25,radius)]
        mesh.lathe("TowerInner",*OUTER.center,height_list,56)
        for y in ([.14,5.1,10.2,16.2,23.9] if i==0 else [bottom+1.05,top-1.25]):
            mesh.lathe("TowerRoof",*OUTER.center,[(y-.14,radius+.27),(y+.14,radius+.27)],56)
        # The published support system uses radial members between girts
        # and slab edges. Keep twelve spatial connectors per zone at LOD0.
        for n in range(12):
            u=n/12
            outer=shell(u,bottom+4.48,-.25)
            angle=atan2(outer[2]-OUTER.center[1],outer[0]-OUTER.center[0])
            inner=radial(radius,bottom+4.48,angle)
            if dist(inner,outer)>1.2:
                mesh.beam("TowerSteel",inner,outer,.1095,5)


def podium(mesh, detail):
    raw=CONTROL["podium"][0]["local_xz_m"]
    lower=[(x,.12,z) for x,z in raw]
    top=[(x,6.15,z) for x,z in raw]
    soffit=[(x,6.80,z) for x,z in raw]
    ring(mesh,"TowerPodiumGlass",lower,top)
    ring(mesh,"TowerSteel",top,soffit)
    mesh.face("TowerRoof",*soffit)
    # West pavilion. An amber continuous bent metal skin rises from either
    # end of the roof terrace and shades its south glazed lobby. The amplitude
    # and openings are bounded by the mapped footprint, not shop drawings.
    roof_outline = [(-105.,-41.7),(-101.8,-47.6),(-88.,-51.4),(-72.,-52.6),(-57.,-51.8),
                    (-43.,-47.5),(-37.5,-44.),(-45.,-27.3),(-62.,-8.2),(-73.,-3.7),
                    (-91.,-5.7),(-103.,-10.4),(-106.,-19.4)]
    # Leave the mapped west terrace visible beside the covered gallery.
    roof_outline=[(mix(-72.,x,.74)+15.,z) for x,z in roof_outline]
    path=Section(roof_outline)
    levels = [(7.1,1.),(11.45,1.00),(16.,.967),(20.2,.913),(22.3,.85),(22.7,.814)]
    count=72 if detail=="near" else 36
    cp = lambda i:path.point(i/count)
    ribbon = lambda n, h, s: (mix(path.center[0],cp(n)[0],s),h,mix(path.center[1],cp(n)[1],s))
    for j,((y1,s1),(y2,s2)) in enumerate(zip(levels,levels[1:])):
        for i in range(count):
            material=("TowerGold" if j>=2 or i/count<.38 or i/count>.65 else "TowerPodiumGlass")
            mesh.face(material,ribbon(i,y1,s1),ribbon(i+1,y1,s1),ribbon(i+1,y2,s2),ribbon(i,y2,s2))
    cap=[ribbon(i,levels[-1][0],levels[-1][1]) for i in range(count)]
    mesh.face("TowerGold",*cap)
    if detail=="near":
        for i in range(count):
            if i/count>=.38 and i/count<=.65:
                mesh.beam("TowerSteel",ribbon(i,7.0,1.01),ribbon(i,16.0,.983),.061,4)
        # Glazed courtyard roof strips and lawn on the lower terrace.
        mesh.box("TowerGarden",(-94.,6.83,-23.0),22.,.10,27.)
        for x in (-102.,-93.,-84.):
            mesh.beam("TowerSteel",(x,7.,-36.),(x,7.,-10.),.028,4)
        for y in [9.8,12.5,15.0]:
            for i in range(27,46):
                mesh.beam("TowerJoint",ribbon(i,y,1.008),ribbon(i+1,y,1.008),.041,4)
        for k in range(15):
            mesh.box("TowerRoof",(-74.+1.9*k,22.767,-32.6),.098,.08,13.5)


def entry(mesh, detail):
    sides = 44 if detail=="near" else 24
    # Long public southeast tapered canopy and clipped outer tips shown in
    # the Gensler completed-project aerial. Maintain open pedestrian approach.
    def p(i, shift, y):
        u=mix(.005,.29,i/sides)
        return shell(u,y,shift)
    for i in range(sides):
        a,b=p(i,.38,5.92),p(i+1,.38,5.92)
        taper = lambda k: 2.5+2.5*sin(pi*k/sides)
        c,d=p(i+1,taper(i+1),4.63),p(i,taper(i),4.63)
        mesh.face("TowerSteel",a,b,c,d)
        mesh.beam("TowerJoint",d,c,.077,4)
        if detail=="near" and i%2==0:
            mesh.beam("TowerSteel",a,d,.051,4)
        if detail=="near" and i%7==3:
            x,_,z=d
            mesh.beam("TowerJoint",(x,.13,z),d,.073,6)


def build(destination=ROOT/"assets/models",reset_scene=True):
    destination=Path(destination)
    for detail in ("near","mid","far"):
        def geometry(mesh):
            build_shell(mesh,detail)
            build_inner_wall(mesh,detail)
            podium(mesh,detail)
            entry(mesh,detail)
        save_landmark("shanghai",detail,geometry,destination/"landmarks",destination/"source_blend",
                      reset_scene=reset_scene)


if __name__ == "__main__":
    build(Path(sys.argv[sys.argv.index("--")+1])) if "--" in sys.argv else build()
