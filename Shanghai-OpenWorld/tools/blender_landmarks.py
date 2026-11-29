#!/usr/bin/env python3
"""Build metrically scaled landmark meshes in Blender and export two geometry LODs."""
import math
import sys
from collections import defaultdict
from pathlib import Path

import bpy

OUT = Path(__file__).resolve().parents[1] / 'assets/landmarks/models'
OUT.mkdir(parents=True, exist_ok=True)
TAU = math.tau
PALETTE = {
    'Roof': ('777971',0.0,.78), 'Brick': ('8c594f',0.0,.79),
    'Limestone': ('b7afa1', 0.0, .79), 'Plinth': ('737779', 0.0, .71),
    'Silver': ('8e9c9e', .63, .42), 'Steel': ('515e61', .61, .45),
    'PortalAluminum': ('a2aeb1', .25, .48),
    'Glazing': ('506b7c', .37, .26), 'PearlGlass': ('886379', .07, .31), 'GlassDark': ('233842', .48, .31),
    'Rose': ('824358', .46, .37), 'Copper': ('36574e', .49, .51),
    'NightWarm': ('ebac65', .05, .46), 'NightRose': ('db456f', .1, .40),
    'NightCool': ('66b6ca', .11, .34), 'Clock': ('c2b38d', 0, .58),
}
def rgb(hex_string):
    srgb = [int(hex_string[i:i+2], 16)/255 for i in (0,2,4)]
    return [x/12.92 if x < .04045 else ((x+.055)/1.055)**2.4 for x in srgb]

class Meshes:
    def __init__(self, close):
        self.close = close
        self.groups = defaultdict(lambda: [[], []])
    def face(self, mat, *p):
        verts, faces = self.groups[mat]
        start = len(verts)
        verts.extend((x, -z, y) for x, y, z in p)
        faces.append(tuple(range(start, start+len(p)))[::-1])
    def box(self, mat, pos, w, h, d):
        x,y,z=pos
        vertices = [(x+a*w*.5,y+b*h*.5,z+c*d*.5) for a,b,c in
                    [(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),(-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1)]]
        for face in ((0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7),(3,2,1,0)):
            self.face(mat, *(vertices[i] for i in face))
    def loft(self, levels, fn, sides, material, closed=False):
        rings = [[fn(y,j*TAU/sides) for j in range(sides)] for y in levels]
        for i in range(len(levels)-1):
            for j in range(sides):
                k=(j+1)%sides
                name = material(i,j) if callable(material) else material
                self.face(name,rings[i][j],rings[i][k],rings[i+1][k],rings[i+1][j])
        if closed:
            mat = material(0,0) if callable(material) else material
            self.face(mat, *rings[0][::-1]); self.face(mat, *rings[-1])
    def lathe(self, mat, x,z, levels, sides):
        heights = [row[0] for row in levels]
        def point(t,a):
            radius = levels[heights.index(t)][1]
            return (x+math.cos(a)*radius,t,z+math.sin(a)*radius)
        self.loft(heights,point,sides,mat,True)
    def sphere(self,x,z,y,rx,ry,mat, bands):
        steps=26 if self.close else 12
        sides=64 if self.close else 28
        def point(t,a):
            return (x+math.cos(a)*rx*math.cos(t),y+math.sin(t)*ry,z+math.sin(a)*rx*math.cos(t))
        stages=[-.5*math.pi+math.pi*i/steps for i in range(steps+1)]
        self.loft(stages,point,sides,lambda i,j: bands.get(i, mat))
    def beam(self, mat, a,b,r, sides=8):
        dx,dy,dz=(b[i]-a[i] for i in range(3))
        ln=math.sqrt(dx*dx+dy*dy+dz*dz)
        yaw=math.atan2(dx,dz)
        pitch=math.atan2(math.hypot(dx,dz),dy)
        u=(math.cos(yaw),0,-math.sin(yaw))
        v=(math.sin(yaw)*math.cos(pitch),-math.sin(pitch),math.cos(yaw)*math.cos(pitch))
        def rim(p,j):
            angle=j*TAU/sides
            return tuple(p[k]+r*(u[k]*math.cos(angle)+v[k]*math.sin(angle)) for k in range(3))
        for j in range(sides):
            self.face(mat,rim(a,j),rim(b,j),rim(b,j+1),rim(a,j+1))
        if ln > .1:
            self.face(mat, *(rim(a,j) for j in range(sides)))
            self.face(mat, *(rim(b,j) for j in range(sides-1,-1,-1)))

def radial_point(height, radius, angle):
    return (radius * math.cos(angle), height, radius * math.sin(angle))


