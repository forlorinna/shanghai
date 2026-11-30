"""Author MY2015 L494 exterior from the calibrated OEM four-view sheet.

Blender axes are +X front, +Y driver's side, +Z up. No earlier shell, lamps,
windows, wheel meshes, or trims are imported. The existing LHD interior rig
and fictional plate glyph generator are retained at stable mount points.
"""
import argparse
from math import copysign, cos, sin, pi, tau, sqrt
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_r24_l494 import cabin, controls, make_text, palette, plate_lettering, ROOT, PLATE
from build_v10_l494 import group, paint, radial, surface, tube, box

FRONT = 1.609
REAR = FRONT - 2.92354
BODY = 4.8514 / 2
RADIUS = .386
# x, outer lower sill, max shoulder, glass/hood edge width, body edge height.
# Stations follow x from OEM p60, locked to axle positions independently of the page aspect ratio.
BELT = [
    (-BODY,.828,.920,.875,1.115),(-2.29,.884,.977,.927,1.197),
    (-2.12,.907,1.003,.946,1.229),(-1.79,.924,1.015,.956,1.237),
    (-1.315,.932,1.012,.963,1.235),(-.90,.926,1.002,.951,1.230),
    (-.49,.913,.993,.940,1.222),(.15,.907,.985,.932,1.211),
    (.69,.911,.991,.936,1.204),(1.04,.919,.999,.947,1.202),
    (1.60,.927,1.011,.959,1.183),(1.94,.921,1.001,.946,1.152),
    (2.18,.893,.970,.919,1.110),(BODY,.838,.892,.861,1.060),
]
# x, roof edge y, edge z, crown z. The roof trails downward into the spoiler.
CROWN = [
    (-1.968,.662,1.633,1.682),(-1.880,.706,1.657,1.707),(-1.620,.746,1.681,1.726),
    (-1.18,.765,1.691,1.742),(-.69,.767,1.698,1.753),(-.26,.767,1.702,1.762),
    (.10,.758,1.697,1.752),(.31,.739,1.673,1.730),(.43,.718,1.641,1.706),
]
DETAILS = {
    "near": (64,40,True),
    "middle":(40,25,False),
    "traffic":(26,16,False),
}


def patch(name, fn, n, m, material, parent, flip=False):
    points = [fn(i/n,j/m) for i in range(n+1) for j in range(m+1)]
    faces = []
    for i in range(n):
        for j in range(m):
            a=i*(m+1)+j
            f=(a,a+m+1,a+m+2,a+1)
            faces.append(f[::-1] if flip else f)
    return surface(name,points,faces,material,parent,True)


def plate_patch(name, loop, mat, parent, direction):
    middle=tuple(sum(p[i] for p in loop)/len(loop) for i in range(3))
    verts=[middle,*loop]
    faces=[(0,i+1,(i+1)%len(loop)+1) for i in range(len(loop))]
    normal=(Vector(verts[faces[0][1]])-Vector(middle)).cross(Vector(verts[faces[0][2]])-Vector(middle))
    if normal.dot(Vector(direction))<0:
        faces=[f[::-1] for f in faces]
    return surface(name,verts,faces,mat,parent,True)


def path(name, pts, size, mat, car, segments=1, closed=False):
    obj=tube(name,pts,size,mat,car,segments,closed)
    return obj


def skin_cage(x,z,side):
    sill, shoulder, _, belt=controls(BELT,x)
    levels=[(.300,sill-.040),(.405,sill-.006),(.540,sill+.007),(.689,shoulder-.057),
            (.812,shoulder-.033),(.955,shoulder+.001),(1.03,shoulder+.005),(belt,controls(BELT,x)[2])]
    # Samples around a cutaway front bumper can have a lower belt line than the crease.
    levels=sorted(levels)
    y,=controls(levels,z)
    if x>1.95:
        tip=face(side*y,z)
        x-=min(.24,max(0.,BODY-tip[0]))*((x-1.95)/(BODY-1.95))**2
    if x< -1.95:
        tip=face(side*y,z,True)
        x+=min(.24,max(0.,BODY+tip[0]))*((-x-1.95)/(BODY-1.95))**2
    return x,side*y,z


