"""Author the MY2015 L494 HSE reference reconstruction from an empty scene.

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
from mathutils.geometry import delaunay_2d_cdt, tessellate_polygon
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_r24_l494 import cabin, controls, make_text, palette, plate_lettering, ROOT, PLATE
from build_v10_l494 import group, paint, radial, surface, tube, box
from l494_reference_surfaces import (
    FRONT_AXLE as FRONT, REAR_AXLE as REAR, TIPS as BODY, ROOF,
    belt_profile, bonnet_point, greenhouse_point, roof_point, roof_profile,
    section_curves, side_position, side_surface, station, subdivision_grid,
    windshield_point,
)

RADIUS = .386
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
    return side_position(x,z,side,face)


def body(name,x0,x1,side,mat,parent,samples):
    return side_surface(name,x0,x1,side,mat,parent,face,max(7,samples//2))


def greenhouse(u,t,side):
    return greenhouse_point(u,t,side)


def side_trim(car,m,side,samples,dr):
    front_door = dr if side==1 else car
    groups=[
        (0.024,.340,front_door,"front door glass"),
        (.364,.668,car,"rear door glass"),
        (.690,.968,car,"D-pillar taper quarter glass"),
    ]
    # Mount the weather seals along the same loft as the glazing so that the
    # upper and lower edge do not open up between the hood and roof stations.
    for a,b,parent in ((0,.351,front_door),(.351,1,car)):
        for lo,hi in ((0,.057),(.891,1.)):
            subdivision_grid("formed window perimeter weather seal",
                lambda u,v:greenhouse(a+(b-a)*u,lo+(hi-lo)*v,side),12,3,m["trim"],parent,side<0)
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
            x=center+.438*cos(angle);z=.255+.553*sin(angle)
            _,y,z=skin_cage(x,z,side)
            pts.append((x,y+side*.004,z))
        patch("wheel arch black return lip",lambda u,v:(
            (p:=pts[round(u*samples)])[0],p[1]-side*.038*v,p[2]-.013*v),samples,3,m["trim"],car,side<0)
        patch("deep dark inner wing tub",lambda u,v:(
            (p:=pts[round(u*samples)])[0],p[1]-side*.032-side*.198*v,p[2]-.008-.071*v),
            samples,5,m["intake"],car,side<0)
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
    subdivision_grid("pressed aluminium roof through registered stations",roof_point,n//3,12,m["body"],car)
    subdivision_grid("flush panoramic glass laminate",lambda u,v:(
        (p:=roof_point(.188+.654*u,.082+.836*v))[0],p[1],p[2]+.004),n//4,12,m["roof_glass"],car)
    for nose in (False,True):
        def wind(u,t):
            return windshield_point(u,t,nose)
        subdivision_grid("laminated windscreen" if nose else "heated tailgate glass",
            wind,16,12,m["windshield" if nose else "glass"],car,not nose)
        pts=[wind(i/32,0) for i in range(33)]+[wind(1,i/14) for i in range(1,15)]+[wind(1-i/32,1) for i in range(1,33)]+[wind(0,1-i/14) for i in range(1,14)]
        path("windscreen frit perimeter" if nose else "tailgate glass surround",pts,.014,m["trim"],car,2,True)
        for base in ([.23,.53] if nose else [.53]):
            a=wind(base,.090);b=wind(base+.30,.16 if nose else .080)
            direction=.010 if nose else -.012
            path("recessed wiper",[(a[0]+direction,a[1],a[2]+.007),(b[0]+direction,b[1],b[2]+.007)],.007,m["trim"],car)
    def spoiler(u,v,lower=False):
        width=.651+.032*u
        y=(v*2-1)*width
        x=station(976)+(station(915)-station(976))*u
        _,edge,crown=roof_profile(station(915))
        z=edge+(crown-edge)*(1-abs(v*2-1)**2.2)+.010-.036*(1-u)
        return x,y,z-(.019+.030*u if lower else 0)
    patch("pressed spoiler upper shell",spoiler,12,22,m["body"],car)
    patch("spoiler lower shell",lambda u,v:spoiler(u,v,True),12,22,m["trim"],car,True)
    patch("spoiler molded trailing fascia",lambda u,v:tuple(Vector(spoiler(0,v)).lerp(Vector(spoiler(0,v,True)),u)),4,22,m["body"],car,True)
    for edge in (0,1):
        patch("spoiler end cap",lambda u,v:tuple(Vector(spoiler(u,edge)).lerp(Vector(spoiler(u,edge,True)),v)),12,4,m["body"],car,edge==1)
    path("integrated center stop lamp",[(-2.081,(i/28-.5)*.62,1.650) for i in range(29)],.006,m["optic_red"],car)
    for side in (-1,1):
        rails=[(x,side*(roof_profile(x)[0]-.084),roof_profile(x)[2]+.007) for i in range(33) for x in [station(856)+(station(506)-station(856))*i/32]]
        path("low-profile roof rail",rails,.011,m["trim"],car,1)

    patch("shark fin aerial",lambda u,v:(-1.566+.148*u,(v*2-1)*.030*sin(pi*u),
           1.730+.075*(sin(pi*u)**1.7)*(1.-abs(v*2-1)**1.3)),12,8,m["trim"],car)


def hood(car,m,n):
    subdivision_grid("stamped aluminium bonnet through registered stations",
                     bonnet_point,n//3,16,m["body"],car)
    for side in (-1,1):
        path("bonnet folded highlight",[bonnet_point(i/46,.12 if side==-1 else .88)
             for i in range(47)],.0012,m["body"],car)
    # Return flanges close the space at the front of the lid.
    def return_flange(u,v):
        x,y,z=bonnet_point(1,v)
        return x-.039*u,y,z-.045*u
    subdivision_grid("formed bonnet leading return",return_flange,4,18,m["body"],car,True)


# z, x plane at the centre, half-width, sweepback at the wings. Projected face outlines
# use the OEM front/rear views. The sectional definition wraps instead of a vertical plate.
FACE_FRONT=[
    (.242,2.237,.738,.260),(.310,2.344,.842,.201),
    (.422,2.387,.913,.111),(.570,2.393,.953,.092),
    (.724,2.390,.980,.091),(.875,2.363,.992,.116),
    (1.002,2.354,.976,.139),(1.106,2.321,.936,.156),
]
FACE_REAR=[
    (.243,2.131,.761,.208),(.314,2.276,.853,.195),
    (.469,2.367,.918,.157),(.616,2.419,.966,.119),
    (.757,2.405,.982,.112),(.881,2.396,.981,.115),
    (.990,2.373,.978,.128),(1.102,2.350,.961,.130),
    (1.187,2.294,.927,.108),(1.234,2.262,.885,.091),
]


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


# Lens landmarks digitized from Marelli Parts Lighting EN, PDF p.272.
# Source pixel coordinates use the 1020 x 1500 page raster. The supplier's
# isolated assemblies are not orthographic: map position to the existing OEM
# fascia envelope and keep projection depth an editable estimate.
HEADLAMP = [(82,583),(85,558),(103,537),(119,529),(125,517),
            (195,516),(242,511),(274,503),(287,511),(289,548),
            (282,574),(263,587),(219,599),(148,609),(105,613),(89,608)]
TAILLAMP = [(81,1077),(176,1077),(221,1080),(264,1091),(285,1098),
            (289,1116),(273,1121),(259,1136),(251,1157),
            (246,1186),(80,1190),(77,1178)]


def lamp_points(samples, side, rear=False):
    if rear:
        return [(side*(.518+(x-77)*.00201), 1.117-(y-1077)*.00173) for x,y in samples]
    return [(side*(.534+(x-82)*.00192), 1.080-(y-503)*.00155) for x,y in samples]


def inside_loop(point, loop):
    y,z=point
    inside=False
    for (y0,z0),(y1,z1) in zip(loop,loop[1:]+loop[:1]):
        if (z0>z)!=(z1>z) and y<(y1-y0)*(z-z0)/(z1-z0)+y0:
            inside=not inside
    return inside


def fascia_skin(car, material, name, rear, stage, apertures):
    recipe=FACE_REAR if rear else FACE_FRONT
    low, high=recipe[0][0],recipe[-1][0]
    rows,columns=(33,48) if stage=="near" else (21,33)
    def profile(row, col):
        z=low+(high-low)*row/rows
        _,width,_=controls(recipe,z)
        return (width*(2*col/columns-1),z)
    outlines=[[profile(0,c) for c in range(columns)]
              +[profile(r,columns) for r in range(rows)]
              +[profile(rows,c) for c in range(columns,0,-1)]
              +[profile(r,0) for r in range(rows,0,-1)], *apertures]
    points=[]
    edges=[]
    for loop in outlines:
        offset=len(points)
        points.extend(loop)
        edges.extend((offset+i,offset+(i+1)%len(loop)) for i in range(len(loop)))
    for r in range(1,rows):
        for c in range(1,columns):
            point=profile(r,c)
            if not any(inside_loop(point,loop) for loop in apertures):
                points.append(point)
    vertices,_,triangles,*_=delaunay_2d_cdt([Vector(p) for p in points],edges,[],0,1.e-6)
    faces=[]
    for tri in triangles:
        yz=sum((vertices[i] for i in tri),Vector((0,0)))/3
        if not inside_loop(yz,outlines[0]) or any(inside_loop(yz,loop) for loop in apertures):
            continue
        faces.append(tri[::-1] if rear else tri)
    return surface(name,[face(*point,rear) for point in vertices],faces,material,car,True)


def lamp_seal(name, loop, car, material, rear, step):
    lip=[face(y,z,rear,d) for d in (0.,step) for y,z in loop]
    n=len(loop)
    # The pocket walls must be visible looking down into the headlamp.
    verts=lip+lip
    rim=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    faces=rim+[tuple(i+2*n for i in reversed(q)) for q in rim]
    surface(name,verts,faces,material,car,False)


def optical_guide(name, controls_px, side, car, material, thickness, depth, rear=False, closed=False):
    pts=lamp_points(controls_px,side,rear)
    path(name,[face(y,z,rear,depth) for y,z in pts],thickness,material,car,2,closed)


def front_optics(side,car,m,outline,stage):
    lamp_seal("molded headlamp aperture sidewall",outline,car,m["trim"],False,-.061)
    applied("inset headlight black backing pan",outline,m["intake"],car,depth=-.061)
    inner=[(90,579),(97,561),(112,549),(149,547),(160,553),(168,566),
           (167,581),(160,592),(144,600),(114,602),(98,596)]
    optical_guide("inboard rounded rectangular D3S reflector bezel",inner,side,car,m["alloy"],.0055,-.036,closed=True)
    applied("inboard ribbed reflector chamber",lamp_points([(100,580),(107,564),(120,556),(148,555),
            (157,562),(158,577),(149,589),(115,591),(104,587)],side),m["reflector"],car,depth=-.044)
    if stage=="near":
        for x in (115,123,131,139,147):
            optical_guide("formed inboard reflector flute",
                [(x,563),(x-2,573),(x,585)],side,car,m["optics_metal"],.0017,-.040)
    optical_guide("inboard reflector lower light pipe",[(101,583),(109,591),(127,593),(148,589),(158,578)],
                  side,car,m["optic_white"],.004,-.030)
    y,z=lamp_points([(212,544)],side)[0]
    segments=40 if stage=="near" else 24
    ring=[(y+.047*cos(i*tau/segments),z+.040*sin(i*tau/segments)) for i in range(segments)]
    path("single outboard xenon projector surround",
         [face(u,v,False,-.032) for u,v in ring],.005,m["alloy"],car,1,True)
    patch("convex tinted projector objective",lambda u,v:face(
        y+.041*u*cos(v*tau),z+.035*u*sin(v*tau),False,-.038+.018*(1-u*u)),
        7,segments,m["screen"],car)
    optical_guide("Light_Day rising outer light guide",
                  [(164,594),(185,593),(208,589),(227,584),(240,577),(250,567),
                   (255,554),(257,539),(257,526)],side,car,m["optic_white"],.005,-.022)
    suffix="Left" if side==1 else "Right"
    for i in range(4 if stage=="near" else 2):
        x=266+i*3
        optical_guide("Light_Indicator_"+suffix+" segmented outer marker",
                      [(x,557-i*4),(x+1,545-i*4),(x,534-i*4)],side,car,m["amber"],.0028,-.024)
    applied("clear swept headlamp glazing",outline,m["head_glass"],car,depth=.003)


def rear_optics(side,car,m,outline,stage):
    lamp_seal("rear lamp aperture sidewall",outline,car,m["trim"],True,-.030)
    applied("recessed rear lamp backing pan",outline,m["intake"],car,True,-.030)
    core=[(99,1090),(117,1083),(196,1084),(215,1090),(222,1106),
          (222,1124),(216,1138),(198,1147),(120,1148),(108,1141),(100,1127)]
    wing=[(224,1091),(248,1095),(276,1103),(280,1110),(269,1116),
          (255,1126),(243,1144),(224,1147),(228,1125),(228,1108)]
    for name,loop in (("inner stop lamp cell",core),("folded outer red wing",wing)):
        applied("Light_Tail "+name,lamp_points(loop,side,True),m["red_lens"],car,True,-.010)
    optical_guide("Light_Brake inner running light guide",
                  [(117,1095),(111,1107),(112,1120),(117,1131),(128,1137),
                   (190,1137),(202,1132),(209,1121)],side,car,m["optic_red"],.004,-.004,True)
    clear=[(88,1161),(240,1157),(237,1178),(88,1184)]
    applied("lower broad silver reverse and indicator reflector",lamp_points(clear,side,True),m["alloy"],car,True,-.017)
    for i in range(13 if stage=="near" else 6):
        x=94+i*(130/(12 if stage=="near" else 5))
        optical_guide("reverse lens molded flutes",[(x,1179),(x+1,1163)],side,
                      car,m["atlas"],.0018,-.008,True)
    applied("lower clear ribbed reverse lens",lamp_points(clear,side,True),m["head_glass"],car,True,-.003)
    applied("clear rear outer lens cover",outline,m["head_glass"],car,True,.002)


# Two contours from the HSE grille on MY2015 p.24, corroborated by D711293.
# The outer panel remains gloss black. Two Atlas webs sit below its edge.
GRILLE_RIM=[(-.561,1.063),(-.545,1.028),(-.538,.988),(-.528,.944),
            (-.505,.908),(-.449,.894),(.449,.894),(.505,.908),
            (.528,.944),(.538,.988),(.545,1.028),(.561,1.063)]
GRILLE_THROAT=[(-.515,1.039),(-.500,1.017),(-.493,.986),(-.482,.951),
               (-.462,.929),(-.422,.923),(.422,.923),(.462,.929),
               (.482,.951),(.493,.986),(.500,1.017),(.515,1.039)]


def front_grille(car,m,stage):
    n=len(GRILLE_RIM)
    def rim_point(u,v):
        i=min(n-1,int(u*n))
        f=u*n-i
        outer=Vector(GRILLE_RIM[i]).lerp(Vector(GRILLE_RIM[(i+1)%n]),f)
        inner=Vector(GRILLE_THROAT[i]).lerp(Vector(GRILLE_THROAT[(i+1)%n]),f)
        yz=outer.lerp(inner,v)
        return face(yz.x,yz.y,False,-.029*v+.007*sin(pi*v))
    patch("HSE gloss black grille return into nose",rim_point,n*4,5,m["grille_black"],car)
    applied("deep dark radiator grille backing",GRILLE_THROAT,m["intake"],car,depth=-.045)
    for row,(width,z) in enumerate(((.477,1.017),(.462,.955))):
        half_height=.011
        for edge in (-1,1):
            path("satin Atlas strip along the punched grille",
                 [face(y,z+edge*half_height,False,-.007) for y in (-width,-width*.5,0,width*.5,width)],
                 .0024,m["grille_atlas"],car,1)
        cell_w=2*width/9
        for i in range(9):
            mid=-width+(i+.5)*cell_w
            cell=[(mid-cell_w*.5,z),(mid-cell_w*.23,z+.010),
                  (mid+cell_w*.23,z+.010),(mid+cell_w*.5,z),
                  (mid+cell_w*.23,z-.010),(mid-cell_w*.23,z-.010)]
            path("Atlas flattened grille cell", [face(y,h,False,-.006) for y,h in cell],
                 .0028 if stage=="traffic" else .0033,m["grille_atlas"],car,0,True)
        if row==1:
            ellipse=[(.326+.052*cos(i*tau/36),z+.019*sin(i*tau/36)) for i in range(36)]
            applied("oval black green radiator badge",ellipse,m["badge"],car,depth=.001)
            path("oval radiator badge satin rim",[face(y,h,False,.003) for y,h in ellipse],
                 .0019,m["grille_atlas"],car,1,True)
    for y in (-.321,-.162,0,.162,.321):
        path("vertical ties behind the Atlas grille",
             [face(y,z,False,-.020) for z in (.967,1.005)],.0026,m["grille_black"],car)


def front_valance(car,m,stage):
    # JLR D726083, fig. 5. Calibrate the separated fog lamps, outboard
    # vents, twin central bars and broad pressed silver insert to the nose.
    def fit(samples,side=1):
        return [(side*(x-380)*.00425,.316+(434-y)*.00369) for x,y in samples]
    central=[(225,415),(233,391),(248,355),(261,344),(277,337),
             (483,337),(499,345),(511,363),(525,393),(535,417),
             (515,428),(247,428)]
    applied("deep charcoal central bumper surround",fit(central),m["trim"],car,depth=.016)
    # Keep the central black cooling aperture broad, with a physical
    # rounded transverse bar above the narrower lower air channel.
    opening=[(243,380),(252,361),(263,352),(494,352),(506,360),
             (516,380),(510,399),(248,399)]
    applied("continuous upper radiator air opening",fit(opening),m["intake"],car,depth=.020)
    def beam(u,v):
        x=249+263*u
        y=369+13*v
        lateral,height=fit([(x,y)])[0]
        return face(lateral,height,False,.023+.008*sin(pi*v))
    patch("swept black cooling crossbar",beam,22,5,m["grille_black"],car,True)
    skid=[(257,414),(263,403),(275,385),(290,382),(476,382),
          (488,392),(499,412),(495,427),(266,427)]
    applied("wide satin pressed HSE lower bumper insert",fit(skid),m["alloy"],car,depth=.027)
    for x in (301,417):
        outline=fit([(x-11,420),(x-7,406),(x,401),(x+44,401),
                     (x+51,405),(x+60,420),(x+47,425),(x-1,425)])
        applied("dark cooling slot in the Atlas lower blade",outline,m["intake"],car,depth=.031)
    for side in (1,-1):
        vent=[(514,329),(533,323),(579,324),(587,330),(585,349),
              (577,362),(568,370),(531,370),(522,360)]
        applied("separate outboard bumper opening",fit(vent,side),m["intake"],car,depth=.016)
        for y in (333,355,365):
            pts=fit([(526+(y-333)*.28,y),(572+(333-y)*.10,y-1)],side)
            path("dark outboard vent vane",[face(h,z,False,.024) for h,z in pts],
                 .0043,m["alloy"] if y==333 else m["trim"],car)
        if stage=="near":
            for x in range(531,574,8):
                pts=fit([(x,330),(x+4,342)],side)
                path("secondary outer vent lattice",[face(h,z,False,.025) for h,z in pts],
                     .0015,m["atlas"],car)
        fog=[(532,347),(578,345),(575,354),(567,362),(541,362)]
        applied("Atlas fog-lamp cradle inside bumper bay",fit(fog,side),m["grille_atlas"],car,depth=.027)
        glass=[(539,350),(572,349),(568,357),(545,358)]
        applied("fog lamp glass integrated in the bumper bay",fit(glass,side),m["reflector"],car,depth=.033)
        lower=[(546,387),(575,387),(569,393),(551,394)]
        applied("lower tow-eye access finisher",fit(lower,side),m["grille_atlas"],car,depth=.021)


def fascia(car,m,stage):
    for rear,reference in ((False,HEADLAMP),(True,TAILLAMP)):
        apertures=[lamp_points(reference,side,rear) for side in (-1,1)]
        name="sculpted rear tailgate and valance" if rear else "sculpted front bumper skin"
        cutouts=apertures if rear else [*apertures,GRILLE_RIM]
        fascia_skin(car,m["body"],name,rear,stage,cutouts)
        for side,outline in zip((-1,1),apertures):
            if rear:
                rear_optics(side,car,m,outline,stage)
            else:
                front_optics(side,car,m,outline,stage)

    front_grille(car,m,stage)
    front_valance(car,m,stage)
    applied("rear step and bumper lower valance",[(-.885,.397),(-.719,.541),(-.587,.536),(-.412,.589),(.412,.589),(.587,.536),(.719,.541),(.885,.397),(.703,.311),(-.703,.311)],m["trim"],car,True,.012)
    applied("tailgate number plate recess",[(-.360,.873),(-.319,1.047),(.319,1.047),(.360,.873)],m["trim"],car,True,.015)
    for side in [-1,1]:
        local=lambda vec:[(y*side,z) for y,z in vec]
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
        if rear:
            bz=1.133
            bx=face(0,bz,True,.027)[0]
            make_text("Tailgate lettering","R A N G E   R O V E R",font,(bx,0,bz),basis,.038,m["atlas"],car,1.13)
        else:
            for char, y in zip("RANGEROVER",(-.302,-.245,-.188,-.131,-.074,.074,.131,.188,.245,.302)):
                bz=1.083+.006*(1-(y/.31)**2)
                make_text("Bonnet raised "+char,char,font,face(y,bz,False,.004),basis,
                          .033,m["grille_atlas"],car,1.0)
    make_text("Tailgate SPORT grade marking","S P O R T",font,face(.451,.947,True,.041),Matrix(((0,0,-1),(-1,0,0),(0,1,0))),.027,m["atlas"],car)


def make(stage):
    n,s,inside=DETAILS[stage]
    m=palette()
    m["body"]=paint("Body",(.009,.011,.015,1),.24,.33,.78)
    m["alloy"]=paint("dark atlas satin",(.32,.33,.34,1),.31,.68,.21)
    m["glass"]=paint("rear solar tinted glass",(.015,.022,.029,.74),.20,.0,.55)
    m["front_side_glass"]=paint("front side glass",(.022,.033,.041,.50),.17,0,.53)
    m["windshield"]=paint("windshield low iron glass",(.031,.051,.066,.30),.14,0,.55)
    m["grille_black"]=paint("moulded piano black grille surround",(.010,.011,.013,1),.24,.06,.28)
    m["grille_atlas"]=paint("HSE Atlas satin grille",(.18,.19,.20,1),.36,.56,.16)
    m["reflector"]=paint("smoked lamp reflector",(.076,.087,.10,1),.29,.48,.21)
    m["optics_metal"]=paint("reflector fluted anodised metal",(.21,.23,.26,1),.33,.56,.12)
    m["badge"]=paint("black green grille badge",(.021,.051,.033,1),.24,.24,.44)
    m["head_glass"]=paint("clear lamp polycarbonate",(.30,.37,.41,.16),.12,0,.48)
    car=group("RRS_L494_2015_BLACK")
    car["game_vehicle_id"]="RRS_L494_2015_BLACK"
    car["game_plate_text"]=PLATE
    car["generation"]="exterior-registered-loft-v5-hse-nose"
    car["lod"]=stage
    d=group("Grp_Door_Left_0",(station(310),.944,.858),car)
    roof_and_glass(car,m,n)
    hood(car,m,n)
    fascia(car,m,stage)
    for side in (-1,1):
        for x0,x1,label in [(-BODY,station(746)-.0024,"rear quarter panel"),
                            (station(746)+.0024,station(575)-.0022,"rear passenger door outer"),
                            (station(575)+.0022,station(310)-.0024,"front passenger door outer"),
                            (station(310)+.0024,BODY,"front wing outer")]:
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
        # The reused flat inner liner protrudes through the swept outer rear
        # corners and through both lamp pockets. Follow the skin at a fixed
        # interior setback while retaining the finished cargo area.
        liner=bpy.data.objects.get("Inside tailgate padded")
        bpy.data.objects.remove(liner,do_unlink=True)
        patch("inside tailgate padded swept liner",
              lambda u,v:face((v*2-1)*.88,.60+.54*u,True,-.091),
              13,18,m["leather"],car,True)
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


def export(folder,reset_scene=True):
    folder.mkdir(parents=True,exist_ok=True)
    for stage in ("near","middle","traffic"):
        if reset_scene:
            bpy.ops.wm.read_factory_settings(use_empty=True)
        else:
            for obj in list(bpy.data.objects):
                bpy.data.objects.remove(obj,do_unlink=True)
            for mat in list(bpy.data.materials):
                bpy.data.materials.remove(mat)
        bpy.context.scene.unit_settings.system="METRIC"
        ob=make(stage)
        for curve in bpy.data.curves:
            if hasattr(curve,"resolution_u"):
                curve.resolution_u=6 if stage=="near" else 3
                curve.render_resolution_u=curve.resolution_u
        bpy.ops.export_scene.gltf(filepath=str(folder/f"rrs_l494_exterior_{stage}.glb"),
                                 export_format="GLB",export_extras=True,export_apply=True)
        if stage=="near":
            section_curves(ob)
            bpy.ops.wm.save_as_mainfile(filepath=str(folder/"rrs_l494_exterior.blend"),compress=True)
        print("EXTERIOR_EXPORT",stage,len(ob.children),flush=True)


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("output",type=Path)
    export(p.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []).output.resolve())
