"""Build metre-scale exterior masters for the three Lujiazui towers.

Facade schedules and dimensions other than cited overall controls are art
approximations. All LODs are generated from the same profile functions.
"""
import math
from pathlib import Path
import sys

from blender_landmarks import PALETTE, save_landmark, wfc

ROOT = Path(__file__).resolve().parents[1]
TAU = math.tau
PALETTE.update({
    "TowerSkin": ("829cab", .28, .24),
    "TowerBelt": ("899c9e", .58, .49),
    "JinMaoTrim": ("a4aaa5", .64, .43),
})
# Published references are recorded in docs/V92_INTEGRATED.md.
JINMAO_TIP = 420.5
SHANGHAI_TIP = 632
JINMAO_COURSES = (27, 112, 165, 211, 250, 284, 312, 336, 356, 371, 383, 392, 399, 404)
TOWER_ZONES = (23, 91, 158, 225, 292, 359, 426, 493, 556, 603)

def blend(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))

def ring(mesh, material, lower, upper):
    for i, a in enumerate(lower):
        j = (i + 1) % len(lower)
        mesh.face(material(i) if callable(material) else material,
                  a, lower[j], upper[j], upper[i])

def chamfered(y, half, cut):
    w, c = half, cut
    return [(-w+c,y,-w),(w-c,y,-w),(w,y,-w+c),(w,y,w-c),
            (w-c,y,w),(-w+c,y,w),(-w,y,w-c),(-w,y,-w+c)]

def band(mesh, material, y, width, cut, height):
    bottom = chamfered(y-height*.5,width,cut)
    top = chamfered(y+height*.5,width,cut)
    ring(mesh,material,bottom,top)
    mesh.face(material,*top)

def facade_frame(mesh, a, b, c, d, columns, rows, color, depth=.09):
    # One physical mullion per division. Preserve the same facade edges at LOD seams.
    for j in range(1, columns):
        t = j/columns
        mesh.beam(color,blend(a,b,t),blend(d,c,t),depth,4)
    for i in range(1,rows):
        t = i/rows
        mesh.beam(color,blend(a,d,t),blend(b,c,t),depth*.58,4)