def sphere_curtain_wall(mesh, height, radius, stretch):
    # Separate double-curved ribs and meridian glass divisions at the two observation halls.
    sectors = 72 if radius > 10 else 36
    rings = 22 if radius > 10 else 14
    latitude = [-1.40 + 2.80 * i / rings for i in range(rings + 1)]
    def point(t, az, gap=.15):
        return radial_point(height + math.sin(t) * (stretch + gap),
                            math.cos(t) * (radius + gap), az)
    for row, (t, u) in enumerate(zip(latitude, latitude[1:])):
        for sector in range(sectors):
            a, b = [TAU * i / sectors for i in (sector, sector + 1)]
            outer = 'PearlGlass' if row % 6 not in (2, 3) or (sector*17+row)%19 == 0 else 'Rose'
            if row in (9, 10, 11) and radius > 10:
                outer = 'GlassDark'
            mesh.face(outer, point(t+.003, a+.003), point(t+.003, b-.003),
                      point(u-.003, b-.003), point(u-.003, a+.003))
            if row % 2 == 0:
                mesh.beam('Silver', point(t,a,.27), point(t,b,.27), .095, 4)
            mesh.beam('Steel', point(t,a,.29), point(u,a,.29), .066, 4)
    if radius > 10:
        for offset in (-2.75, 1.78):
            h = height + offset
            mesh.lathe('Silver', 0, 0, [(h-.12,radius*1.015),(h+.11,radius*1.034),
                                           (h+.19,radius*1.026)], sectors)
            for sector in range(0,sectors,3):
                a = TAU*sector/sectors
                mesh.beam('NightWarm',radial_point(h-.14,radius*1.025,a),
                          radial_point(h+.06,radius*1.026,a),.065,5)


