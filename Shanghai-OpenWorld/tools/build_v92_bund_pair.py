"""Independently authored river facades for the Asia and Shanghai Club buildings."""
import math
from pathlib import Path
import sys

from blender_landmarks import PALETTE
from build_v92_trinity import blend, ring

PALETTE["AshlarEdge"] = ("cbb9a5",.0,.65)
PALETTE["RusticatedStone"] = ("a28f7a",.0,.72)
PALETTE["HistoricRoof"] = ("6f6d68",.14,.70)

class Elevation:
    def __init__(self, mesh, footprint):
        self.mesh = mesh
        a,b = max(zip(footprint,footprint[1:]+footprint[:1]), key=lambda e:
            (e[0][0]+e[1][0])*.5 + math.dist(*e)*.09)
        if a[1]>b[1]:
            a,b=b,a
        self.length = math.dist(a,b)
        self.x,self.z = a
        self.ux,self.uz = (b[0]-a[0])/self.length,(b[1]-a[1])/self.length
        self.a,self.b = a,b
    def point(self,u,y,d):
        return self.x+u*self.ux+d*self.uz,y,self.z+u*self.uz-d*self.ux
    def rect(self, material,x,bottom,w,h,d=0):
        self.mesh.face(material,*[self.point(u,y,d) for u,y in (
            (x,bottom),(x+w,bottom),(x+w,bottom+h),(x,bottom+h))])
    def course(self, material,x,y,w,h,d):
        self.rect(material,x,y,w,h,d)
        for h0 in (y,y+h):
            self.mesh.face(material,*[self.point(u,h0,o) for u,o in (
                (x,0),(x+w,0),(x+w,d),(x,d))])
    def shaft(self,material,x,y0,y1,r,d):
        self.mesh.beam(material,self.point(x,y0,d),self.point(x,y1,d),r,12 if self.mesh.close else 7)
        self.course("AshlarEdge",x-r*1.25,y0-.20,2.5*r,.22,d+r*.95)
        self.course("AshlarEdge",x-r*1.28,y1,2.56*r,.26,d+r*.96)
    def window(self,x,y,w,h,spacing,material,arch=False):
        width=(spacing-w)/2
        self.rect(material,x-spacing*.5,y,width,h)
        self.rect(material,x+w*.5,y,width,h)
        left,right=x-w*.5,x+w*.5
        if not arch:
            self.rect("GlassDark",left,y,w,h,-.19)
        else:
            shoulder=y+h-w*.32
            self.rect("GlassDark",left,y,w,shoulder-y,-.19)
            steps=12 if self.mesh.close else 6
            for step in range(steps):
                a,b=math.pi*step/steps,math.pi*(step+1)/steps
                points=[(x-math.cos(t)*w*.5,shoulder+math.sin(t)*w*.32) for t in (a,b)]
                p,q=points
                self.mesh.face("GlassDark",self.point(x,shoulder,-.19),self.point(*p,-.19),self.point(*q,-.19))
                self.mesh.face(material,self.point(*p,0),self.point(*q,0),
                               self.point(q[0],y+h,0),self.point(p[0],y+h,0))
                self.mesh.beam("AshlarEdge",self.point(*p,.17),self.point(*q,.17),.09,4)
        if self.mesh.close:
            for side in (left,right):
                self.mesh.beam("AshlarEdge",self.point(side,y,.04),self.point(side,y+h-(w*.32 if arch else 0),.04),.07,4)
                self.mesh.face(material,self.point(side,y,0),self.point(side,y,-.19),
                               self.point(side,y+h,-.19),self.point(side,y+h,0))
            self.course("AshlarEdge",left-.12,y-.13,w+.24,.13,.25)
            for u in (x,):
                self.mesh.beam("Steel",self.point(u,y,-.16),self.point(u,y+h,-.16),.027,4)
            if h>2:
                self.mesh.beam("Steel",self.point(left,y+.62*h,-.16),self.point(right,y+.62*h,-.16),.027,4)
    def shell(self, footprint, height):
        area = sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(footprint,footprint[1:]+footprint[:1]))
        for i,a in enumerate(footprint):
            b=footprint[(i+1)%len(footprint)]
            if {tuple(a),tuple(b)}=={tuple(self.a),tuple(self.b)}:
                continue
            distance=math.dist(a,b)
            slice_count=max(1,round(distance/4.1))
            for index in range(slice_count):
                p,q=blend(a,b,index/slice_count),blend(a,b,(index+1)/slice_count)
                self.mesh.face("Limestone",(p[0],0,p[1]),(q[0],0,q[1]),
                               (q[0],height,q[1]),(p[0],height,p[1]))
            if self.mesh.close and distance>28:
                # Independent side elevations with inset dark window fields.
                for k in range(1,slice_count):
                    p=blend(a,b,k/slice_count)
                    side = math.copysign(1,area)
                    off=(side*(b[1]-a[1])*.07/distance,-side*(b[0]-a[0])*.07/distance)
                    for level in (3.0,7,11,15,19,24):
                        if level+1.65>height:
                            continue
                        self.mesh.face("GlassDark",(p[0]+off[0],level,p[1]+off[1]),
                            (p[0]+off[0]+(b[0]-a[0])*.032,level,p[1]+off[1]+(b[1]-a[1])*.032),
                            (p[0]+off[0]+(b[0]-a[0])*.032,level+1.65,p[1]+off[1]+(b[1]-a[1])*.032),
                            (p[0]+off[0],level+1.65,p[1]+off[1]))
                for level in (6.6, 16.9, height-.48):
                    off = (side*(b[1]-a[1])*.22/distance,-side*(b[0]-a[0])*.22/distance)
                    self.mesh.face("AshlarEdge",(a[0]+off[0],level,a[1]+off[1]),
                        (b[0]+off[0],level,b[1]+off[1]),(b[0]+off[0],level+.18,b[1]+off[1]),
                        (a[0]+off[0],level+.18,a[1]+off[1]))
        self.mesh.face("HistoricRoof",*[(p[0],height,p[1]) for p in footprint])

