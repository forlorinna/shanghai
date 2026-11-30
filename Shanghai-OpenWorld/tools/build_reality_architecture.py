"""Create close/far Blender meshes for the documented IFC site and riverside mall."""
import json
import math
import sys
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"tools"))
from blender_landmarks import PALETTE, save_landmark

from bund_v5_geometry import bank23
from reality_v7_architecture import news17, bank24, office

PALETTE.update({"BalconyPlaster":("b0a596",0.0,.8),"CitiMedia":("23395e",0.0,.62),"BlueTile":("4b595b",.02,.56),"AshlarEdge":("afa18d",0.0,.77),"GoldGlazing":("b5a16b",0.05,.18),"AuroraMedia":("413322",0.0,.43)})

def oriented(points, center):
    ring=[(x-center[0],z-center[1]) for x,z in points]
    if sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(ring,ring[1:]+ring[:1]))<0:
        ring.reverse()
    return ring

def tower(mesh, ring, height, phase, key):
    floors=58 if key=="ifc_south" else 56
    bottom=2.9
    roof=height-2.1
    for side,(a,b) in enumerate(zip(ring,ring[1:]+ring[:1])):
        length=math.dist(a,b)
        nx,nz=((b[1]-a[1])/length,(a[0]-b[0])/length)
        def p(u,y,depth=0.0):
            return (a[0]+u*(b[0]-a[0])+nx*depth,y,a[1]+u*(b[1]-a[1])+nz*depth)
        panels=max(2,round(length/1.8)) if mesh.close else max(1,round(length/5.2))
        layers=floors if mesh.close else 9
        dz=(roof-bottom)/layers
        mesh.face("Plinth",p(0,0),p(1,0),p(1,bottom),p(0,bottom))
        for floor in range(layers):
            low=bottom+floor*dz
            high=low+dz
            for col in range(panels):
                u=col/panels
                v=(col+1)/panels
                mat="GlassDark" if (col+phase+side)%11 in (1,2) else "Glazing"
                mesh.face(mat,p(u,low+.12,-.058),p(v,low+.12,-.058),p(v,high-.11,-.045),p(u,high-.11,-.045))
                mesh.face("Steel",p(u,low-.11,.021),p(v,low-.11,.021),p(v,low+.13,.021),p(u,low+.13,.021))
            if mesh.close and floor in (13,30,45,54):
                mesh.face("Silver",p(0,low-1.08,.17),p(1,low-1.08,.17),p(1,low+.18,.17),p(0,low+.18,.17))
        for col in range(panels+1):
            u=col/panels
            rail=.065 if mesh.close else .12
            mesh.beam("Silver",p(u,bottom,.023),p(u,roof,.044),rail,4)
        crown_floor=roof-.68 if side%3==0 else roof
        mesh.face("Steel",p(0,crown_floor),p(1,crown_floor),p(1,height),p(0,height))
        if mesh.close:
            for col in range(1,panels*2):
                mesh.beam("Silver",p(col/(panels*2),roof+.29,.038),p(col/(panels*2),height-.12,.038),.029,4)
    mesh.face("Roof",*((x,height-.04,z) for x,z in reversed(ring)))
    if mesh.close:
        for x,z in ((-4,-3),(4,3)):
            mesh.box("Steel",(x,height+.58,z),2.6,1.21,2.05)
            for n in range(7):
                mesh.beam("Silver",(x-1.18,height+1.21,z-.88+n*.26),(x+1.18,height+1.21,z-.88+n*.26),.03,4)
        mesh.beam("NightRose",(0,height,0),(0,height+1.8,0),.078,8)