def pearl(m):
    n=48 if m.close else 22
    m.lathe('Limestone',0,0,[(0,29),(1.1,29),(1.2,26.8),(4.8,26.8),(5.0,25.3)],n)
    if m.close:
        m.lathe('Plinth',0,0,[(.18,32.4),(.48,32.4),(.70,31.2),(1.04,31.2)],96)
        m.lathe('Glazing',0,0,[(1.28,27.4),(4.30,27.4)],96)
        m.lathe('Silver',0,0,[(4.26,28.2),(4.52,28.2),(4.63,27.7)],96)
        m.lathe('Limestone',0,0,[(4.55,29.3),(4.95,29.3),(5.48,28.1),(5.62,26.2)],96)
        for panel in range(96):
            a = (panel+.5)*TAU/96
            x,z=math.cos(a),math.sin(a)
            m.beam('Steel',(x*27.61,1.15,z*27.61),(x*27.61,4.43,z*27.61),.065,6)
            if panel % 12 in (4,5,6,7):
                m.beam('NightWarm',(x*28.48,4.3,z*28.48),(x*28.48,4.49,z*28.48),.05,5)
            if panel % 16 == 0:
                m.beam('Plinth',(x*28.07,.22,z*28.07),(x*28.07,4.52,z*28.07),.315,12)
        for angle in (-1.57, .51, 2.61):
            cx, cz = math.cos(angle)*29.6, math.sin(angle)*29.6
            for side in (-1,1):
                x,z = cx+side*2.36*math.sin(angle),cz-side*2.36*math.cos(angle)
                m.beam('Silver',(x,.12,z),(x,3.52,z),.16,8)
            a = (cx+2.58*math.sin(angle),3.42,cz-2.58*math.cos(angle))
            b = (cx-2.58*math.sin(angle),3.42,cz+2.58*math.cos(angle))
            c = (b[0]+math.cos(angle)*3.4,3.33,b[2]+math.sin(angle)*3.4)
            d = (a[0]+math.cos(angle)*3.4,3.33,a[2]+math.sin(angle)*3.4)
            m.face('Glazing',a,b,c,d)
            for start,end in ((a,b),(b,c),(c,d),(d,a)):
                m.beam('Steel',start,end,.073,6)
    for j in range(3):
        a=TAU*j/3+.2
        x,z=math.cos(a),math.sin(a)
        m.beam('Limestone',(x*37,1,z*37),(x*11,93,z*11),4.6,16 if m.close else 9)
        m.beam('Limestone',(x*8,3,z*8),(x*5.2,269,z*5.2),3.25,16 if m.close else 9)
        for h in ([122,153,184,213,238] if m.close else [153,214]):
            m.sphere(x*7.4,z*7.4,h,4.25,3.6,'GlassDark',{})
        if m.close:
            for course in range(1,9):
                t = course/10.0
                support = ((x*(37-26*t)),1+92*t,(z*(37-26*t)))
                m.lathe('Silver',support[0],support[2],[(support[1]-.12,4.96),
                    (support[1]+.13,4.92),(support[1]+.47,4.79)],24)
            for floor in range(9,249,12):
                bx,bz=x*(8.0-floor*.0105),z*(8.0-floor*.0105)
                m.lathe('Limestone',bx,bz,[(floor-.045,3.29),(floor+.045,3.29)],20)
            for strand in (-1,1):
                m.beam('Silver',(x*7.97+z*strand*2.36,6,z*7.97-x*strand*2.36),
                       (x*5.22+z*strand*2.36,267,z*5.22-x*strand*2.36),.10,7)
    m.lathe('Silver',0,0,[(77,9),(110,9.4),(263,5.9),(285,4.7),(351,3.3),(375,2.8)],n)
    for height,radius,stretch in [(90,25,22.2),(263,22.5,20.6),(351,8.7,8.8)]:
        bands={13:'GlassDark',14:'NightRose',15:'Silver',11:'GlassDark'} if m.close else {6:'NightRose',7:'GlassDark'}
        if m.close:
            sphere_curtain_wall(m,height,radius,stretch)
            m.sphere(0,0,height,radius*.995,stretch*.996,'Rose',bands)
        else:
            m.sphere(0,0,height,radius,stretch,'Rose',bands)
        m.lathe('Steel', 0,0,[(height-3.4,radius*.998),(height-2.6,radius*1.012),(height+1.5,radius*1.009),(height+2.4,radius*.991)],n)
        m.lathe('NightRose',0,0,[(height+1.52,radius*1.011),(height+1.86,radius*1.011)],n)
    m.lathe('Silver',0,0,[(355,2.8),(399,2.2),(420,1.45),(437,.85),(457,.43),(468,.078)],n//2)
    if m.close:
        for step in range(379,454,5):
            radius=max(.42,2.85-(step-379)*.032)
            for side in range(3):
                a=TAU*side/3
                m.beam('Steel',radial_point(step,radius,a),radial_point(step+5,radius-.16,a),.098,5)
                m.beam('Silver',radial_point(step,radius,a),radial_point(step+5,radius-.16,a+TAU/3),.045,4)
        for beacon in (376,421,454,466):
            m.lathe('NightRose',0,0,[(beacon-.08,.58),(beacon+.11,.58)],16)
    for y in [399,414,432,450,464]:
        m.lathe('Rose',0,0,[(y-.76,max(.21,2.1-(y-396)*.028)),(y+.76,max(.21,2.1-(y-396)*.028))],n//2)

def tower(m):
    rows=126 if m.close else 49
    sides=66 if m.close else 27
    def wall(t,a):
        angle=a+t*2.094
        phase = a + .55
        radius=(43.5-18.6*t)*(1+.108*math.cos(3*phase)+.027*math.cos(6*phase))
        crown=max(0,(t-.94)/.06)
        return (math.cos(angle)*radius,632*t-16*crown*(.5+.5*math.sin(a)),math.sin(angle)*radius)
    m.loft([j/rows for j in range(rows+1)],wall,sides,
           lambda i,j:'Silver' if i in {round(rows*k/9) for k in range(1,9)} else
           ('GlassDark' if j%13 in (2,3) else 'Glazing'), True)
    if m.close:
        for i in range(1,rows):
            t=i/rows
            for j in range(sides):
                a,b=j*TAU/sides,(j+1)*TAU/sides
                p=wall(t,a); q=wall(t,b)
                inset=lambda v: (v[0]*1.004,v[1],v[2]*1.004)
                ip,iq=inset(p),inset(q)
                m.face('Silver',ip,iq,(iq[0],iq[1]+.12,iq[2]),(ip[0],ip[1]+.12,ip[2]))
                if j % 2 == 0:
                    top=wall(min(1.0,t+1/rows),a)
                    base_in=inset(wall(t,a+.004))
                    top_in=inset(wall(min(1.0,t+1/rows),a+.004))
                    m.face('Steel',ip,base_in,top_in,inset(top))
                if (i*69+j*17)%49 in (0,1,2):
                    zp,zq=wall(t-.004,a+.012),wall(t-.004,b-.012)
                    dp,dq=(zp[0]*1.005,zp[1],zp[2]*1.005),(zq[0]*1.005,zq[1],zq[2]*1.005)
                    m.face('NightCool',dp,dq,(dq[0],dq[1]+1.28,dq[2]),(dp[0],dp[1]+1.28,dp[2]))
    for p in range(3):
        angle=(p+.42)*TAU/3
        for level in range(1,48):
            low=wall(level/48,angle); high=wall((level+1)/48,angle)
            m.beam('NightCool',(low[0]*1.007,low[1],low[2]*1.007),(high[0]*1.007,high[1],high[2]*1.007),.14,4)
    if m.close:
        for level in range(1,9):
            t=level/9
            for sector in range(sides):
                a,b=[TAU*i/sides for i in (sector,sector+1)]
                corners=[wall(h,k) for h,k in ((t-.0015,a),(t-.0015,b),(t+.0015,b),(t+.0015,a))]
                m.face('Silver',*((x*1.009,y,z*1.009) for x,y,z in corners))
        for level,radius in ((1.2,41.2),(5.6,39.8),(10.0,37.2)):
            m.lathe('Silver',0,0,[(level-.13,radius+.55),(level+.11,radius+.56),(level+.28,radius)],72)
        m.lathe('GlassDark',0,0,[(17.0,30.8),(24.6,30.4),(27.3,27.1)],72)
    m.lathe('Plinth',0,0,[(0,38),(3,38),(8,35),(17,33)],33)
    m.lathe('Roof',0,0,[(605,17.8),(605.33,17.8)],36 if m.close else 20)
    m.lathe('Steel',0,0,[(615,7.4),(620,7.4),(620.2,7.15)],28 if m.close else 16)
    for i in range(8 if m.close else 4):
        angle=i*TAU/(8 if m.close else 4)
        dx,dz=math.cos(angle),math.sin(angle)
        m.beam('Silver',(dx*8,606,dz*8),(dx*19,610,dz*19),.14,6)
        m.box('NightRose',(dx*6.8,620.28,dz*6.8),.23,.15,.23)


def jinmao(m):
    base=33.
    m.box('Limestone',(0,15,0),59,30,60)
    for i in range(15):
        high=base+(42.2-i*1.82)
        w=52.6*(.882**i)
        m.box('Glazing',(0,(base+high)/2,0),w,high-base,w)
        m.box('Silver',(0,high-1.1,0),w+2.1,2.1,w+2.1)
        m.box('NightWarm',(0,high+.015,0),w+2.25,.12,w+2.25)
        for sx in (-1,1):
            for sz in (-1,1):
                m.box('Silver',(sx*(w*.48), (base+high)/2, sz*(w*.48)),.54,high-base,.54)
        if m.close:
            for sign in (-1,1):
                for column in range(-3,4):
                    axis=column*w*.119
                    m.beam('Silver',(axis,base,sign*w*.506),(axis,high-1,sign*w*.506),.105,5)
                    m.beam('Silver',(sign*w*.506,base,axis),(sign*w*.506,high-1,axis),.105,5)
                for side in (-1,1):
                    m.box('Glazing',(sign*w*.471,(base+high)*.5,side*w*.386),w*.089,high-base-1.1,w*.137)
                    m.box('Silver',(sign*w*.477,high-1.55,side*w*.386),w*.092,1.13,w*.145)
            for j in range(1,int((high-base)/3.6)):
                y=base+3.6*j
                for sign in (-1,1):
                    m.box('Steel',(0,y,sign*w*.501),w*.982,.13,.18)
                    m.box('Steel',(sign*w*.501,y,0),.18,.13,w*.982)
        base=high
        if base>390:
            break
    m.lathe('Silver',0,0,[(base,3.1),(min(base+8,413),2.1),(419,.62),(420.5,.24)],14)

def wfc(m):
    """SWFC from Mori/KPF: square shaft, swept side cuts, and a real crown opening."""
    sill, lintel, roof = 436.0, 474.0, 492.0

    def wing(y):
        t = y / roof
        return 29.0 - 5.7 * (t ** 1.27)

    def thickness(y):
        t = y / roof
        return 29.0 - 15.6 * (t ** 1.16)

    def section(y):
        w, depth = wing(y), thickness(y)
        t = y / sill
        cut_x = 1.12 + 3.0 * t * t
        cut_z = 1.12 + 2.1 * t * t
        return [(-w+cut_x,y,-depth), (w-cut_x,y,-depth), (w,y,-depth+cut_z),
                (w,y,depth-cut_z), (w-cut_x,y,depth), (-w+cut_x,y,depth),
                (-w,y,depth-cut_z), (-w,y,-depth+cut_z)]

    def glass_side(y):
        return section(y)[1][0]

    levels = [sill*j/(108 if m.close else 36) for j in range(109 if m.close else 37)]
    m.loft(levels, lambda y,a: section(y)[round(a*8/TAU) % 8], 8,
           lambda i,j: 'Silver' if j in (1,3,5,7) else 'Glazing', True)
    if m.close:
        for row in range(1,109):
            y = row*4.0
            for side in (-1,1):
                z = side*(thickness(y)+.047)
                width = glass_side(y)
                m.face('Silver', (-width,y-.039,z), (width,y-.039,z),
                       (width,y+.045,z), (-width,y+.045,z))
                for panel in range(-13,14):
                    x1 = panel*width/14
                    x2 = panel*glass_side(y+4)/14
                    front = side*(thickness(y+4)+.047)
                    m.face('PortalAluminum',(x1-.024,y,z),(x1+.024,y,z),
                           (x2+.024,y+4,front),(x2-.024,y+4,front))
        for index in (1,3,5,7):
            for a,b in zip(levels[:-1],levels[1:]):
                m.beam('Steel',section(a)[index],section(b)[index],.12,5)

    def opening(y):
        return 16.4 + (y-sill)/(lintel-sill)*2.7

    courses = 19 if m.close else 7
    for side in (-1,1):
        for course in range(courses):
            a = sill + course*(lintel-sill)/courses
            b = sill + (course+1)*(lintel-sill)/courses
            left, right = side*opening(a), side*opening(b)
            front, depth = thickness(a), thickness(b)
            for direction in (-1,1):
                z1, z2 = direction*front, direction*depth
                m.face('Glazing',(left,a,z1),(side*wing(a),a,z1),
                       (side*wing(b),b,z2),(right,b,z2))
                if m.close:
                    m.beam('Silver',(left,a,z1),(side*wing(a),a,z1),.075,4)
                    m.beam('PortalAluminum',(left,a,z1),(right,b,z2),.095,4)
            m.face('PortalAluminum',(left,a,-front),(left,a,front),(right,b,depth),(right,b,-depth))
            m.face('Silver',(side*wing(a),a,front),(side*wing(a),a,-front),
                   (side*wing(b),b,-depth),(side*wing(b),b,depth))
            if m.close:
                m.beam('Silver',(left,a,-front),(left,a,front),.059,4)
    m.box('PortalAluminum',(0,474.32,0),46.0,.64,2*thickness(lintel))
    cap = 491.82

    def crown_section(y):
        w, d = wing(y), thickness(y)
        cut = .32
        return [(-w+cut,y,-d), (w-cut,y,-d), (w,y,-d+cut), (w,y,d-cut),
                (w-cut,y,d), (-w+cut,y,d), (-w,y,d-cut), (-w,y,-d+cut)]

    def crown_glass_side(y):
        return crown_section(y)[1][0]

    m.loft([474.64,478.8,483.1,487.45,cap],lambda y,a: crown_section(y)[round(a*8/TAU) % 8],
           8,lambda i,j: 'Silver' if j%2 else 'Glazing')
    for side in (-1,1):
        m.box('NightCool',(0,476.2,side*(thickness(476.2)+.045)),2*crown_glass_side(476.2),.16,.10)
        if m.close:
            for y in [478.8,483.1,487.45,491.15]:
                x = crown_glass_side(y)
                z = side*(thickness(y)+.045)
                m.beam('PortalAluminum',(-x,y,z),(x,y,z),.071,4)
            for panel in range(-13,14):
                a,b = (side*(thickness(y)+.045) for y in (474.64,cap))
                m.beam('Silver',(panel*crown_glass_side(474.64)/14,474.64,a),
                       (panel*crown_glass_side(cap)/14,cap,b),.046,4)
    # Confirmed roof elevation; equipment sits in a recessed bay. Equipment
    # plan, mullion spacing and the cross-sections are visual approximations.
    deck = crown_section(cap)
    inside = [(x*.969, cap, z*.947) for x,_,z in deck]
    for index, (outer,inner) in enumerate(zip(deck,inside)):
        following = (index+1) % 8
        next_outer,next_inner = deck[following],inside[following]
        raised = lambda point: (point[0],roof,point[2])
        m.face('Silver',outer,next_outer,raised(next_outer),raised(outer))
        m.face('Silver',raised(outer),raised(next_outer),raised(next_inner),raised(inner))
        m.face('Silver',raised(inner),raised(next_inner),next_inner,inner)
    bottom = [(x,491.32,z) for x,_,z in inside]
    for index,point in enumerate(inside):
        following = (index+1) % 8
        m.face('Plinth',point,inside[following],bottom[following],bottom[index])
    m.face('Roof',*bottom[::-1])
    if m.close:
        for x in (-8.4,8.4):
            for z in (-3.8,3.8):
                m.box('Steel',(x,491.66,z),4.0,.26,2.2)
                for grille in range(10):
                    m.box('Silver',(x,491.81,z-.9+grille*.19),3.82,.035,.064)
        for x in (-wing(cap)+.4,wing(cap)-.4):
            m.box('NightRose',(x,491.84,-thickness(cap)+.38),.18,.22,.18)

    # Art reference models published by Mori show a glazed entrance at the
    # south side. The street canopy is registered separately from the shaft.
    m.box('Plinth',(0,.75,0),61,1.5,60)
    for side in (-1,1):
        m.box('Limestone',(side*22.2,2.65,-27.4),12.0,2.2,3.2)
        for x in (-10.6,10.6):
            m.box('Steel',(x,2.8,side*29.9),.19,5.0,.20)
        m.box('PortalAluminum',(0,5.38,side*30.32),22.5,.22,5.6)
        if m.close:
            for x in range(-10,11,2):
                m.beam('Steel',(x,5.52,side*27.6),(x,5.52,side*33.0),.052,4)


def convention(m):
    m.box('Limestone',(0,9.5,0),119,19,61)
    m.box('Silver',(0,15.0,-17),119,2.3,58)
    for x in (-47,47):
        m.sphere(x,-22,18.5,20.6,18.1,'Glazing',{8:'Silver',9:'NightCool',13:'Silver',16:'NightCool'} if m.close else {3:'Silver',7:'NightCool'})
        for y in [6.7,12.3,24,32]:
            rad=20.5*math.sqrt(max(.03,1-((y-18.5)/18.1)**2))
            m.lathe('Silver',x,-22,[(y-.12,rad),(y+.12,rad)],50 if m.close else 18)
    for j in range(-10,11):
        x=j*3.75
        m.box('Glazing',(x,7,-30.52),3.36,10.3,.15)
        if j%2==0:
            m.box('Limestone',(x,5.3,30.8),.47,10.3,1.04)

def heritage(m,w,d,h):
    m.box('Limestone',(0,h*.5,0),w,h,d)
    m.box('Plinth',(0,.46,0),w+.42,.92,d+.42)
    for z_sign in (-1,1):
        z=z_sign*(d*.5)
        n=round(w/3.55)
        for row in range(0,max(2,int((h-3)/4.28))):
            floor=1.15+row*4.28
            for j in range(n):
                x=(j-(n-1)*.5)*(w-3.6)/n
                width=1.77 if row>0 else 2.2
                height=2.45 if row>0 else 3.07
                m.box('Plinth',(x,floor+height*.5,z+z_sign*.035),width+.38,height+.32,.17)
                glass='NightWarm' if (j*17+row*5)%13==0 else 'GlassDark'
                m.box(glass,(x,floor+height*.5,z+z_sign*.149),width,height,.078)
                m.box('Limestone',(x,floor-.09,z+z_sign*.206),width+.59,.18,.38)
                if m.close:
                    m.box('Steel',(x,floor+height*.5,z+z_sign*.208),.077,height,.05)
                    m.box('Steel',(x,floor+height*.67,z+z_sign*.208),width,.069,.05)
                    for side in (-1,1):
                        m.box('Limestone',(x+side*(width*.5+.13),floor+height*.5,z+z_sign*.196),.22,height+.20,.29)
                    if row==0:
                        k=x+width*.6
                        m.lathe('Limestone',k,z+z_sign*.52,[(.05,.32),(.39,.30),(3.92,.25),(4.24,.36)],12)
        for y in [4.35,h-3.0,h-1.32,h+.12]:
            m.box('Limestone',(0,y,z+z_sign*.24),w+.55,.25,.56)
            if y>7:
                m.box('NightWarm',(0,y+.135,z+z_sign*.528),w+.31,.038,.035)
    m.box('Roof',(0,h+.50,0),w-2,.8,d-3.3)
    for side in (-1,1):
        m.box('Limestone',(0,h+.50,side*(d*.5-.40)),w-.40,.95,.50)
        m.box('Limestone',(side*(w*.5-.40),h+.50,0),.50,.95,d-.40)
        if m.close:
            m.box('Limestone',(0,h+.99,side*(d*.5-.40)),w,.14,.70)
            m.box('Limestone',(side*(w*.5-.40),h+.99,0),.69,.14,d)
            for y in (4.1,h-1.35,h-3.15):
                m.box('Limestone',(side*(w*.5+.13),y,0),.52,.20,d+.17)
            for k in range(int(d // 4)-1):
                z=(k-(int(d // 4)-2)*.5)*4.0
                for floor in range(1,int(h//4.32)):
                    cy=floor*4.32+1.82
                    m.box('Limestone',(side*(w*.5+.09),cy,z),.27,2.24,2.15)
                    m.box('GlassDark',(side*(w*.5+.24),cy+.05,z),.045,1.94,1.44)
                    m.box('Steel',(side*(w*.5+.31),cy+.05,z),.061,1.98,.066)
                    m.box('Limestone',(side*(w*.5+.28),cy-1.12,z),.27,.15,2.23)
        m.box('Brick',(side*w*.28,h+1.41,-d*.24),.90,1.05,.90)
        m.box('Limestone',(side*w*.28,h+1.98,-d*.24),1.05,.13,1.05)


def peace(m):
    # Sassoon House, north side of East Nanjing Road. Independent river and street wings.
    def stepped_ring(y, west, east, north, south, chamfer):
        return [(west,y,north),(east-chamfer,y,north),(east,y,north+chamfer),
                (east,y,south-chamfer),(east-chamfer,y,south),(west,y,south)]
    tiers=[
        (0.0,4.2,-27.5,27.5,-23.0,23.0,4.0,"Plinth"),
        (4.2,31.0,-27.4,27.4,-22.9,22.9,4.0,"Limestone"),
        (31.,36.7,-25.7,26.2,-21.5,21.5,4.2,"Limestone"),
        (36.7,41.2,-22.,24.8,-19.5,19.9,4.0,"Limestone"),
    ]
    for low,high,w,e,n,s,clip,mat in tiers:
        bottom=stepped_ring(low,w,e,n,s,clip)
        upper=stepped_ring(high,w,e,n,s,clip)
        for i,(a,b) in enumerate(zip(bottom,bottom[1:]+bottom[:1])):
            q=upper[(i+1)%len(upper)]
            m.face(mat,a,b,q,upper[i])
        m.face("Roof",*upper[::-1])
    # Both public sides have long paired vertical window bands and recessed spandrels.
    for side,length,depth in (("river",40.6,27.4),("street",50.4,22.9)):
        count=10 if side=="river" else 13
        def p(x,y,z):
            return (depth+z,y,x) if side=="river" else (x,y,depth+z)
        for bay in range(count):
            x=-length*.5+(bay+.5)*length/count
            spacing=length/count
            for floor in range(7):
                y=5.2+floor*3.38
                for half in (-1,1):
                    off=x+half*.61
                    m.face("GlassDark",p(off-.49,y,.034),p(off+.49,y,.034),
                           p(off+.49,y+2.64,.034),p(off-.49,y+2.64,.034))
                if m.close:
                    m.beam("Silver",p(x,y,.092),p(x,y+2.66,.092),.042,4)
                    if bay%3==0:
                        m.beam("Limestone",p(x+spacing*.39,y-.38,.45),p(x+spacing*.39,y+2.93,.45),.105,5)
            if m.close:
                for band in (4.27,18.71,27.68,30.73):
                    m.beam("Limestone",p(x-spacing*.5,band,.28),p(x+spacing*.5,band,.28),.11,5)
            for mark in (-1,1):
                m.beam("Limestone",p(x+mark*1.27,.19,.44),p(x+mark*1.27,4.45,.44),.122,6)
            if bay%4==2:
                m.face("Steel",p(x-1.12,.29,.058),p(x+1.12,.29,.058),p(x+1.12,3.83,.058),p(x-1.12,3.83,.058))
                for part in range(12 if m.close else 6):
                    slices=12 if m.close else 6
                    a,b=math.pi*part/slices,math.pi*(part+1)/slices
                    m.face("Limestone",*(p(x+r*math.cos(t),3.22+r*math.sin(t),.35)
                                        for r,t in ((.95,a),(1.18,a),(1.18,b),(.95,b))))
    cx,cz=13.5,13.0
    for low,high,width in ((41.,50.5,21.0),(50.5,56.2,18.0),(56.2,64.3,15.4)):
        m.box("Limestone",(cx,(low+high)/2,cz),width,high-low,width*.92)
        if m.close:
            for border in (-1,1):
                for i in (-1,0,1):
                    m.box("GlassDark",(cx+border*(width*.5+.028),(low+high)/2,cz+i*3.1),.052,(high-low)*.63,1.03)
                    m.box("GlassDark",(cx+i*3.1,(low+high)/2,cz+border*(width*.46+.028)),1.03,(high-low)*.63,.052)
        m.box("Plinth",(cx,high-.17,cz),width+.72,.34,width*.92+.66)
    for lower,upper,lw,uw in ((64.3,67.2,15.8,14.9),(67.2,75.9,14.9,4.0),(75.9,78.0,4.,1.19)):
        sections=[[(cx+x*w*.5,h,cz+z*w*.48) for x,z in [(-1,-1),(1,-1),(1,1),(-1,1)]]
                  for h,w in ((lower,lw),(upper,uw))]
        for face in range(4):
            side=(face+1)%4
            a,b=sections[0][face],sections[0][side]
            c,d=sections[1][side],sections[1][face]
            m.face("Copper",a,b,c,d)
            if m.close:
                for rib in range(9):
                    u=rib/9
                    start=tuple(a[k]*(1-u)+b[k]*u for k in range(3))
                    end=tuple(d[k]*(1-u)+c[k]*u for k in range(3))
                    m.beam("Silver",start,end,.026,5)
    m.lathe("Silver",cx,cz,[(78,.48),(79.2,.22),(83.0,.045)],8)

def customs(m):
    heritage(m,36,28,26.0)
    m.box('Limestone',(0,42.65,3),12.3,36.3,13.8)
    if m.close:
        for corner in (-1,1):
            for bend in (-1,1):
                x=corner*5.95
                z=3+bend*6.73
                m.box('Limestone',(x,41.5,z),.65,23.5,.78)
                m.box('Plinth',(x,38.65,z),.74,.35,.85)
        for level in (31.1,38.9,47.4,57.9,60.0):
            m.box('Limestone',(0,level,3),12.9,.38,14.35)
        for sign in (-1,1):
            for axis in (-2.95,0.0,2.95):
                m.box('GlassDark',(axis,44.2,3+sign*6.96),.92,3.75,.14)
                m.box('Limestone',(axis,46.36,3+sign*7.07),1.39,.25,.35)
    for z in (-4.0,10.0):
        y=52.8
        for j in range(36 if m.close else 18):
            step=36 if m.close else 18
            a=j*TAU/step; b=(j+1)*TAU/step
            m.face('Clock',(0,y,z),(math.cos(a)*2.23,y+math.sin(a)*2.23,z),(math.cos(b)*2.23,y+math.sin(b)*2.23,z))
        for k in range(12):
            a=k*TAU/12
            m.beam('Steel',(math.sin(a)*1.68,y+math.cos(a)*1.68,z-.04),(math.sin(a)*1.99,y+math.cos(a)*1.99,z-.04),.055,5)
        m.beam('Steel',(0,y,z-.07),(.90,y+1.26,z-.07),.07,5)
        m.beam('Steel',(0,y,z-.08),(-.89,y+.12,z-.08),.09,5)
    m.box('Copper',(0,61.4,3),11.8,2.3,13.4)
    m.lathe('Copper',0,3,[(62.5,8.6),(65.4,6.7),(69.8,2.1),(71,.43)],4)

def former_hsbc(m):
    # Bund No. 12. Recessed portico, paired columns and ribbed central dome.
    heritage(m,62,43,26.0)
    for z in (-21.8,21.8):
        for side in (-1,1):
            m.box('Plinth',(side*19.8,14.7,z),12.7,19.2,1.2)
            for j in (-1,0,1):
                x=side*19.8+j*3.20
                m.box('Glazing',(x,15.0,z+math.copysign(.67,z)),1.27,4.1,.16)
                m.box('Limestone',(x,17.33,z+math.copysign(.77,z)),1.62,.30,.40)
        for x in (-13.2,-8.0,-2.7,2.7,8.0,13.2):
            c=z+math.copysign(1.65,z)
            m.lathe('Plinth',x,c,[(4.8,.93),(5.21,.93),(5.32,.69)],16)
            m.lathe('Limestone',x,c,[(5.30,.66),(6.20,.68),(18.91,.53),
                   (19.30,.68),(19.58,.85),(19.84,.92)],20 if m.close else 12)
        m.box('Limestone',(0,20.05,z+math.copysign(1.04,z)),31.3,.82,2.8)
        m.box('Limestone',(0,21.06,z+math.copysign(1.01,z)),32.6,.61,3.0)
    m.lathe('Limestone',0,3,[(25.9,16.2),(29.15,16.2),(29.5,13.6),(33.6,13.4),
           (34.2,14.1),(34.53,14.1)],48 if m.close else 24)
    profile=[(34.52,13.6),(37.1,13.3),(41.4,11.8),(44.6,9.55),(46.55,6.7),(48.0,3.3)]
    m.lathe('Copper',0,3,profile,64 if m.close else 24)
    for i in range(24 if m.close else 12):
        a=i*TAU/(24 if m.close else 12)
        line=[(math.cos(a)*(r+.11),h,3+math.sin(a)*(r+.11)) for h,r in profile]
        for start,end in zip(line,line[1:]):
            m.beam('Silver',start,end,.11,5)
        center=(math.cos(a)*13.49,math.sin(a)*13.49+3)
        m.beam('GlassDark',(center[0],30.2,center[1]),(center[0],32.89,center[1]),.31,5)
    m.lathe('Limestone',0,3,[(47.8,3.21),(49.1,3.21),(49.2,2.31),(52.8,2.31)],24)
    m.lathe('Copper',0,3,[(52.5,2.42),(53.53,1.83),(54.85,.68),(55.0,.14)],24)


def bridge(m):
    for side in (-1,1):
        x=side*6.1
        for span in range(2):
            for j in range(8):
                def p(t): return (-53+53*(span+t))
                a=j/8; b=(j+1)/8
                z1,z2=p(a),p(b)
                h1,h2=2.15+6.9*math.sin(a*math.pi),2.15+6.9*math.sin(b*math.pi)
                m.beam('Steel',(x,h1,z1),(x,h2,z2),.25,6)
                m.beam('Steel',(x,.15,z1),(x,.15,z2),.29,6)
                m.beam('Steel',(x,.15,z1),(x,h1,z1),.16,6)
                m.beam('Steel',(x,h1,z1),(x,.15,z2),.13,6)
                if m.close:
                    m.beam('Silver',(x+side*.31,1.2,z1),(x+side*.31,1.2,z2),.069,5)
            m.box('Plinth',(0,-1.8,p(0)),13.3,3.7,2.4)
    for z in [-45,-35,-25,-15,-5,5,15,25,35,45]:
        rise=2.15+6.9*abs(math.sin((z+53)*math.pi/53))
        m.beam('Steel',(-6.15,rise,z),(6.15,rise,z),.15,6)

def save_landmark(name, detail, function, output=OUT, sources=None, reset_scene=True):
    if reset_scene:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    else:
        for obj in list(bpy.context.scene.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=False, do_recursive=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.context.scene.unit_settings.scale_length = 1.0
    mesh=Meshes(detail=='near')
    function(mesh)
    for label,(vertices,faces) in mesh.groups.items():
        material=bpy.data.materials.new(label)
        material.use_nodes=True
        material.use_backface_culling=False
        bsdf=material.node_tree.nodes.get('Principled BSDF')
        shade, metal, rough=PALETTE[label]
        bsdf.inputs['Base Color'].default_value=(*rgb(shade),1)
        bsdf.inputs['Metallic'].default_value=metal
        bsdf.inputs['Roughness'].default_value=rough
        data=bpy.data.meshes.new(label)
        data.from_pydata(vertices,[],faces)
        data.validate(verbose=False)
        if label == 'TowerSkin':
            import bmesh
            linked = bmesh.new()
            linked.from_mesh(data)
            bmesh.ops.remove_doubles(linked, verts=list(linked.verts), dist=.0001)
            bmesh.ops.recalc_face_normals(linked, faces=list(linked.faces))
            for face in linked.faces:
                face.smooth = all(abs(point.co.z-face.verts[0].co.z)<.001 for point in face.verts) is False
                if len(face.verts) > 4:
                    face.smooth = False
            linked.to_mesh(data)
            linked.free()
        data.update()
        uv = data.uv_layers.new(name="UVMap")
        for polygon in data.polygons:
            axis = max(range(3), key=lambda j: abs(polygon.normal[j]))
            coords = [j for j in range(3) if j != axis]
            for loop in polygon.loop_indices:
                vertex = data.vertices[data.loops[loop].vertex_index].co
                uv.data[loop].uv = [vertex[j]*.5 for j in coords]
        obj=bpy.data.objects.new(label,data)
        bpy.context.collection.objects.link(obj)
        data.materials.append(material)
    output.mkdir(parents=True, exist_ok=True)
    if sources is not None and detail == 'near':
        sources.mkdir(parents=True, exist_ok=True)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(sources/f'{name}.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(output/f'{name}_{detail}.glb'),export_format='GLB',
                            export_yup=True,export_cameras=False,export_lights=False)
    print('LANDMARK',name,detail,sum(len(g[1]) for g in mesh.groups.values()))

LANDMARKS = [('pearl',pearl),('shanghai',tower),('jinmao',jinmao),('swfc',wfc),
             ('convention',convention),('peace',peace),('customs',customs),('bridge',bridge),('hsbc',former_hsbc)]

if __name__ == '__main__':
    chosen = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    for name, function in LANDMARKS:
        if not chosen or name in chosen:
            for detail in ('near','far'):
                save_landmark(name,detail,function)