def opening(x):
    d=min(abs(x-FRONT),abs(x-REAR))
    arch=.448
    return .305 if d>=arch else max(.307,.393+sqrt(arch**2-d*d))


def rear_door_seam(x,z):
    # OEM page 60 and the early L494 rescue side plate show the rear door
    # trailing seam bending forward around the leading shoulder of the arch.
    # Retain the wheel cut at its own datum even as the skin is reparameterized.
    influence=max(0.,1.-abs(x+1.238)/.60)
    locations=[(.31,.304),(.52,.265),(.75,.172),(.925,.043),(1.08,-.062),(1.235,-.122)]
    shift,=controls(locations,z)
    return x+influence*shift


def body(name, x0, x1, side, mat, parent, samples):
    edges=[x0,x1]
    for hub in (FRONT,REAR):
        edges.extend(hub+.448*cos(pi*i/34) for i in range(35) if x0<hub+.448*cos(pi*i/34)<x1)
    edges=sorted(set(edges + [x0+(x1-x0)*i/samples for i in range(1,samples)]))
    verts=[]
    levels=(0,.14,.37,.57,.76,.89,.96,1)
    for x in edges:
        lo,hi=opening(x),controls(BELT,x)[3]
        for t in levels:
            z=lo+(hi-lo)*t
            x_new=rear_door_seam(x,z)
            low,high=opening(x_new),controls(BELT,x_new)[3]
            verts.append(skin_cage(x_new,low+(high-low)*t,side))
    h=len(levels)
    faces=[]
    for i in range(len(edges)-1):
        for j in range(h-1):
            a=i*h+j
            f=(a,a+1,a+h+1,a+h)
            faces.append(f if side>0 else f[::-1])
    return surface(name,verts,faces,mat,parent,True)


def greenhouse(u,t,side):
    # Film plane bends inward with height and is swept along inclined A and D pillars.
    xbase=.987 + (-2.181-.987)*u
    xtop=.434 + (-1.940-.434)*u
    _,_,w0,z0=controls(BELT,xbase)
    w1,z1,_=controls(CROWN,xtop)
    return xbase+(xtop-xbase)*t,side*(w0+(w1-w0)*t+.011*sin(pi*t)),z0+(z1-z0)*t


def side_trim(car,m,side,samples,dr):
    front_door = dr if side==1 else car
    groups=[
        (0.024,.340,front_door,"front door glass"),
        (.364,.668,car,"rear door glass"),
        (.690,.968,car,"D-pillar taper quarter glass"),
    ]
    # Matte pillars are independent, never overdraw glass with an opaque full-length band.
    for a,b,parent,label in groups:
        lo,hi = (.052,.933) if b<.70 else (.057,.866)
        def g(u,t,y_offset=0):
            x,y,z=greenhouse(a+(b-a)*u,lo+(hi-lo)*t,side)
            return x,y+side*y_offset,z
        patch(label,lambda u,v:g(u,v),samples,7,m["front_side_glass" if b<.35 else "glass"],parent,side<0)
        pts=[g(t/18,0,.005) for t in range(19)]+[g(1,t/8,.005) for t in range(1,9)]+[g(1-t/18,1,.005) for t in range(1,19)]+[g(0,1-t/8,.005) for t in range(1,8)]
        path(label+" folded black frit",pts,.010,m["trim"],parent,1,True)
    for a,b,parent in [(0,.026,front_door),(.339,.365,car),(.665,.696,car),(.964,1,car)]:
        patch("formed door or structural pillar",lambda u,t:greenhouse(a+u*(b-a),t,side),6,10,m["trim"],parent,side<0)
    path("rising quarter belt seam",[greenhouse(t/60,0,side) for t in range(61)],.009,m["trim"],car)
    for center,parent in ((-.126,front_door),(-1.024,car)):
        x,y,z=skin_cage(center,1.157,side)
        path("door pull, rounded ends",[(x+.068,y+side*.009,z),(x+.049,y+side*.026,z+.006),
             (x-.042,y+side*.025,z+.005),(x-.068,y+side*.008,z)],.009,m["body"],parent,2)
    for center in (FRONT,REAR):
        pts=[]
        for i in range(samples+1):
            angle=.021+(pi-.042)*i/samples
            x=center+.448*cos(angle);z=.393+.448*sin(angle)
            _,y,z=skin_cage(x,z,side)
            pts.append((x,y+side*.004,z))
        patch("wheel arch black return lip",lambda u,v:(
            (p:=pts[round(u*samples)])[0],p[1]-side*.034*v,p[2]-.017*v),samples,2,m["trim"],car,side<0)
    def sill(u,v):
        x=-.866+2.025*u
        z=.316+(.142+.016*sin(pi*u))*v
        x,y,z=skin_cage(x,z,side)
        return x,y+side*(.011+.008*sin(pi*v)),z
    patch("textured rocker applique",sill,samples,7,m["trim"],car,side<0)
    path("formed rocker upper reveal",[sill(i/36,.96) for i in range(37)],.004,m["alloy"],car)
    pts=[(1.22,1.151),(1.06,1.147),(.877,1.120),(.945,1.061),(1.082,1.076)]
    shape=[(x,skin_cage(x,z,side)[1]+side*.009,z) for x,z in pts]
    plate_patch("front fender side vent cavity",shape,m["intake"],car,(0,side,0))
    for j in range(3):
        z=1.083+j*.015
        path("fender vent horizontal slat",[(x,skin_cage(x,z,side)[1]+side*.016,z) for x in (.95,1.08,1.193)],.0045,m["atlas"],car)
    if side == -1:
        fuel=[(-1.84+.103*cos(t*tau/40),-1.001,1.07+.071*sin(t*tau/40)) for t in range(40)]
        fuel=[(x,skin_cage(x,z,side)[1]+side*.002,z) for x,_,z in fuel]
        path("fuel filler door recessed perimeter",fuel,.0023,m["trim"],car,1,True)