def podium(mesh,ring,height,key):
    # Use the mapped irregular footprint. The atrium, profiles and facade dress are reference approximations.
    for i,(a,b) in enumerate(zip(ring,ring[1:]+ring[:1])):
        length=math.dist(a,b)
        if length<.05: continue
        nx,nz=((b[1]-a[1])/length,(a[0]-b[0])/length)
        def p(u,y,depth=0.0):
            return (a[0]+u*(b[0]-a[0])+nx*depth,y,a[1]+u*(b[1]-a[1])+nz*depth)
        panels=max(1,round(length/(3.2 if mesh.close else 7.8)))
        full_height=height-1.0
        mesh.face("Plinth",p(0,0),p(1,0),p(1,.32),p(0,.32))
        mesh.face("GlassDark",p(0,.32,-.12),p(1,.32,-.12),p(1,4.38,-.12),p(0,4.38,-.12))
        for floor in range(4):
            y=4.4+floor*(full_height-4.4)/4.0
            y2=4.4+(floor+1)*(full_height-4.4)/4.0
            for panel in range(panels):
                u=panel/panels
                v=(panel+1)/panels
                material=("Limestone" if (panel+i*3)%7<4 else "Glazing") if key=="super_brand_mall" else ("Glazing" if (panel+i)%8!=0 else "Steel")
                mesh.face(material,p(u,y+.31,-.02),p(v,y+.31,-.02),p(v,y2-.20,-.02),p(u,y2-.20,-.02))
            mesh.face("Silver",p(0,y-.17,.28),p(1,y-.17,.28),p(1,y+.18,.28),p(0,y+.18,.28))
        for panel in range(panels+1):
            u=panel/panels
            mesh.beam("Steel",p(u,.35,.04),p(u,full_height,.05),.047,4)
            if mesh.close and i%4==0 and panel%4==2:
                mesh.beam("NightWarm",p(u,4.8,.32),p(u,full_height-.1,.31),.041,4)
        mesh.face("Silver",p(0,full_height),p(1,full_height),p(1,height),p(0,height))
    # Tessellate the top separately, including mapped courtyards.
    from mathutils import Vector
    from mathutils.geometry import tessellate_polygon
    vertices=[Vector((x,z,0.0)) for x,z in ring]
    for triangle in tessellate_polygon([vertices]):
        points=[vertices[k] if isinstance(k,int) else k for k in triangle]
        mesh.face("Roof",*((v.x,height-.05,v.y) for v in reversed(points)))