def asia(mesh, footprint, height):
    front=Elevation(mesh,footprint)
    front.shell(footprint,height)
    w=front.length
    spacing=w/7
    for lo,hi in zip((0,2.75,6.6,10.15,14.15,17.9,22,26.2),(2.75,6.6,10.15,14.15,17.9,22,26.2,height)):
        if hi<=lo: continue
        for i in range(7):
            center=spacing*(i+.5)
            stone="RusticatedStone" if lo<7 else "Limestone"
            window_y=lo+.46
            window_h=min(hi-window_y-.63,3.65)
            width=spacing*(.77 if i in (2,3,4) and 9<lo<26 else .45)
            front.rect(stone,spacing*i,lo,spacing,window_y-lo)
            front.window(center,window_y,width,window_h,spacing,stone,(lo in (2.75,14.15) and (lo<7 or i in (2,3,4))))
            front.rect(stone,spacing*i,window_y+window_h,spacing,hi-window_y-window_h)
    for y in (.42,7.35,17.15,25.0,height-.86,height):
        front.course("AshlarEdge",0,y,w,.20,.32 if y<25 else .58)
    for u in (spacing*2.10,spacing*3.05,spacing*4.0,spacing*4.91):
        front.shaft("Limestone",u,18.0,24.92,.29,.80)
    for u in (w/2-1.7,w/2+1.7):
        front.shaft("AshlarEdge",u,.36,6.45,.28,.80)
    for x in (.22,w-spacing*2-.22):
        front.rect("Limestone",x,height,spacing*2,.18,.09)
        front.window(x+spacing,height+.18,spacing*.83,1.53,spacing*2,"Limestone",True)
        for i in range(3):
            front.course("AshlarEdge",x+.24+i*.38,height+1.67+i*.15,2*spacing-.48-i*.76,.18,.35)
    for i in range(16 if mesh.close else 8):
        a,b=(math.pi*k/(16 if mesh.close else 8) for k in (i,i+1))
        points=[front.point(w/2+2.12*math.cos(k),5.83+1.48*math.sin(k),.62) for k in (a,b)]
        mesh.beam("AshlarEdge",*points,.17,6)
    if mesh.close:
        for u in (spacing*2.52,spacing*3.5,spacing*4.52):
            front.course("AshlarEdge",u-1.80,10.37,3.60,.19,.35)
            for post in range(11):
                x=u-1.55+post*.31
                front.shaft("Limestone",x,10.59,11.28,.057,.242)
    if mesh.close:
        for u in [spacing*i/4 for i in range(29)]:
            front.course("AshlarEdge",u,height-.60,.11,.22,.36)
        for y in (1.8,3.6,5.1,8.1,9.4,11.2,12.6,14.3,15.6):
            front.course("AshlarEdge",0,y,w,.033,.08)