def jinmao(mesh):
    # Four long sides plus four occupied chamfers. The ribs run through each
    # tapering segment and die into shadowed cornices at the setbacks.
    band(mesh,"Plinth",.45,32.3,5.2,.90)
    lower = chamfered(.9,30,7.5)
    upper = chamfered(24.6,29,7.8)
    ring(mesh,lambda i: "Limestone" if i%2 else "GlassDark",lower,upper)
    band(mesh,"JinMaoTrim",25.1,29.4,7.8,1.05)
    band(mesh,"Limestone",26.35,29.7,7.8,1.30)
    for i,(start,end) in enumerate(zip(JINMAO_COURSES,JINMAO_COURSES[1:])):
        w = 29.5*(1-i/(len(JINMAO_COURSES)+1))**1.3+2.4
        cut = w*(.27 if i<3 else .34)
        low = chamfered(start,w,cut)
        high = chamfered(end-.54,w*.963,cut*.96)
        ring(mesh,lambda j: "Glazing" if j%2==0 else "GlassDark", low,high)
        band(mesh,"Steel",end-.64,w*.969,cut*.96,1.16 if i<8 else .67)
        band(mesh,"JinMaoTrim",end-.06,w*.989,cut*.90, .28 if i<8 else .20)
        if mesh.close:
            expanded_low = chamfered(start,w+.09,cut)
            expanded_high = chamfered(end-.66,w*.963+.09,cut*.96)
            top_anchor = chamfered(end-.73,w*1.004,cut*.89)
            for side,(a,b) in enumerate(zip(expanded_low,expanded_low[1:]+expanded_low[:1])):
                c,d = expanded_high[(side+1)%8],expanded_high[side]
                facade_frame(mesh,a,b,c,d,12 if side%2==0 and i<6 else 4,
                             max(2,round((end-start)/4.3)),"Silver",.102 if i<7 else .059)
                mesh.beam("JinMaoTrim",a,top_anchor[side],.45 if i<5 else .23,6)
                for offset in (.09,.16,.84,.91):
                    mesh.beam("JinMaoTrim",blend(a,b,offset),blend(d,c,offset),.172 if i<8 else .085,4)
        for angle in (0,2,4,6):
            last = high[(angle+1)%8]
            first = high[angle]
            mesh.beam("NightWarm",blend(first,last,.14),blend(first,last,.86),.077 if i<7 else .035,4)
    # Open upper lanterns and a tapering metal mast.
    crown = [(399,6.3),(405,5.2),(410,3.38),(412.9,1.58),(414.1,.72),(417.1,.51),(418.4,.35),(JINMAO_TIP,.11)]
    stages = [chamfered(y,r,r*.48) for y,r in crown]
    for i in range(len(stages)-1):
        a,b=stages[i:i+2]
        if i>=2:
            ring(mesh,"Silver",a,b)
        else:
            ring(mesh,"GlassDark",a,b)
            for j,p in enumerate(a):
                mesh.beam("JinMaoTrim",p,b[j],.23 if i==0 else .12,6)
                mesh.beam("Silver",p,b[(j+1)%8],.093,5)
    mesh.face("Silver",*stages[-1])
    for height,radius in ((407.4,4.45),(409.2,3.89),(412.3,1.95),(415.3,.66)):
        band(mesh,"Steel",height,radius,radius*.45,.14)
    if mesh.close:
        for a in range(8):
            angle=(a+.5)*TAU/8
            for level,radius in ((406.1,4.8),(409.3,3.8)):
                dx,dz=math.cos(angle),math.sin(angle)
                mesh.beam("PortalAluminum",(dx*radius,level,dz*radius),
                          (dx*radius*.72,level+1.4,dz*radius*.72),.07,4)
    if mesh.close:
        for i,p in enumerate(lower):
            mesh.beam("Limestone",p,upper[i],.47,8)
        for x in range(-17,18,4):
            mesh.beam("Silver",(x,.95,-30.6),(x,9,-30.6),.104,6)
        ring(mesh,"Silver",chamfered(7.1,32.1,7.3),chamfered(7.55,31.7,7.2))

