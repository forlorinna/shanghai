"""Geometry for the two mapped historic parcels on Zhongshan East First Road."""

import math

from mathutils import Vector
from mathutils.geometry import tessellate_polygon


def wall_tools(mesh, a, b):
    length = math.dist(a,b)
    nx,nz=(b[1]-a[1])/length,(a[0]-b[0])/length
    def p(u,y,d=0.0):
        return (a[0]+u*(b[0]-a[0])+nx*d,y,a[1]+u*(b[1]-a[1])+nz*d)
    def strip(mat,left,right,bottom,top,d=0.0):
        mesh.face(mat,p(left,bottom,d),p(right,bottom,d),p(right,top,d),p(left,top,d))
    return p,strip,length,nx,nz


def deck(mesh, ring, height, mat):
    points = [Vector((x,z,0)) for x,z in ring]
    for indices in tessellate_polygon([points]):
        mesh.face(mat,*((points[i].x,height,points[i].y) for i in reversed(indices)))


def stone_window(mesh,p,strip,left,right,bottom,top,opening,arched=False,lattice=False):
    jamb = (right-left)*.145
    x,y=left+jamb,right-jamb
    lintel = top-.48
    sill = bottom+.58
    strip("Limestone",left,x,bottom,top)
    strip("Limestone",y,right,bottom,top)
    strip("Limestone",x,y,bottom,sill)
    strip(opening,x,y,sill,lintel,-.185)
    strip("AshlarEdge",x-jamb*.15,y+jamb*.15,sill-.12,sill+.02,.11)
    if arched:
        rise=.32
        for step in range(8 if mesh.close else 4):
            n=8 if mesh.close else 4
            t0,t1=math.pi*step/n,math.pi*(step+1)/n
            xa=x+(y-x)*(.5-.5*math.cos(t0))
            xb=x+(y-x)*(.5-.5*math.cos(t1))
            ya,yb=lintel+rise*math.sin(t0),lintel+rise*math.sin(t1)
            mesh.face("Limestone",p(xa,ya),p(xb,yb),p(xb,top),p(xa,top))
            mesh.face("AshlarEdge",p(xa,ya,.075),p(xb,yb,.075),p(xb,yb+.11,.075),p(xa,ya+.11,.075))
            mesh.face(opening,p(xa,lintel,-.187),p(xb,lintel,-.187),p(xb,yb,-.187),p(xa,ya,-.187))
    else:
        strip("Limestone",x,y,lintel,top)
    mesh.face("AshlarEdge",p(x,sill),p(x,sill,-.185),p(x,lintel,-.185),p(x,lintel))
    mesh.face("AshlarEdge",p(y,sill,-.185),p(y,sill),p(y,lintel),p(y,lintel,-.185))
    if mesh.close:
        for fraction in ([.25,.50,.75] if lattice else [.5]):
            u=x+(y-x)*fraction
            mesh.beam("Steel",p(u,sill,-.17),p(u,lintel,-.17),.018,4)
        for fraction in ([.23,.72] if lattice else [.65]):
            h=sill+(lintel-sill)*fraction
            mesh.beam("Steel",p(x,h,-.17),p(y,h,-.17),.018,4)


def bank23(mesh,ring,height):
    eave=height-4.7
    for a,b in zip(ring,ring[1:]+ring[:1]):
        p,strip,length,nx,nz=wall_tools(mesh,a,b)
        street=nx>.38
        strip("Plinth",0,1,0,1.05,.16)
        if street:
            strip("AshlarEdge",0,1,1.05,6.25,.02)
            strip("GlassDark",.37,.63,.30,5.3,.07)
            for x in [.34,.66]:
                mesh.beam("Plinth",p(x,.15,.75),p(x,5.7,.75),.30,4)
            strip("Plinth",.32,.68,5.45,6.1,.79)
            for step in range(3):
                strip("Plinth",.33,.67,.15*step,.15*(step+1),1.10-.22*step)
        else:
            strip("Limestone",0,1,1.05,6.25)
        bays=max(2,round(length/(3.65 if street else 4.35)))
        for floor in range(15):
            bottom=6.25+floor*(eave-6.25)/15
            top=6.25+(floor+1)*(eave-6.25)/15
            for bay in range(bays):
                lo,hi=bay/bays,(bay+1)/bays
                stone_window(mesh,p,strip,lo,hi,bottom,top,"GlassDark",False,street)
                if street:
                    strip("AshlarEdge",lo,min(hi,lo+.048/bays),bottom,top,.15)
        strip("Plinth",0,1,eave-.75,eave-.10,.33)
        strip("AshlarEdge",0,1,eave-.10,eave+.36,.57)
        count=max(3,round(length/2.4))
        for i in range(count+1):
            u=i/count
            for j in range(3):
                mesh.beam("AshlarEdge",p(u,eave-.81+.24*j,.16),p(u,eave-.81+.24*j,.25+.20*j),.091,4)
    roof_base=[(x*1.052,z*1.052) for x,z in ring]
    roof_crown=[(x*.43,z*.39) for x,z in ring]
    for i,(x,z) in enumerate(roof_base):
        j=(i+1)%len(ring)
        nx,nz=roof_base[j]
        ax,az=roof_crown[i]
        bx,bz=roof_crown[j]
        mesh.face("BlueTile",(x,eave+.33,z),(nx,eave+.33,nz),(bx,height,bz),(ax,height,az))
        if mesh.close:
            for r in range(1,15):
                f=r/15
                mesh.beam("BlueTile",(x+(ax-x)*f,eave+.355+(height-eave-.33)*f,z+(az-z)*f),
                          (nx+(bx-nx)*f,eave+.355+(height-eave-.33)*f,nz+(bz-nz)*f),.042,4)
    deck(mesh,roof_crown,height,"BlueTile")


def bund18(mesh,ring,height):
    eave=height-2.65
    for a,b in zip(ring,ring[1:]+ring[:1]):
        p,strip,length,nx,nz=wall_tools(mesh,a,b)
        front=nx>.48 and length>5.5
        bays=3 if front else max(1,round(length/3.1))
        strip("Plinth",0,1,0,.65,.08)
        for band,rise,depth in [(3.73,.35,.18),(8.65,.38,.23),(16.55,.65,.65),(20.2,.42,.42)]:
            strip("AshlarEdge",0,1,band,band+rise,depth)
        for floor,(lo,hi) in enumerate([(0.65,3.73),(4.08,8.65),(9.03,12.65),(12.65,16.55),(17.2,eave)]):
            for col in range(bays):
                start,end=col/bays,(col+1)/bays
                stone_window(mesh,p,strip,start,end,lo,hi,"GlassDark",front and floor==1)
        if front:
            for u in [.045,.33,.67,.955]:
                x,_,z=p(u,0,.49)
                mesh.lathe("AshlarEdge",x,z,[(8.8,.38),(9.2,.38),(9.35,.24),(15.86,.20),(16.14,.33),(16.59,.35)],18 if mesh.close else 9)
            face_u=(.20,.80)
            x0,x1=face_u
            y0,y1=eave-.04,eave+1.34
            mesh.face("AshlarEdge",p(x0,y0,.37),p(x1,y0,.37),p(.5,y1,.37))
            for x in [x0,x1]:
                mesh.beam("AshlarEdge",p(x,y0,.44),p(.5,y1+.10,.44),.13,6)
        strip("Limestone",0,1,eave,eave+.24,.07)
        strip("Plinth",0,1,eave+.24,eave+.38,.16)
    deck(mesh,ring,eave-.02,"Roof")
    mesh.box("Plinth",(-3.2,eave+.57,1.0),3.8,1.15,3.5)