def roof_and_glass(car,m,n):
    def roof(u,v):
        x=-1.968+2.403*u
        w,z,c=controls(CROWN,x)
        return x,w*(v*2-1),z+(c-z)*(1-abs(v*2-1)**2.2)
    patch("double curvature aluminium roof",roof,n,18,m["body"],car)
    patch("flush panoramic glass laminate",lambda u,v:(
        (p:=roof(.233+.592*u,.092+.816*v))[0],p[1],p[2]+.003),n//2,14,m["roof_glass"],car)
    for nose in (False,True):
        def wind(u,t):
            y=u*2-1
            x0=.987 if nose else -2.181
            x1=.434 if nose else -1.940
            b=controls(BELT,x0);r=controls(CROWN,x1)
            x=x0+(x1-x0)*t+(.087 if nose else -.045)*(1-y*y)*sin(pi*(.24+t*.76))
            z=b[3]+(r[1]-b[3])*t+.025*(1-y*y)
            return x,y*(b[2]*(1-t)+r[0]*t),z
        patch("laminated windscreen" if nose else "heated tailgate glass",wind,28,18,m["windshield" if nose else "glass"],car,not nose)
        pts=[wind(i/32,0) for i in range(33)]+[wind(1,i/14) for i in range(1,15)]+[wind(1-i/32,1) for i in range(1,33)]+[wind(0,1-i/14) for i in range(1,14)]
        path("windscreen frit perimeter" if nose else "tailgate glass surround",pts,.014,m["trim"],car,2,True)
        for base in ([.23,.53] if nose else [.53]):
            a=wind(base,.090);b=wind(base+.30,.16 if nose else .080)
            direction=.010 if nose else -.012
            path("recessed wiper",[(a[0]+direction,a[1],a[2]+.007),(b[0]+direction,b[1],b[2]+.007)],.007,m["trim"],car)
    def spoiler(u,v,lower=False):
        width=.651+.032*u
        y=(v*2-1)*width
        z=1.650+.071*u+.018*(1-abs(v*2-1))
        return -2.076+.222*u,y,z-(.019+.030*u if lower else 0)
    patch("pressed spoiler upper shell",spoiler,12,22,m["body"],car)
    patch("spoiler lower shell",lambda u,v:spoiler(u,v,True),12,22,m["trim"],car,True)
    patch("spoiler molded trailing fascia",lambda u,v:tuple(Vector(spoiler(0,v)).lerp(Vector(spoiler(0,v,True)),u)),4,22,m["body"],car,True)
    for edge in (0,1):
        patch("spoiler end cap",lambda u,v:tuple(Vector(spoiler(u,edge)).lerp(Vector(spoiler(u,edge,True)),v)),12,4,m["body"],car,edge==1)
    path("integrated center stop lamp",[(-2.081,(i/28-.5)*.62,1.650) for i in range(29)],.006,m["optic_red"],car)
    for side in (-1,1):
        rails=[(x,side*(controls(CROWN,x)[0]-.084),controls(CROWN,x)[2]+.007) for i in range(33) for x in [-1.734+i*1.895/32]]
        path("low-profile roof rail",rails,.011,m["trim"],car,1)

    patch("shark fin aerial",lambda u,v:(-1.566+.148*u,(v*2-1)*.030*sin(pi*u),
           1.730+.075*(sin(pi*u)**1.7)*(1.-abs(v*2-1)**1.3)),12,8,m["trim"],car)


def hood(car,m,n):
    def panel(u,v):
        x=.997+(2.343-.997)*u
        _,_,edge,z=controls(BELT,x)
        yy=2*v-1
        crease=.009*cos(5.4*pi*abs(yy))
        return x,yy*edge,z+(.049*(1-abs(yy)**3)+crease*(1-abs(yy)))*(.98-.31*u)
    patch("stamped aluminium bonnet",panel,n,28,m["body"],car)
    for side in (-1,1):
        path("bonnet shut line",[panel(i/46,.11 if side==-1 else .89) for i in range(47)],.0026,m["trim"],car)
    path("bonnet leading shut line",[panel(.992,i/54) for i in range(55)],.0032,m["trim"],car)


# z, x plane at the centre, half-width, sweepback at the wings. Projected face outlines
# use the OEM front/rear views. The sectional definition wraps instead of a vertical plate.
FACE_FRONT=[(.270,2.220,.750,.415),(.322,2.290,.868,.276),(.445,2.404,.933,.176),
 (.638,2.420,.965,.119),(.789,2.424,.986,.113),(.915,2.404,.987,.135),
 (1.045,2.364,.949,.154),(1.103,2.328,.869,.141)]
FACE_REAR=[(.267,2.230,.793,.308),(.324,2.353,.875,.253),(.510,2.416,.930,.155),
 (.700,2.422,.962,.114),(.864,2.405,.976,.119),(.991,2.385,.970,.139),
 (1.110,2.358,.947,.151),(1.243,2.285,.907,.116),(1.305,2.221,.856,.086)]


def face(y,z,rear=False,offset=0):
    x,w,t=controls(FACE_REAR if rear else FACE_FRONT,z)
    return (-(x-t*(abs(y)/w)**3.54+offset) if rear else x-t*(abs(y)/w)**3.54+offset),y,z


def applied(name, outline, mat, car, rear=False, depth=.007):
    sign=-1 if rear else 1
    coords=[Vector((y,z,0)) for y,z in outline]
    mesh_verts=[]
    faces=[]
    # Sample on the swept underlying panel. A single flat fan intersects the
    # bumper where its depth curves, particularly behind the rear number plate.
    divisions=6
    for indices in tessellate_polygon([coords]):
        a,b,c=[coords[i] for i in indices]
        base=len(mesh_verts)
        rows=[]
        for i in range(divisions+1):
            starts=base
            rows.append(starts)
            for j in range(divisions+1-i):
                p=a+(b-a)*(i/divisions)+(c-a)*(j/divisions)
                mesh_verts.append(face(p.x,p.y,rear,depth))
                base+=1
        winding=(Vector(mesh_verts[rows[1]])-Vector(mesh_verts[rows[0]])).cross(
            Vector(mesh_verts[rows[0]+1])-Vector(mesh_verts[rows[0]])).x
        for i in range(divisions):
            for j in range(divisions-i):
                triangle=(rows[i]+j,rows[i+1]+j,rows[i]+j+1)
                faces.append(triangle if winding*sign>0 else triangle[::-1])
                if j<divisions-i-1:
                    triangle=(rows[i]+j+1,rows[i+1]+j,rows[i+1]+j+1)
                    faces.append(triangle if winding*sign>0 else triangle[::-1])
    return surface(name,mesh_verts,faces,mat,car,True)


def fascia(car,m,n,stage):
    for rear,recipe in [(False,FACE_FRONT),(True,FACE_REAR)]:
        low,high=recipe[0][0],recipe[-1][0]
        def fn(u,v):
            z=low+(high-low)*u
            _,w,_=controls(recipe,z)
            return face(w*(2*v-1),z,rear)
        patch("sculpted rear tailgate and valance" if rear else "sculpted front bumper skin",fn,n,52 if stage=="near" else 30,m["body"],car,not rear)
    grille=[(-.573,1.042),(-.524,.935),(-.435,.886),(.436,.886),(.524,.933),(.573,1.042)]
    applied("radiator surround dark molded step",grille,m["trim"],car,depth=.009)
    inside=[(y*.926,.968+(z-.968)*.82) for y,z in grille]
    applied("recessed black radiator core",inside,m["intake"],car,depth=.013)
    path("small satin lip around upper grille",[face(y,z,False,.015) for y,z in grille],.006,m["alloy"],car,1,True)
    for z,num,dx in [(.916,12,0),(.952,13,.018),(.989,13,0)]:
        for i in range(num):
            y=(i-(num-1)*.5)*.076+dx
            loop=[face(y+.043*cos(j*tau/6),z+.016*sin(j*tau/6),False,.020) for j in range(6)]
            path("early HSE dark silver grille cell",loop,.004,m["alloy"],car,0,True)
    for z,w in ((.979,.481),(1.012,.465)):
        path("upper HSE horizontal radiator accent",[face(w*(i/29*2-1),z,False,.024) for i in range(30)],.0045,m["atlas"],car)
    intake=[(-.684,.319),(-.619,.454),(-.531,.628),(-.421,.652),(.421,.652),(.531,.628),(.619,.454),(.684,.319)]
    applied("main bumper dark frame",intake,m["trim"],car,depth=.012)
    applied("lower radiator intake recess",[(y*.86,.47+(z-.47)*.77) for y,z in intake],m["intake"],car,depth=.016)
    for z,w in [(.373,.537),(.425,.517),(.479,.487),(.533,.453),(.573,.426)]:
        path("recessed lower grille vane",[face(w*(i/16*2-1),z,False,.022) for i in range(17)],.007,m["trim"],car)
    applied("lower front satin skid bar",[(-.571,.354),(-.482,.335),(.482,.335),(.571,.354),(.462,.374),(-.462,.374)],m["alloy"],car,depth=.026)
    bumper_line=[(-.646,.380),(-.592,.481),(-.526,.587),(-.417,.630),(.417,.630),(.526,.587),(.592,.481),(.646,.380)]
    path("satin aperture contour", [face(y,z,False,.027) for y,z in bumper_line],.009,m["alloy"],car,2)
    applied("rear step and bumper lower valance",[(-.885,.397),(-.719,.541),(-.587,.536),(-.412,.589),(.412,.589),(.587,.536),(.719,.541),(.885,.397),(.703,.311),(-.703,.311)],m["trim"],car,True,.012)
    applied("tailgate number plate recess",[(-.360,.873),(-.319,1.047),(.319,1.047),(.360,.873)],m["trim"],car,True,.015)
    path("rear liftgate upper brightwork",[face((i/52-.5)*1.67,1.079,True,.018) for i in range(53)],.010,m["alloy"],car)
    for side in [-1,1]:
        local=lambda vec:[(y*side,z) for y,z in vec]
        ft=local([(.505,1.058),(.634,1.066),(.869,1.094),(.955,1.078),(.927,1.038),(.881,.958),(.810,.919),(.529,.907)])
        applied("xenon projector moulded blackout housing",ft,m["intake"],car,depth=.018)
        for yy,z,r in [(side*.624,.949,.035),(side*.757,.960,.040)]:
            pts=[(yy+r*cos(i*tau/36),z+r*.88*sin(i*tau/36)) for i in range(36)]
            applied("satin projector ring surround",pts,m["alloy"],car,depth=.027)
            pupil=[(yy+(y-yy)*.76,z+(zz-z)*.74) for y,zz in pts]
            applied("dark projector clear objective",pupil,m["screen"],car,depth=.030)
            path("soft silver lower projector bezel",
                 [face(yy+r*.90*cos(pi+i*pi/30),z+r*.82*sin(pi+i*pi/30),False,.034) for i in range(31)],
                 .0034,m["atlas"],car)
        drl=local([(.527,.932),(.625,.927),(.753,.934),(.821,.956),(.865,1.002),(.907,1.028)])
        path("Light_Day_early signature bent optic",[face(y,z,False,.033) for y,z in drl],.0065,m["optic_white"],car,2)
        lamp_side="Left" if side==1 else "Right"
        path("Light_Indicator_"+lamp_side+" recessed lens",
             [face(y,z,False,.034) for y,z in local([(.808,.968),(.866,.983),(.895,1.000)])],.004,m["amber"],car)
        applied("crossover fluted clear headlight lens",ft,m["head_glass"],car,depth=.039)
        fog=local([(.647,.621),(.899,.627),(.857,.453),(.702,.454)])
        applied("outer lower air intake",fog,m["intake"],car,depth=.012)
        applied("front recessed fog lens",local([(.715,.484),(.823,.482),(.848,.524),(.700,.525)]),m["optic_white"],car,depth=.023)
        for z in (.548,.574):
            path("outer intake rib",[face(y,z,False,.021) for y in (side*.678,side*.738,side*.878)],.006,m["trim"],car)
        rt=local([(.511,1.101),(.906,1.115),(.964,1.111),(.936,1.072),(.893,.964),(.738,.920),(.515,.921)])
        applied("rear L-shaped smoked edge",rt,m["intake"],car,True,.018)
        applied("Light_Tail wraparound ruby lamp jewel",local([(.541,1.083),(.906,1.095),(.916,1.068),(.870,.981),(.793,.982),(.746,.957),(.550,.961)]),m["red_lens"],car,True,.026)
        reverse=local([(.541,.936),(.761,.936),(.807,.962),(.541,.960)])
        applied("rear satin light-pipe backing",reverse,m["alloy"],car,True,.029)
        applied("rear lower clear reverse lens",reverse,m["head_glass"],car,True,.032)
        path("Light_Brake tail optic internal bar",[face(y,z,True,.036) for y,z in local([(.583,.982),(.765,.982),(.827,1.007),(.885,1.065)])],.0065,m["optic_red"],car,2)
        applied("lower rear red reflector",local([(.762,.479),(.899,.494),(.895,.461),(.785,.446)]),m["red_lens"],car,True,.021)
        exhaust= group("rolled exhaust outlet",(face(side*.648,.347,True)[0],side*.648,.347),car)
        exhaust.rotation_euler.z=pi*.5
        radial("round satin muffler outlet",[(.047,-.025),(.049,.014),(.043,.019),(.039,.018),(.039,-.028)],m["atlas"],exhaust,30 if stage=="near" else 14)
        radial("sooted exhaust bore",[(0,-.028),(.039,-.027)],m["intake"],exhaust,20)


def mirror(car,m,side,n):
    pivot=(.675,side*.995,1.292)
    path("elbow mirror stalk",[(.669,side*.936,1.256),pivot,(.638,side*1.036,1.308)],.017,m["trim"],car,2)
    def cap(u,v):
        a=u*pi;b=v*tau
        q=lambda x:copysign(abs(x)**.72,x)
        return .596+.102*cos(a),side*(1.030+.080*sin(a)*q(cos(b))),1.335+.052*sin(a)*q(sin(b))
    patch("aerodynamic folded-corner mirror cap",cap,14,n,m["body"],car,side>0)
    outline=[(.501,side*(1.030+.071*copysign(abs(cos(i*tau/38))**.70,cos(i*tau/38))),
              1.335+.043*copysign(abs(sin(i*tau/38))**.72,sin(i*tau/38))) for i in range(38)]
    plate_patch("driver mirror reflective glass",outline,m["mirror"],car,(-1,0,0))


def wheels(car,m,n,stage):
    for axle,x in enumerate((FRONT,REAR)):
        for sideindex,side in enumerate((1,-1)):
            hub=group(f"Steer_{axle}_{sideindex}",(x,side*(1.6891 if axle==0 else 1.68402)*.5,RADIUS),car)
            spin=group(f"Grp_Wheel_Steering_Rotating_{axle}_{sideindex}",(0,0,0),hub)
            section=[(.251,-.083),(.289,-.123),(.340,-.129),(.375,-.108),(.386,-.083),(.386,.083),(.375,.107),(.343,.125),(.296,.128),(.257,.112),(.249,.098)]
            radial("255 55 R20 moulded rubber sidewall and tread",[(r,y*side) for r,y in section],m["rubber"],spin,n)
            radial("Style 520 machined rim lip and barrel",[(r,y*side) for r,y in [(.253,.109),(.253,.131),(.246,.137),(.234,.132),(.226,.102),(.225,-.075),(.251,-.080)]],m["atlas"],spin,n)
            radial("machined brake rotor with separate hat",[(r,y*side) for r,y in [(0,.020),(.069,.020),(.074,.051),(.160,.051),(.174,.049),(.173,.041),(.066,.041),(0,.032)]],m["alloy"],spin,n)
            caliper=box("caliper across vented rotor",(.130,side*.059,.107),(.079,.047,.077),m["trim"],hub,.015)
            caliper.rotation_euler.y=-.50
            for k in range(5):
                ang=k*tau/5
                for branch in [-1,1]:
                    loop=[]
                    for r,t,v in [(.045,-.018,.139),(.090,-.022,.142),(.144,-.014,.132),(.225,-.013,.122),(.241,.002,.121),(.235,.015,.124),(.194,.019,.130),(.123,.016,.139),(.053,.018,.138)]:
                        t+=branch*(.008+max(0,r-.083)*.214)
                        loop.append((r*cos(ang)-t*sin(ang),v*side,r*sin(ang)+t*cos(ang)))
                    spoke=plate_patch("Style 520 swept split five spokes",loop,m["atlas"],spin,(0,side,0))
                    solid=spoke.modifiers.new("cast wall","SOLIDIFY");solid.thickness=.009
            radial("alloy clean center cap",[(r,y*side) for r,y in [(0,.144),(.037,.144),(.049,.138),(.066,.121)]],m["alloy"],spin,32 if n>40 else 20)
            for k in range(5):
                a=k*tau/5
                lug=group("recessed fastening axis",(.048*cos(a),side*.141,.048*sin(a)),spin)
                radial("wheel lug",[(r,y*side) for r,y in [(0,0),(.009,0),(.008,.007),(0,.007)]],m["alloy"],lug,7)


def branding(car,m):
    font=bpy.data.fonts.load(str(ROOT/"assets/textures/city-font.otf"),check_existing=True)
    for rear in (False,True):
        z=.962 if rear else .746
        side=-1 if rear else 1
        board_x=[face(y,z+t,rear)[0]*side for y in (-.22,0,.22) for t in (-.07,0,.07)]
        xx=side*(max(board_x)+.014)
        p="Rear" if rear else "Front"
        plate=box(p+" 440 x 140 mm pressed plate",(xx,0,z),(.006,.44,.14),m["blue"],car,.002)
        basis=Matrix(((0,0,side),(side,0,0),(0,1,0)))
        tx=xx+side*.005
        plate_lettering(p+" game plate "+PLATE,font,(tx,0,z),basis,m["type"],car)
        outline=[(tx,y,z+zz) for y,zz in [(-.214,-.063),(-.214,.063),(.214,.063),(.214,-.063)]]
        path(p+" narrow painted plate border",outline,.0018,m["type"],car,0,True)
        for y in (-.1125,.1125):
            box(p+" plate fixing",(tx,y,z+.057),(.003,.008,.008),m["alloy"],car,.002)
        if rear:
            path("Light_Tail_license_plate_top_fixture",[(xx-.012,-.185,z+.079),(xx-.012,.185,z+.079)],.0045,m["type"],car)
        bz=1.133 if rear else 1.109
        bx=face(0,bz,rear,.027)[0]
        make_text(p+" spaced bonnet or liftgate lettering","R A N G E   R O V E R",font,(bx,0,bz),basis,.038,m["atlas"],car,1.13)
    make_text("Tailgate SPORT grade marking","S P O R T",font,face(.451,.947,True,.041),Matrix(((0,0,-1),(-1,0,0),(0,1,0))),.027,m["atlas"],car)


def make(stage):
    n,s,inside=DETAILS[stage]
    m=palette()
    m["body"]=paint("Body",(.012,.014,.018,1),.235,.47,.66)
    m["alloy"]=paint("dark atlas satin",(.32,.33,.34,1),.31,.68,.21)
    m["glass"]=paint("rear solar tinted glass",(.015,.022,.029,.74),.20,.0,.55)
    m["front_side_glass"]=paint("front side glass",(.022,.033,.041,.50),.17,0,.53)
    m["windshield"]=paint("windshield low iron glass",(.031,.051,.066,.30),.14,0,.55)
    m["head_glass"]=paint("clear lamp polycarbonate",(.30,.37,.41,.16),.12,0,.48)
    car=group("RRS_L494_2015_BLACK")
    car["game_vehicle_id"]="RRS_L494_2015_BLACK"
    car["game_plate_text"]=PLATE
    car["generation"]="exterior-blueprint-v2"
    car["lod"]=stage
    d=group("Grp_Door_Left_0",(.922,.944,.858),car)
    roof_and_glass(car,m,n)
    hood(car,m,n)
    fascia(car,m,n,stage)
    for side in (-1,1):
        for x0,x1,label in [(-BODY,-1.240,"rear quarter panel"),
                            (-1.235,-.174,"rear passenger door outer"),
                            (-.169,.921,"front passenger door outer"),
                            (.926,BODY,"front wing outer")]:
            body(label,x0,x1,side,m["body"],car,s)
        if side==1:
            old=bpy.data.objects.get("front passenger door outer.001")
            if not old or old.parent!=car:
                old=[o for o in car.children if o.name.startswith("front passenger door outer")][-1]
            old.parent=d
            old.location=-d.location
        mirror(d if side==1 else car,m,side,18 if stage=="near" else 10)
        side_trim(car,m,side,s,d)
    for child in list(d.children):
        if child.location.length<.00001:
            child.location=-d.location
    wheels(car,m,n,stage)
    branding(car,m)
    if inside or stage=="middle":
        existing=set(bpy.data.objects)
        cabin(car,m)
        if stage=="middle":
            for component in set(bpy.data.objects)-existing:
                if component.type == "CURVE":
                    component.data.bevel_resolution = 0
                elif component.type == "MESH" and len(component.data.polygons) > 110:
                    reduction=component.modifiers.new("Distance cabin simplification","DECIMATE")
                    reduction.ratio=.54
        # Close the void between the existing instrument shelf and new windshield foot.
        patch("matte dashboard windscreen demister scuttle",lambda u,v:(
            .66+.366*v,(u*2-1)*(.841+.066*v),1.112+.095*v-.027*(u*2-1)**2),26,9,m["leather"],car)
    return car


def export(folder):
    folder.mkdir(parents=True,exist_ok=True)
    for stage in ("near","middle","traffic"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.unit_settings.system="METRIC"
        ob=make(stage)
        for curve in bpy.data.curves:
            if hasattr(curve,"resolution_u"):
                curve.resolution_u=6 if stage=="near" else 3
                curve.render_resolution_u=curve.resolution_u
        if stage=="near":
            bpy.ops.wm.save_as_mainfile(filepath=str(folder/"rrs_l494_exterior.blend"),compress=True)
        bpy.ops.export_scene.gltf(filepath=str(folder/f"rrs_l494_exterior_{stage}.glb"),
                                 export_format="GLB",export_extras=True,export_apply=True)
        print("EXTERIOR_EXPORT",stage,len(ob.children),flush=True)


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("output",type=Path)
    export(p.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []).output.resolve())