def aurora(mesh,ring,height):
    # The west edge of the mapped footprint traces the convex waterfront curtainwall.
    # Panels, slab spandrels and the deep entrance are physically separate surfaces.
    floors=37 if mesh.close else 13
    stone_top=21.4
    roof=height-5.0
    for a,b in zip(ring,ring[1:]+ring[:1]):
        length=math.dist(a,b)
        if length<.05:
            continue
        nx,nz=((b[1]-a[1])/length,(a[0]-b[0])/length)
        def p(u,y,depth=0.0):
            return (a[0]+u*(b[0]-a[0])+nx*depth,y,a[1]+u*(b[1]-a[1])+nz*depth)
        def strip(mat,u,v,low,high,offset=0.0):
            mesh.face(mat,p(u,low,offset),p(v,low,offset),p(v,high,offset),p(u,high,offset))
        bays=max(1,round(length/(1.67 if mesh.close else 3.7)))
        west=nx<-.32
        strip("Plinth",0,1,0,2.2,.12)
        for bay in range(bays):
            u,v=bay/bays,(bay+1)/bays
            strip("Limestone",u,v,2.19,stone_top,.02)
            if mesh.close and length/bays>1.05:
                width=v-u
                strip("GlassDark",u+width*.23,v-width*.23,2.5,11.2,.065)
                mesh.beam("Limestone",p(u,2.35,.21),p(u,15.35,.21),.14,6)
                for band in (11.4,12.45,17.95):
                    strip("Silver",u,v,band,band+.19,.14)
            for floor in range(floors):
                low=stone_top+floor*(roof-stone_top)/floors
                high=stone_top+(floor+1)*(roof-stone_top)/floors
                material="GoldGlazing" if west or ((bay+floor//11)%5!=0 and nx<.68) else "Glazing"
                strip(material,u,v,low+.27,high-.06,.022)
                strip("Silver",u,v,low-.04,low+.29,.10)
            if mesh.close:
                mesh.beam("Silver",p(u,stone_top,.105),p(u,roof,.105),.043,4)
        if west and nx<-.60:
            strip("AuroraMedia",0,1,37.0,174.0,.155)
        strip("Silver",0,1,roof,height,.02)
        if mesh.close:
            strip("Steel",0,1,height-.42,height-.20,.12)
    mesh.face("Roof",*((x,height-.04,z) for x,z in reversed(ring)))
    mesh.box("Silver",(3.2,height+.72,6),4.1,1.44,7.9)
    mesh.box("Steel",(3.2,height+1.49,6),4.25,.16,8.2)
    if mesh.close:
        for j in range(8):
            mesh.beam("Steel",(1.4,height+1.59,2.7+j*.91),(5.1,height+1.59,2.7+j*.91),.04,4)

def palace(mesh, ring, height):
    """No. 19, the former Palace Hotel. Brick, pale dressings and corner pavilions."""
    from mathutils import Vector
    from mathutils.geometry import tessellate_polygon

    roof = height - 3.0
    for a, b in zip(ring, ring[1:] + ring[:1]):
        length = math.dist(a, b)
        if length < 0.02:
            continue
        nx, nz = (b[1]-a[1])/length, (a[0]-b[0])/length
        def p(u, y, d=0.0):
            return (a[0]+u*(b[0]-a[0])+nx*d, y, a[1]+u*(b[1]-a[1])+nz*d)
        def strip(mat, u, v, bottom, top, depth=0.0):
            mesh.face(mat, p(u,bottom,depth), p(v,bottom,depth), p(v,top,depth), p(u,top,depth))
        for y, rise, d in [(0,.51,.15),(4.65,.32,.31),(9.45,.22,.19),(19.51,.20,.19),
                            (24.75,.25,.38),(26.44,.46,.54),(27.05,.22,.55)]:
            strip("Limestone",0,1,y,y+rise,d)
        bays = max(1,round(length/3.05))
        for i in range(bays):
            u, v = i/bays, (i+1)/bays
            bay = v-u
            if length < 1.45:
                strip("Limestone",u,v,.5,roof)
                continue
            for level, (bottom,top) in enumerate(zip([.52,4.97,9.67,14.67,19.71,25.0],
                                                     [4.65,9.45,14.67,19.51,24.75,26.44])):
                piers = bay*(.15 if level in (1,2,3,4) else .10)
                left, right = u+piers, v-piers
                sill = bottom+.52 if level else bottom+.04
                head = top-.52 if level else top-.3
                brick = "Brick" if level in (2,3,4) else "Limestone"
                strip(brick,u,left,bottom,top)
                strip(brick,right,v,bottom,top)
                strip(brick,left,right,bottom,sill)
                strip("GlassDark",left,right,sill,head,-.20)
                strip("Limestone",left-.017*bay,right+.017*bay,sill-.10,sill+.035,.15)
                if level in (1,4) and length>2.0:
                    # Model the segmental head, infill above and visible window recess.
                    arch_steps=10 if mesh.close else 4
                    for step in range(arch_steps):
                        t0, t1 = math.pi*step/arch_steps, math.pi*(step+1)/arch_steps
                        x0=lerp(right,left,(1-math.cos(t0))*.5)
                        x1=lerp(right,left,(1-math.cos(t1))*.5)
                        y0, y1 = head+.34*math.sin(t0), head+.34*math.sin(t1)
                        mesh.face(brick,p(x1,y1),p(x0,y0),p(x0,top),p(x1,top))
                        mesh.face("Limestone",p(x1,y1,.11),p(x0,y0,.11),p(x0,y0+.16,.11),p(x1,y1+.16,.11))
                        mesh.face("GlassDark",p(x1,head-.02,-.20),p(x0,head-.02,-.20),p(x0,y0,-.20),p(x1,y1,-.20))
                else:
                    strip("Limestone",left,right,head,top,.035)
                if mesh.close:
                    # Side reveals and mullions are geometry with no opaque rear façade.
                    mesh.face("Limestone",p(left,sill),p(left,sill,-.20),p(left,head,-.20),p(left,head))
                    mesh.face("Limestone",p(right,sill,-.20),p(right,sill),p(right,head),p(right,head,-.20))
                    mid=(left+right)*.5
                    mesh.beam("Steel",p(mid,sill,-.155),p(mid,head,-.155),.047,4)
                    cross=sill+(head-sill)*.66
                    mesh.beam("Steel",p(left,cross,-.152),p(right,cross,-.152),.037,4)
            if mesh.close and length>5 and i%2==0:
                mesh.beam("Limestone",p(u+.072*bay,24.81,.32),p(u+.072*bay,26.44,.25),.18,8)
        strip("Brick",0,1,26.9,roof)
    vertices=[Vector((x,z,0)) for x,z in ring]
    for triangle in tessellate_polygon([vertices]):
        points=[vertices[i] if isinstance(i,int) else i for i in triangle]
        mesh.face("Roof",*((v.x,roof,v.y) for v in reversed(points)))
    # Two small roof pavilions visible on the principal east and north elevations.
    corners=[max(ring,key=lambda q:q[0]-q[1]*.42), max(ring,key=lambda q:q[0]+q[1]*.52)]
    for x,z in corners:
        x,z=x*.87,z*.87
        mesh.lathe("Limestone",x,z,[(roof,1.65),(roof+1.31,1.65),(roof+1.42,1.84)],12)
        dome=[(roof+1.42,1.80),(roof+1.74,1.72),(roof+2.05,1.45),(roof+2.31,.97),(roof+2.68,.25)]
        mesh.lathe("Copper",x,z,dome,24 if mesh.close else 12)
        mesh.beam("Copper",(x,roof+2.62,z),(x,roof+3.48,z),.045,8)
    if mesh.close:
        mesh.box("Plinth",(-4.,roof+.54,3.),5.,1.1,5.)
        mesh.box("Roof",(-4.,roof+1.19,3.),5.2,.18,5.2)


def lerp(a, b, alpha):
    return a+(b-a)*alpha


def build():
    definitions=json.loads((ROOT/"maps/reality/index.json").read_text())["buildings"]
    assets=ROOT/"assets/models"
    selected = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    for spec in definitions.values():
        ring=oriented(spec["rings"][0],spec["center"])
        key=spec["key"]
        if selected and key not in selected:
            continue
        if key == "bund18":
            from build_v10_bund18 import build as build_bund18
            build_bund18(assets)
            continue
        def model(mesh):
            if key in ("asia_bund1","shanghai_club_bund2"):
                from build_v92_bund_pair import asia, club
                (asia if key == "asia_bund1" else club)(mesh,ring,spec["height"])
            elif key in ("news17","bank24"):
                {"news17":news17,"bank24":bank24}[key](mesh,ring,spec["height"])
            elif key in ("citigroup","taiping"):
                office(mesh,ring,spec["height"],key)
            elif key == "bank23":
                bank23(mesh,ring,spec["height"])
            elif key in ("ifc_south","ifc_north"):
                tower(mesh,ring,spec["height"],0 if key=="ifc_south" else 4,key)
            elif key=="palace":
                palace(mesh,ring,spec["height"])
            elif key=="aurora":
                aurora(mesh,ring,spec["height"])
            else:
                podium(mesh,ring,spec["height"],key)
        for detail in ("near","far"):
            save_landmark(key,detail,model,assets/"reality",assets/"source_blend")

if __name__=="__main__":
    build()