def shanghai(mesh):
    # Asymmetric soft triangle and continuous twist. The lower tower retains a wider
    # cross-section and the crown terminates on an oblique stepped envelope.
    body = 603.0
    sides = 84 if mesh.close else 24
    def wall(y,theta,extra=0):
        t = y/body
        phase = theta+.28
        taper = 1-.38*(.30*t+.70*t**1.42)
        r = (41.0*taper+extra)*(1+.137*math.cos(3*phase)+.033*math.sin(phase)+.029*math.cos(6*phase))
        shift = 2.45*(t**1.6)
        turn = theta+math.radians(120)*t
        return (r*math.cos(turn)+shift,y,r*math.sin(turn)-shift*.46)
    def perimeter(y,extra=0):
        return [wall(y,j*TAU/sides,extra) for j in range(sides)]
    def rim(y, material, radius, height):
        ring(mesh,material,perimeter(y-height*.5,radius),perimeter(y+height*.5,radius))
    courses = sorted(set([0.,body,*TOWER_ZONES,*[body*i/(139 if mesh.close else 42)
                      for i in range(1,139 if mesh.close else 42)]]))
    prev = perimeter(courses[0])
    mesh.face("TowerSkin",*prev[::-1])
    for bottom,y in zip(courses,courses[1:]):
        profile = perimeter(y)
        ring(mesh,"TowerSkin",prev,profile)
        prev = profile
        if mesh.close and all(abs(y-zone)>.45 for zone in TOWER_ZONES):
            r0,r1=perimeter(bottom,.052),perimeter(y,.052)
            for i,a in enumerate(r0):
                b=r1[i]
                angle=i*TAU/sides
                left=wall(bottom,angle+.0013,.061)
                right=wall(y,angle+.0013,.061)
                mesh.face("PortalAluminum",a,left,right,b)
            rim(y-.025,"TowerBelt",.07,.087)
    for floor in TOWER_ZONES[1:-1]:
        rim(floor,"GlassDark",.063,2.25 if mesh.close else 1.50)
        rim(floor+1.07,"Silver",.10,.18)
        if mesh.close:
            # Components of the separate inner envelope, set behind the sky garden
            # skin and exposed at the base of the crown.
            for z in (floor-.84,floor+.84):
                mesh.lathe("TowerBelt",0,0,[(z-.2,19.1*(1-z/1450)),(z+.2,19.1*(1-z/1450))],48)
    # Crown recessed behind the irregular curtain-wall edge, with dark air bays.
    crown_heights = [603,609,616,624,632]
    previous = perimeter(603)
    for y in crown_heights[1:]:
        t = (y-603)/29
        profile = []
        for j in range(sides):
            a = j*TAU/sides
            x,_,z=wall(y,a)
            profile.append((x*(1-.12*t),y-9.8*t*(.5+.5*math.cos(a-.52)),z*(1-.15*t)))
        ring(mesh,lambda j: "TowerSkin" if j%15 not in (5,6,7) else "GlassDark",previous,profile)
        previous=profile
    deck = [(x*.78,616.5,z*.78) for x,_,z in previous]
    ring(mesh,"TowerBelt",deck,previous)
    mesh.face("Roof",*deck)
    if mesh.close:
        for y in (608,612.5,616.5):
            mesh.lathe("Steel",0,0,[(y-.25,12.8),(y+.25,12.8)],28)
        for i in range(12):
            a=i*TAU/12
            x,z=math.cos(a),math.sin(a)
            mesh.beam("PortalAluminum",(14*x,605,14*z),(14*x,616.5,14*z),.15,6)
    # Podium is low, with a glazed sheltered arrival and separate roof coping.
    mesh.lathe("Plinth",0,1,[(0,37.4),(1.1,37.4),(1.22,37.0)],48 if mesh.close else 24)
    mesh.lathe("GlassDark",0,3,[(1.18,36.7),(7.7,36.7),(9.4,35.8),(12.7,34.9)], 64 if mesh.close else 26)
    mesh.lathe("Silver",0,3,[(8.92,36.7),(9.15,36.62),(9.30,35.4)],48)
    mesh.lathe("Roof",0,3,[(12.67,35.0),(12.83,34.95)],32)
    if mesh.close:
        for x in range(-28,29,3):
            z=-math.sqrt(max(0.,36.7**2-x*x))+3
            mesh.beam("PortalAluminum",(x,1.23,z-.10),(x,7.7,z-.10),.092,5)

def swfc(mesh):
    wfc(mesh)
    # Maintenance deck and structural mullions occupy the flanks only.
    for side in (-1,1):
        for y in (447.5,457.0,466.5):
            for z in (-14.2,14.2):
                inner=side*(16.4+(y-436)*2.7/38+.17)
                mesh.beam("PortalAluminum",(inner,y,z),(side*23.8,y,z),.069,4)
        if mesh.close:
            for y in range(8,435,4):
                t=y/492
                depth=29-15.6*t**1.16
                x=side*(29-5.7*t**1.27+.042)
                for index in range(1,8):
                    z = (depth-2.4)*(index-4)/4
                    mesh.face("PortalAluminum",(x,y,z-.049),(x,y,z+.049),
                              (x,y+3.71,z+.043),(x,y+3.71,z-.043))
            for x0 in (-13.2,13.2):
                mesh.beam("Silver",(x0,1.55,side*33),(x0,5.5,side*33),.15,8)

def build(destination=ROOT/"assets/models", names=("jinmao","shanghai","swfc"), reset_scene=True):
    builders = {"jinmao":jinmao,"shanghai":shanghai,"swfc":swfc}
    for name in names:
        for detail in ("near","far"):
            save_landmark(name,detail,builders[name],destination/"landmarks",destination/"source_blend",
                          reset_scene=reset_scene)

if __name__ == "__main__":
    build(Path(sys.argv[sys.argv.index("--")+1])) if "--" in sys.argv else build()