def club(mesh, footprint, height):
    front=Elevation(mesh,footprint)
    w=front.length
    front.shell(footprint,height)
    spacing=w/8
    for lo,hi in zip((0,3.3,7.3,11.2,15.5,19.9,23.6),(3.3,7.3,11.2,15.5,19.9,23.6,height)):
        if hi<=lo: continue
        for i in range(8):
            width=spacing*(.59 if i in (0,7) else .66)
            center=spacing*(i+.5)
            y=lo+.38
            h=hi-y-.43
            stone="RusticatedStone" if lo<3.3 else "Limestone"
            front.rect(stone,spacing*i,lo,spacing,y-lo)
            front.window(center,y,width,h,spacing,stone,lo in (3.3,23.6))
            front.rect(stone,spacing*i,y+h,spacing,hi-y-h)
    for y in (3.08,8.02,11,19.62,23.75,height):
        front.course("AshlarEdge",0,y,w,.26,.41)
    for i in range(1,8):
        front.shaft("AshlarEdge",i*spacing,8.7,18.98,.21,.49)
    for u in (spacing*.62,w-spacing*.62):
        x,_,z=front.point(u,height,-1.14)
        mesh.lathe("Limestone",x,z,[(height-.03,1.65),(height+.46,1.65),
                                     (height+.55,1.50)],16 if mesh.close else 10)
        for j in range(8):
            angle=math.tau*j/8
            p=x+1.2*math.cos(angle)
            q=z+1.2*math.sin(angle)
            mesh.beam("AshlarEdge",(p,height+.54,q),(p,height+3.65,q),.17,8 if mesh.close else 5)
        mesh.lathe("HistoricRoof",x,z,[(height+3.59,1.50),(height+4.1,1.44),(height+4.75,1.08),
                                        (height+5.22,.55),(height+5.55,.20),(height+5.93,.1)],
                   20 if mesh.close else 12)
    if mesh.close:
        for i in range(1,8):
            front.course("AshlarEdge",i*spacing-.2,5.25,.4,.52,.53)
        for j in range(41):
            front.course("AshlarEdge",w*j/42,height-.39,.13,.14,.33)

def build(output):
    import json
    from blender_landmarks import save_landmark
    index = json.loads((Path(__file__).resolve().parents[1]/"maps/reality/index.json").read_text())
    for osm, author in (("178410323",asia),("178410325",club)):
        entry=index["buildings"][osm]
        x,z=entry["center"]
        footprint=[(a-x,b-z) for a,b in entry["rings"][0]]
        # Games use positive x toward the river and do not apply a second rotation.
        for detail in ("near","far"):
            save_landmark(entry["key"],detail,lambda mesh: author(mesh,footprint,entry["height"]),
                          output/"reality",output/"source_blend",reset_scene=False)

if __name__ == "__main__":
    build(Path(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else
          Path(__file__).resolve().parents[1]/"assets/models")
