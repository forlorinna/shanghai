"""Build the Jin Mao envelope from the V10 published-section controls."""
import json
import math
from pathlib import Path

from blender_landmarks import save_landmark
from build_v92_trinity import band, blend, chamfered, facade_frame, ring

ROOT = Path(__file__).resolve().parents[1]
PROFILE = ROOT/"assets/source_dossiers/A001-jinmao/measurements.json"
LOWER_SITE = PROFILE.with_name("lower-site-controls.json")


def _lower_site(mesh):
    features = json.loads(LOWER_SITE.read_text())["features"]
    for entry in features.values():
        if entry["height_tag_m"] is None:
            continue
        outline = entry["outline_m"]
        bottom = entry["min_height_m"]
        top = entry["height_tag_m"]
        rings = [[(x,y,z) for x,z in outline] for y in (bottom,bottom+.23,top-.28,top)]
        for lower,upper,finish in zip(rings,rings[1:],("Steel","GlassDark","PortalAluminum")):
            ring(mesh,finish,lower,upper)
        mesh.face("Plinth",*rings[0][::-1])
        mesh.face("Roof",*rings[-1])
        for i,(x,z) in enumerate(outline):
            b=(i+1)%len(outline)
            cx,cz=outline[b]
            if i%2==0:
                mesh.beam("Limestone",(x+.19,.13,z+.19),(x+.19,bottom,z+.19),.41,8)
            if mesh.close:
                columns=max(3,round(math.hypot(cx-x,cz-z)/2.1))
                a=(x,bottom+.23,z); b0=(cx,bottom+.23,cz)
                c=(cx,top-.28,cz); d=(x,top-.28,z)
                facade_frame(mesh,a,b0,c,d,columns,2,"Silver",.065)


def jinmao(mesh):
    controls = json.loads(PROFILE.read_text())
    band(mesh,"Plinth",.43,30.7,7.0,.86)
    _lower_site(mesh)
    for n, (base, top, half, upper, cut) in enumerate(controls["tiers"]):
        high = chamfered(top-.50,upper,cut)
        low = chamfered(base,half,cut)
        ring(mesh,lambda i: "GlassDark" if i%2 else "Glazing",low,high)
        # Cap the setback with a raked, overhanging cornice. The sides differ
        # in depth so the metal emerges only at the occupied chamfers.
        ledge = chamfered(top-.24,upper + (.35 if n<8 else .24),cut-.17)
        ring(mesh,"Steel",high,ledge)
        if n+1 < len(controls["tiers"]):
            following = controls["tiers"][n+1]
            ring(mesh,"JinMaoTrim",ledge,chamfered(top,following[2],following[4]))
        if n<9:
            for side in range(8):
                a,b=low[side],low[(side+1)%8]
                c,d=high[(side+1)%8],high[side]
                for f in (.11,.18,.82,.89) if side%2==0 else (.16,.84):
                    start=blend(a,b,f)
                    finish=blend(d,c,f)
                    start=(start[0]*1.007,start[1],start[2]*1.007)
                    finish=(finish[0]*1.007,finish[1],finish[2]*1.007)
                    mesh.beam("JinMaoTrim",start,finish,.165 if mesh.close else .12,4)
                if mesh.close:
                    facade_frame(mesh, (a[0]*1.004,a[1],a[2]*1.004),
                                 (b[0]*1.004,b[1],b[2]*1.004),
                                 (c[0]*1.004,c[1],c[2]*1.004),
                                 (d[0]*1.004,d[1],d[2]*1.004),
                                 15 if side%2==0 else 5,max(2,round((top-base)/4.20)),
                                 "PortalAluminum",.072)
        else:
            # Free-standing steel blades extend above each short crown terrace.
            for i,p in enumerate(ledge):
                start=(p[0]*.984,base+.08,p[2]*.984)
                end=(p[0]*.996,top+.75,p[2]*.996)
                mesh.beam("JinMaoTrim",start,end,.12 if mesh.close else .095,6)
    mast = [chamfered(z,width,width*.55) for z,width in controls["mast"]]
    last = controls["tiers"][-1]
    ring(mesh,"Steel",chamfered(last[1]-.24,last[3]+.24,last[4]-.17),mast[0])
    for i,(a,b) in enumerate(zip(mast,mast[1:])):
        ring(mesh,"JinMaoTrim" if i<3 else "Silver",a,b)
    mesh.face("Silver",*mast[-1])
    if mesh.close:
        for j in range(8):
            angle=math.tau*j/8
            x,z=math.cos(angle),math.sin(angle)
            mesh.beam("Steel",(2.77*x,390.4,2.77*z),(3.36*x,397.8,3.36*z),.085,6)
        for side in [-1,1]:
            for x in range(-16,17,4):
                mesh.beam("Silver",(x,.86,side*29.27),(x,9.2,side*29.27),.095,6)
            mesh.beam("Steel",(-16,9.2,side*29.27),(16,9.2,side*29.27),.15,6)


def build(destination, reset_scene=True):
    for lod in ("near","far"):
        save_landmark("jinmao",lod,jinmao,destination/"landmarks",destination/"source_blend",
                      reset_scene=reset_scene)
