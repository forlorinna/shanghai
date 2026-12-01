"""Fresh exterior from registered HSE photographs and dimensional plates.

The build opens no exterior asset. Only mesh/NURBS utilities, the fixed
licence plate character geometry, and the playable cabin interfaces are shared.
"""
import argparse
import json
from math import cos, sin, sqrt, pi, tau
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt, tessellate_polygon

sys.path.insert(0, str(Path(__file__).resolve().parent))
from l494_rear_folds import REAR_FACE_EDGE, REAR_FOLDS
from build_l494_body_reset import panel, bezier, cubic
from build_r24_l494 import cabin, palette, plate_lettering, PLATE, ROOT
from build_v10_l494 import box, group, paint, radial, surface

REFERENCE = ROOT / "references/range_rover_l494_2015/blueprint"
BONNET_PLAN = json.loads((ROOT / "references/l494_2015/bonnet-plan.json").read_text())
DRAWING = json.loads((ROOT / "references/l494_2015/exterior-drawing.json").read_text())
A_PILLAR = json.loads((ROOT / "references/l494_2015/a-pillar.json").read_text())
GUIDES = json.loads((REFERENCE / "body-guides.json").read_text())
SURFACE_CHECKS = {}
BADGE = json.loads((REFERENCE / "badge-guides.json").read_text())
REG = GUIDES["side_registration"]
AXLES = (1.609, -1.31454)
TRACKS = (1.68910, 1.68402)
RADIUS = .3945
GRIDS = {"master": (48, 13, 3), "near": (34, 10, 1), "middle": (22, 8, 1), "traffic": (14, 6, 1)}


def true_x(px):
    for a, b, xa, xb in zip(REG["longitudinal_pixels"], REG["longitudinal_pixels"][1:],
                            REG["longitudinal_metres"], REG["longitudinal_metres"][1:]):
        if px <= b:
            return xa + (xb-xa)*(px-a)/(b-a)
    return REG["longitudinal_metres"][-1]


def true_z(px):
    return (REG["ground_px"]-px)*REG["roof_height_m"]/(REG["ground_px"]-REG["roof_px"])


def stations(rows):
    return sorted((true_x(r[0]),*r[1:]) for r in rows)


# The top profile is registered independently from the shoulder envelope.
ROOF = stations([(353,.686,259),(365,.723,254),(389,.761,253),(422,.765,254),
                 (470,.761,255),(515,.747,257),(546,.730,260),(570,.705,264),(578,.692,265)])
WAIST = stations([(164,.902,318),(226,.948,305),(289,.936,308),(343,.945,307),
                  (409,.955,305),(468,.969,304),(524,.970,304),(579,.951,304),(615,.915,306)])
FLANK = stations([(145,.853,.919),(171,.905,.952),(218,.931,.985),(273,.924,.976),(331,.921,.964),
                  (410,.926,.969),(471,.930,.985),(524,.939,.9915),(571,.928,.986),(609,.889,.950)])
# z, half-width, longitudinal centre and corner, fitted separately from the
# grille/tail panel in the brochure elevations and the plan-view corner return.
NOSE = [(.26,.736,2.17,1.97),(.33,.845,2.32,2.08),(.50,.935,2.421,2.157),
        (.66,.968,2.425,2.183),(.86,.992,2.377,2.176),(1.045,.969,2.345,2.136),
        (1.151,.900,2.288,2.10),(1.198,.850,2.227,2.082)]
# Retain the production widths and light apertures. The longitudinal fold
# positions come from the angular study, between the sill and the glass joint.
TAIL_WIDTHS = [(.254,.699),(.32,.830),(.398,.880),(.47,.918),(.538,.944),
               (.653,.970),(.751,.983),(.950,.984),(1.075,.979),(1.194,.973),(1.232,.899)]
TAIL_PROFILE = [(.254,-2.133,.172),(.32,-2.170,.140)] + [
    (z,x,return_depth) for z,x,_,return_depth in REAR_FOLDS if z<=1.294
]
TAIL_START,TAIL_END = TAIL_WIDTHS[0][0],TAIL_WIDTHS[-1][0]


def tail_edges(z):
    half_width,=cubic(TAIL_WIDTHS,z)
    for a,b in zip(TAIL_PROFILE,TAIL_PROFILE[1:]):
        if z<=b[0]:
            t=max(0.,(z-a[0])/(b[0]-a[0]))
            center=a[1]+(b[1]-a[1])*t
            turn=a[2]+(b[2]-a[2])*t
            return half_width,center,center+turn
    raise ValueError(f"Tail section outside its profile: {z}")


def front_outline(points):
    reg=DRAWING["front_sheet"]["registration"]
    a,b=reg["reference_x_centres_px"]
    scale=reg["front_track_mm"]*.001/(b-a)
    return [((x-reg["centre_x_px"])*scale,
             reg["fascia_top_height_m"]+(reg["fascia_top_reference_y_px"]-z)*scale) for x,z in points]


def rear_outline(points):
    reg=DRAWING["rear_sheet"]["registration"]
    a,b=reg["reference_x_centres_px"]
    scale=reg["rear_track_mm"]*.001/(b-a)
    return [((x-reg["centre_x_px"])*scale,(reg["tyre_ground_y_px"]-z)*scale) for x,z in points]


FRONT_SHEET=DRAWING["front_sheet"]
REAR_SHEET=DRAWING["rear_sheet"]
HEADLAMP=front_outline(FRONT_SHEET["right_headlamp_px"])
GRILLE=front_outline(FRONT_SHEET["grille_px"])
LOWER=front_outline(FRONT_SHEET["lower_inlet_px"])
FOG=[front_outline(loop) for loop in FRONT_SHEET["right_side_inlets_px"]]
FRONT_SKID=front_outline(FRONT_SHEET["skid_plate_px"])
TAIL_LAMP=rear_outline(REAR_SHEET["right_tail_lamp_px"])
PLATE_WELL=rear_outline(REAR_SHEET["plate_recess_px"])


def shell(y,z,rear=False,depth=0.):
    if rear:
        width,center,edge=tail_edges(z)
        across=min(1.05,abs(y)/width)
        shoulder=max(0.,(across-REAR_FACE_EDGE)/(1.-REAR_FACE_EDGE))
        return center+(edge-center)*shoulder-depth,y,z
    width,center,edge=cubic(NOSE,z)
    q=min(1.05,abs(y)/width)
    # Broad datum across the grille, with the sharper outboard return in
    # D734,230 figure 5 rather than a continuously bowed front panel.
    corner=max(0.,(q-.70)/.30)
    turn=.10*q*q+.90*corner**1.5
    return center+(edge-center)*turn+depth,y,z


def loop_at(points,side=1):
    return [(side*y,z) for y,z in points]


def inside(p,loop):
    y,z=p
    return sum((b>z)!=(d>z) and y<(c-a)*(z-b)/(d-b)+a
               for (a,b),(c,d) in zip(loop,loop[1:]+loop[:1]))%2


def bonnet_joint(across):
    """Shared signed sweep at the shut line above the upper grille."""
    z=1.132-.008*across*across
    width=cubic(NOSE,z)[0]
    return Vector(shell(width*across,z))


def tangent_join(a,b,a_tangent,b_tangent,t):
    length=(b-a).length
    da=a_tangent.normalized()*(length*.85)
    db=b_tangent.normalized()*(length*.85)
    return ((2*t**3-3*t*t+1)*a+(t**3-2*t*t+t)*da
            +(-2*t**3+3*t*t)*b+(t**3-t*t)*db)


def cap_with_openings(name,car,mat,rows,rear,holes,limits=None):
    start,end=limits if limits else (NOSE[0][0],NOSE[-1][0])
    cols=rows*2
    def point(j,i):
        across=2*i/cols-1
        top=end if rear else bonnet_joint(across).z
        z=start+(top-start)*j/rows
        w=cubic(TAIL_WIDTHS if rear else NOSE,z)[0]
        return w*across,z
    outer=([point(0,i) for i in range(cols)]+[point(j,cols) for j in range(rows)]
          +[point(rows,i) for i in range(cols,0,-1)]+[point(j,0) for j in range(rows,0,-1)])
    vertices=[]
    edges=[]
    for outline in (outer,*holes):
        base=len(vertices)
        vertices.extend(outline)
        edges.extend((base+i,base+(i+1)%len(outline)) for i in range(len(outline)))
    for j in range(1,rows):
        for i in range(1,cols):
            p=point(j,i)
            if not any(inside(p,o) for o in holes):
                vertices.append(p)
    coords,_,triangles,*_=delaunay_2d_cdt([Vector(v) for v in vertices],edges,[],0,1.e-6)
    faces=[]
    for tri in triangles:
        p=sum((coords[i] for i in tri),Vector((0,0)))/3.
        if inside(p,outer) and not any(inside(p,o) for o in holes):
            faces.append(tri[::-1] if rear else tri)
    return surface(name,[shell(*p,rear) for p in coords],faces,mat,car,True)


def inset(name,car,mat,outline,rear,depth):
    center=sum((Vector(p) for p in outline),Vector((0,0)))/len(outline)
    inner=[tuple(center.lerp(Vector(p),.94)) for p in outline]
    n=len(outline)
    def shape(u,t):
        i=min(n-1,int(u*n))
        f=u*n-i
        a=Vector(outline[i]).lerp(Vector(outline[(i+1)%n]),f)
        b=Vector(inner[i]).lerp(Vector(inner[(i+1)%n]),f)
        return shell(*a.lerp(b,t),rear,depth*t)
    panel(name,shape,n*3,4,mat,car,(-1 if rear else 1,0,0),0)
    return inner


def lens_panel(name,car,mat,outline,rear,depth):
    """A curved lens/duct backing, continuously following the fascia depth."""
    vectors=[Vector((*p,0)) for p in outline]
    out=[]
    faces=[]
    divisions=4
    for tri in tessellate_polygon([vectors]):
        first,b,c=[vectors[i] for i in tri]
        base=len(out)
        for i in range(divisions+1):
            for j in range(divisions-i+1):
                p=first+(b-first)*i/divisions+(c-first)*j/divisions
                out.append(shell(p.x,p.y,rear,depth))
        ix=lambda i,j:base+i*(divisions+1)-i*(i-1)//2+j
        reverse=((b-first).cross(c-first).z>0)==rear
        for i in range(divisions):
            for j in range(divisions-i):
                t=(ix(i,j),ix(i+1,j),ix(i,j+1))
                faces.append(t[::-1] if reverse else t)
                if j<divisions-i-1:
                    t=(ix(i,j+1),ix(i+1,j),ix(i+1,j+1))
                    faces.append(t[::-1] if reverse else t)
    return surface(name,out,faces,mat,car,True)


def line(name,car,mat,controls,r=.003,rear=False,recess=0.,closed=False):
    return bezier(name,[shell(y,z,rear,recess) for y,z in controls],r,mat,car,closed,4)


def shoulder(x):
    w,p=cubic(WAIST,x)
    return w,true_z(p)


def arch(x):
    d=min(abs(x-axle) for axle in AXLES)
    radius=.448
    if d>=radius:
        return .253
    k=d/radius
    # Radius is vertical at the lip, then eases to the body sill at the foot.
    half=1.-k*k
    return .253+.571*sqrt(half)*min(1.,half/.115)


def side_reference_point(x_px,z_px):
    anchors=A_PILLAR["side_anchors"]
    scale=(AXLES[0]-AXLES[1])/(anchors["front_axle_x_px"]-anchors["rear_axle_x_px"])
    return AXLES[0]+(x_px-anchors["front_axle_x_px"])*scale,(anchors["ground_y_px"]-z_px)*scale


def handle_geometry():
    for end in ("front","rear"):
        record=A_PILLAR["side_door_handles"][end]
        x0,x1=record["grip_x_px"]
        back,z=side_reference_point(x0,record["grip_centre_y_px"])
        front,_=side_reference_point(x1,record["grip_centre_y_px"])
        pocket=side_reference_point(record["pocket_x_px"],record["pocket_y_px"])
        yield end,back,front,z,pocket


SIDE_HANDLES=tuple(handle_geometry())


def handle_pocket_depth(x,z):
    for _,_,_,_,(px,pz) in SIDE_HANDLES:
        q=((x-px)/.095)**2+((z-pz)/.046)**2
        if q<1.:
            return .016*(1.-q)**2
    return 0.


def door_surface(x,v,side,front_corner=False,rear_corner=False,with_pocket=True):
    sill,wide=cubic(FLANK,x)
    belt,top=shoulder(x)
    lo=arch(x)
    z=lo+(top-lo)*v
    t=(z-.253)/(top-.253)
    w,=cubic([(0,sill-.021),(.13,sill),(.37,sill-.023),(.61,wide-.052),
               (.81,wide),(.94,wide-.007),(1,belt)],t)
    if front_corner or rear_corner:
        turn=min(1.,max(0.,(abs(x)-1.96)/.315))
        turn=turn*turn*(3-2*turn)
        low,high=(TAIL_START,TAIL_END) if rear_corner else (NOSE[0][0],NOSE[-1][0])
        seam_z=max(low,min(z,high))
        edge_w,_,edge_x=tail_edges(seam_z) if rear_corner else cubic(NOSE,seam_z)
        x+=(edge_x-x)*turn
        w+=(edge_w-w)*turn
        z+=(seam_z-z)*turn
    if with_pocket and not (front_corner or rear_corner):
        w-=handle_pocket_depth(x,z)
    return x,side*w,z


def reparent(obj,door):
    obj.parent=door
    obj.location=-door.location


def pillar_edge(height, side, door_edge=False):
    """Build the two side-elevation traces on the same metric scale."""
    name="door_glass_edge_x_px" if door_edge else "windscreen_edge_x_px"
    rows=A_PILLAR[name]
    row=rows[0][0]+(rows[-1][0]-rows[0][0])*height
    pixel_x,=cubic(sorted(rows),row)
    x,z=side_reference_point(pixel_x,row)
    width,=cubic(A_PILLAR["plan_half_width_m"],height)
    if door_edge:
        width+=.018*(1.-height)
    return Vector((x,side*width,z))


def windscreen_point(q,height):
    left=pillar_edge(height,-1)
    right=pillar_edge(height,1)
    point=left.lerp(right,(q+1.)*.5)
    crown=1.-q*q
    foot,head=A_PILLAR["windscreen_plan_sweep_m"]
    point.x+=(foot+(head-foot)*height+.012*sin(pi*height))*crown
    point.z+=(.013+.035*height)*crown
    return point


def roof_rail(u):
    along,=cubic(DRAWING["roof_side_fractions"],u)
    x=true_x(357+204*along)
    width,pixel=cubic(ROOF,x)
    end=Vector((x,width,true_z(pixel)))
    x0=true_x(357)
    w0,p0=cubic(ROOF,x0)
    return end+(pillar_edge(1,1)-Vector((x0,w0,true_z(p0))))*max(0.,1.-u/.24)**2


def canopy(u,q):
    x,width,z=roof_rail(u)
    crown=1.-q*q
    sweep=(A_PILLAR["windscreen_plan_sweep_m"][1]*(1.-u)**5-.028*u**5)*crown
    return Vector((x+sweep,width*q,z+.048*crown))


def glazing(u,v,side):
    def nominal(along):
        waist,=cubic(DRAWING["window_waist_fractions"],along)
        xa=true_x(288+323*waist)
        xb,wt,zt=roof_rail(along)
        wb,zb=shoulder(xa)
        sweep=.009*sin(pi*v)*(1.0-.46*along)
        return Vector((xa+(xb-xa)*v,side*(wb+(wt-wb)*v+sweep),zb+(zt-zb)*v))

    # Transition the glass boundary into the adjacent door glazing.
    correction=pillar_edge(v,side,door_edge=True)-nominal(0.)
    return nominal(u)+correction*max(0.,1.-u/.20)**2


def door_grips(car,door,m,side):
    def on_door(x,z,offset,with_pocket):
        foot=arch(x)
        _,tip=shoulder(x)
        _,y,_=door_surface(x,(z-foot)/(tip-foot),side,with_pocket=with_pocket)
        return Vector((x,y+side*offset,z))

    for end,x0,x1,z,(px,pz) in SIDE_HANDLES:
        def grip(u,v):
            x=x0+(x1-x0)*u
            angle=tau*v
            taper=max(.035,sin(pi*u)**.27)
            return on_door(x,z+.014*cos(angle)*taper,
                           (.016+.011*sin(angle))*taper,False)

        def pocket(u,v):
            angle=tau*v
            return on_door(px+.091*u*cos(angle),pz+.044*u*sin(angle),.001,True)

        paint_grip=panel(end+" door raised colour-matched pull",grip,24,16,m["body"],car,(0,side,0),0)
        dish=panel(end+" door recessed grip finger pocket",pocket,8,26,m["black"],car,(0,side,0),0)
        trim=[]
        if end=="front":
            trim=[bezier("front door lock cap seam",
                         [grip(.17,i/20) for i in range(21)],.0009,m["trim"],car,True,2)]
        if side>0 and end=="front":
            for obj in (paint_grip,dish,*trim):
                reparent(obj,door)


def body_sides(car,door,m,stage):
    n,v,s=GRIDS[stage]
    for side in (-1,1):
        for a,b,label,f,r in ((-2.275,true_x(511)-.0025,"formed rear quarter",False,True),
             (true_x(511)+.0025,true_x(410)-.0028,"sculpted rear door skin",False,False),
             (true_x(410)+.0028,true_x(292)-.0027,"sculpted front door skin",False,False),
             (true_x(292)+.0027,2.275,"formed front wing",True,False)):
            def sample(u,t):
                x=a+(b-a)*u
                if not (f or r):
                    t=1.-(1.-t)**1.46
                if label in ("formed rear quarter","sculpted rear door skin"):
                    x+=max(0,1-abs(x-true_x(511))/.39)*.151*(1-t)**1.9
                return door_surface(x,t,side,f,r)
            obj=panel(label,sample,n,v,m["body"],car,(0,side,0),s)
            if side>0 and label=="sculpted front door skin":
                reparent(obj,door)
        for axle in AXLES:
            def wheelhouse(u,t):
                a=pi*(.02+.96*u)
                x=axle+.448*cos(a)
                xx,yy,z=door_surface(x,0,side)
                return xx,yy-side*(.006+t*.155),z-.006-.071*t
            panel("pressed deep wheel-arch return",wheelhouse,n,5,m["trim"],car,(0,side,0))
        for a,b,low,high,label in ((0.,.358,.052,.925,"front door glass"),
                                  (.389,.668,.051,.932,"rear door glass"),
                                  (.695,.947,.081,.901,"swept rear quarter glass")):
            def gasketed_glass(u,v):
                point=glazing(a+(b-a)*u,low+(high-low)*v,side)
                point.y-=side*.0032
                return point
            obj=panel(label,gasketed_glass,n,7,
                      m["door_glass"] if a<.2 else m["glass"],car,(0,side,0),s if stage!="master" else 1)
            seal=[glazing(a+(b-a)*i/13,low,side) for i in range(14)]
            seal += [glazing(b,low+(high-low)*i/6,side) for i in range(1,7)]
            seal += [glazing(b-(b-a)*i/13,high,side) for i in range(1,14)]
            seal += [glazing(a,high-(high-low)*i/6,side) for i in range(1,6)]
            seal=bezier(label+" EPDM moulding",seal,.007,m["black"],car,True,3)
            if side>0 and a<.2:
                for o in (obj,seal):
                    reparent(o,door)
        panel("A pillar windscreen-to-door return",
              lambda u,v:pillar_edge(v,side).lerp(pillar_edge(v,side,door_edge=True),u),
              5,24,m["black"],car,(0,side,0),0)
        bezier("A pillar laminated glass seal",[pillar_edge(i/24,side) for i in range(25)],
               .0025,m["black"],car,res=3)
        for a,b,label in ((.352,.394,"B"),(.663,.701,"C"),(.934,1.,"D")):
            obj=panel(label+" floating-roof gloss black pillar",
                      lambda u,v:glazing(a+(b-a)*u,v,side),7,8,m["black"],car,(0,side,0))
            if side>0 and label=="B":
                reparent(obj,door)
        def pillar_sill(u,v):
            upper=glazing(.20*(1.-u),.016,side)
            if u>.82:
                upper=upper.lerp(pillar_edge(0,side),(u-.82)/.18)
            lower=Vector(door_surface(upper.x,1.,side))
            lower.z-=.006
            return lower.lerp(upper,v)

        def cowl_corner(u,v):
            upper=pillar_edge(0,side).lerp(hood(0,1 if side>0 else 0),u)
            upper.y-=side*.012
            upper.z-=.005
            outer=Vector(door_surface(upper.x,1.,side))
            outer.z-=.004
            return upper.lerp(outer,v)

        def pillar_header(u,v):
            lower=glazing(u*.16,.982,side)
            near,far=0.,.27
            for _ in range(14):
                middle=(near+far)*.5
                if canopy(middle,side).x>lower.x:
                    near=middle
                else:
                    far=middle
            upper=canopy((near+far)*.5,side)
            upper.z+=.001
            return lower.lerp(upper,v)

        panel("front wing to A pillar cowl return",pillar_sill,25,5,m["body"],car,(0,side,1),0)
        panel("cowl corner edge to wing",cowl_corner,19,7,m["body"],car,(0,side,1),0)
        panel("A pillar to roof header return",pillar_header,20,5,m["black"],car,(0,side,1),0)
        for low,hi,name in ((0,.082,"window waist"),(.910,1.,"roof seal")):
            panel(name,lambda u,v:glazing(u,low+(hi-low)*v,side),n,5,m["black"],car,(0,side,0))
        def door_back(u,t):
            x,y,z=door_surface(true_x(516)+(true_x(286)-true_x(516))*u,t,side)
            return x,y-side*.020,z-.001
        panel("dark door-shut depth",door_back,n,7,m["black"],car,(0,side,0))
        door_grips(car,door,m,side)
        vent=[]
        for px,t in ((252,.887),(254,.993),(284,.988),(289,.935),(272,.875)):
            x,y,z=door_surface(true_x(px),t,side,True)
            vent.append(Vector((x,y+side*.008,z)))
        obj=surface("HSE black swept wing vent recess",vent,[tuple(range(len(vent)))[::side]],m["black"],car)
        solid=obj.modifiers.new("Recess lip", "SOLIDIFY")
        solid.thickness=.005
        for fraction in (.2,.44,.68):
            p=[]
            for px in (255,264,275,283):
                x,y,z=door_surface(true_x(px),.913+fraction*.061,side,True)
                p.append((x,y+side*.014,z))
            bezier("Atlas wing vent louvre",p,.0036,m["atlas"],car,res=4)
        def rocker(u,t):
            x=true_x(473)+(true_x(272)-true_x(473))*u
            _,y,z=door_surface(x,.083*t,side)
            return x,y+side*.007,z
        panel("swept sill protection",rocker,n,6,m["trim"],car,(0,side,0))


def registered_hood(u,v):
    """Clamshell skin registered to JLR design figures 11 and 14."""
    q=2*v-1
    edge=abs(q)
    width,outer,center=cubic(BONNET_PLAN["skin_stations_m"],u)
    # The patent has a broad centre and two straight outer break lines. The
    # break lines converge gently toward the prow, without bulbous shoulders.
    ridge=.016*(sin(pi*u)**.75 if 0<u<1 else 0.)*max(0.,1-((edge-(.68-.07*u))/.19)**2)**2
    foot=windscreen_point(q,0)
    rear_x=foot.x+.031+.027*edge**2
    x=rear_x+(2.292-rear_x)*u-.114*u**5*edge**4
    z=outer+(center-outer)*(1.-edge**3.8)+ridge
    return Vector((x,width*q,z))


R29_HOOD = json.loads((ROOT / "references/l494_2015/r29-bonnet-fit.json").read_text())


def hood(u, v):
    """Apply the fitted height field inside the existing panel perimeter."""
    point = registered_hood(u, v)
    side, crown = cubic(R29_HOOD["height_stations"], u)
    lateral = 2.0 * v - 1.0
    fitted_height = side + crown * (1.0 - lateral * lateral)

    def transition(distance, width):
        t = max(0.0, min(1.0, distance / width))
        return t * t * (3.0 - 2.0 * t)

    blend = transition(min(u, 1.0 - u), .26) * transition(1.0 - abs(lateral), .27)
    point.z += blend * (fitted_height - point.z)
    return point


def bonnet_skin(car,m,rows,cols):
    right=[tuple(point) for point in BONNET_PLAN["drawing_trace"]["right_vent_uv"]]
    holes=[right,[(u,1.-v) for u,v in right]]
    outer=([(i/rows,0.) for i in range(rows)]
           +[(1.,j/cols) for j in range(cols)]
           +[(i/rows,1.) for i in range(rows,0,-1)]
           +[(0.,j/cols) for j in range(cols,0,-1)])
    vertices=[]
    edges=[]
    for loop in (outer,*holes):
        start=len(vertices)
        vertices.extend(loop)
        edges.extend((start+i,start+(i+1)%len(loop)) for i in range(len(loop)))
    for i in range(1,rows):
        for j in range(1,cols):
            uv=(i/rows,j/cols)
            if not any(inside(uv,opening) for opening in holes):
                vertices.append(uv)
    points,_,triangles,*_=delaunay_2d_cdt([Vector(uv) for uv in vertices],edges,[],0,1.e-6)
    faces=[tri for tri in triangles if not any(inside(sum((points[i] for i in tri),Vector((0.,0.)))/3,opening)
                                             for opening in holes)]
    surface("side-registration steep clamshell bonnet", [hood(*uv) for uv in points],faces,m["body"],car,True)
    for opening in holes:
        outer_positions=[hood(*uv) for uv in opening]
        inner_positions=[point-Vector((0.,0.,.015)) for point in outer_positions]
        count=len(opening)
        walls=[(i,(i+1)%count,(i+1)%count+count,i+count) for i in range(count)]
        surface("2015 HSE bonnet vent sidewall",outer_positions+inner_positions,walls,m["trim"],car)
        surface("2015 HSE recessed bonnet vent",inner_positions,[tuple(range(count))],m["black"],car)
        center=sum((Vector(uv) for uv in opening),Vector((0.,0.)))/count
        for i in range(4):
            a=Vector(opening[1]).lerp(Vector(opening[2]),(i+.7)/5)
            b=Vector(opening[-1]).lerp(Vector(opening[4]),(i+.7)/5)
            a=a.lerp(center,.22)
            b=b.lerp(center,.22)
            bezier("HSE vent rib", [hood(*a)-Vector((0,0,.010)),hood(*b)-Vector((0,0,.010))],
                   .0028,m["trim"],car,res=2)


def deck_and_roof(car,m,stage):
    n,v,s=GRIDS[stage]
    bonnet_skin(car,m,n,v+7)
    # Cut a real aperture in the roof. The panorama no longer floats above
    # a second coincident part. Both rail edges use the same canopy function.
    for label,a,b,c,d in [("front brow",0,.18,-1,1),("tail rail",.78,1,-1,1),
                          ("left roof rail",.18,.78,.79,1),("right roof rail",.18,.78,-1,-.79)]:
        panel(label+" crowned roof",lambda u,t:canopy(a+(b-a)*u,c+(d-c)*t),
              n,v,m["body"],car,(0,0,1),min(s,2))
    panel("independent panorama panel",
          lambda u,v:canopy(.18+.60*u,-.79+1.58*v)-Vector((0,0,.0025)),
          n,10,m["roof_glass"],car,(0,0,1),1)
    for side in (-1,1):
        bezier("roof glazing weatherstrip",[canopy(i/60,side)-Vector((0,side*.0005,.001))
                for i in range(61)],.0038,m["black"],car,res=3)
    for front in (True,False):
        def wind(u,v):
            q=2*u-1
            if front:
                return windscreen_point(q,v)
            x,width,z=glazing(1,0,1)
            base=Vector((x-.053*(1-q*q),q*width,z+.013*(1-q*q)))
            point=base.lerp(canopy(1,q),v)
            point.y+=q*.011*sin(pi*v)
            point.x-=.068*sin(pi*v)*(1-q*q)
            return point
        panel("double curvature windscreen" if front else "raked rear glass",wind,n,24 if front else 12,
              m["glass_front"] if front else m["glass"],car,(1 if front else -1,0,.7),0 if front else s)
        for t in (0.,1.):
            bezier("swept glass edge seal",[wind(i/24,t) for i in range(25)],.005,m["black"],car,res=4)
        def scuttle(u,v):
            a=Vector(wind(u,0))
            b=Vector(hood(0,u) if front else shell(a.y,1.230,True))
            if front:
                direction=(b-a).normalized()
                b+=direction*.014
                a-=direction*.006
                b.z-=.005
            return a.lerp(b,v)
        panel("windscreen cowl" if front else "tailglass lower panel",scuttle,n,7,
              m["black"] if front else m["body"],car,(1 if front else -1,0,.75),0 if front else 1)
    for side in (-1,1):
        def wing(u,v):
            a=hood(u,1 if side>0 else 0)
            rear_x=hood(0,1 if side>0 else 0).x
            reference_x=rear_x+(true_x(151)-rear_x)*u
            b=Vector(door_surface(reference_x,1,side,True))
            b=b.lerp(bonnet_joint(float(side)),u**6)
            return a.lerp(b,v)
        panel("clamshell wrap onto wing",wing,n,8,m["body"],car,(0,0,1),0)
        bezier("sharp hood-to-wing shut line",[hood(i/32,1 if side>0 else 0)+Vector((0,0,.0008))
               for i in range(33)],.0012,m["black"],car,res=4)
    def nose(u,v):
        a=hood(1,u)
        b=bonnet_joint(2*u-1)
        point=a.lerp(b,v)
        # The lip is a bounded ruled continuation; unlike the old Hermite
        # joint this cannot push its outer corners above either endpoint.
        point.x+=.007*4*v*(1.-v)
        return point
    panel("formed bonnet script panel",nose,n,7,m["body"],car,(1,0,.2))
    def spoiler(u,v):
        x=true_x(593)+(true_x(561)-true_x(593))*u
        q=2*v-1
        return x,q*(.683+.047*u),true_z(267-7*u)+.017*(1-q*q)
    tail=panel("low swept roof spoiler",spoiler,n,8,m["body"],car,(0,0,1),s)
    thickness=tail.modifiers.new("Closed spoiler edge","SOLIDIFY")
    thickness.thickness=.023
    bezier("Light_Brake narrow roof stop lamp",[Vector(spoiler(0,i/16))+Vector((-.003,0,-.010))
           for i in range(2,15)],.004,m["optic_red"],car,res=3)
    return nose


def projector(name,car,mat,y,z,ry,rz,depth,bulge,rear=False):
    return panel(name,lambda u,v:shell(y+u*ry*cos(tau*v),z+u*rz*sin(tau*v),rear,
                  depth+bulge*(1-u*u)),6,25,mat,car,(-1 if rear else 1,0,0),0)


def front(car,m,n,stage):
    head=[loop_at(HEADLAMP,s) for s in (-1,1)]
    fog=[loop_at(duct,s) for s in (-1,1) for duct in FOG]
    cap_with_openings("Press-formed front apron",car,m["body"],n,False,[GRILLE,LOWER,*head,*fog])
    for side,opening in zip((-1,1),head):
        inner=inset("deep front lamp moulded side wall",car,m["black"],opening,False,-.067)
        lens_panel("dark zinc front headlight chassis",car,m["intake"],inner,False,-.069)
        for x_px,z_px,rx_px,rz_px in FRONT_SHEET["right_optics_px"]:
            (y,z),(edge,base)=front_outline(((x_px,z_px),(x_px+rx_px,z_px+rz_px)))
            ry,rz=edge-y,z-base
            y*=side
            projector("turned chrome reflector",car,m["chrome"],y,z,ry,rz,-.046,.003)
            projector("convex tinted projector objective" if abs(y)>.7 else "inboard ribbed reflector chamber",
                      car,m["optical"],y,z,ry*.77,rz*.73,-.035,.011)
            line("curved inner optical ring",car,m["chrome"],
                 [(y+ry*.91*cos(tau*i/20),z+rz*.89*sin(tau*i/20)) for i in range(20)],.0022,
                 recess=-.030,closed=True)
        line("Light_Day rising outer light guide",car,m["day"],loop_at(front_outline([(290,296),(307,298),(325,296),(342,293),(350,284),(353,276)]),side),.0046,recess=-.020)
        for y in (.900,.913):
            line("Light_Indicator_"+("Left" if side>0 else "Right")+" etched rib",car,m["amber"],
                 loop_at([(y,1.04),(y+.004,1.064),(y-.001,1.083)],side),.0026,recess=-.015)
        lens_panel("independent clear headlamp lens",car,m["lens"],opening,False,.0017)
        for i,duct in enumerate(FOG):
            opening=loop_at(duct,side)
            inner=inset(f"D734230 side opening {i+1} return",car,m["trim"],opening,False,-.044)
            lens_panel(f"D734230 side opening {i+1} backing",car,m["intake"],inner,False,-.046)
            if i==1:
                projector("recessed side fog lamp glass",car,m["optical"],side*.789,.602,.038,.009,-.025,.005)
    inner=inset("deep glossy grille surround",car,m["black"],GRILLE,False,-.034)
    lens_panel("independent radiator wall",car,m["intake"],inner,False,-.050)
    for z,w in ((1.081,.455),(1.022,.435)):
        line("upper milled grille rail",car,m["atlas"],[(-w,z+.010),(0,z+.010),(w,z+.010)],
             .0035,recess=-.019)
        line("lower milled grille rail",car,m["atlas"],[(-w,z-.010),(0,z-.010),(w,z-.010)],
             .0035,recess=-.019)
        for i in range(9):
            y=w*((i+.5)*2/9-1)
            k=w/9
            line("stamped open HSE grille cell",car,m["atlas"],[(y-k,z),(y-.48*k,z+.010),(y+.48*k,z+.010),
                 (y+k,z),(y+.48*k,z-.010),(y-.48*k,z-.010)],.0026,recess=-.018,closed=True)
    projector("Land Rover enamel oval mounting",car,m["badge"],.339,.992,.046,.017,-.012,.002)
    deep=inset("broad lower inlet moulding",car,m["trim"],LOWER,False,-.091)
    lens_panel("black lower cooling pack",car,m["intake"],deep,False,-.093)
    for z,w in ((.541,.498),(.597,.494),(.652,.477),(.705,.443)):
        line("D734230 lower inlet crossbar",car,m["black"],[(-w,z),(0,z+.006),(w,z)],
             .0078,recess=-.034)
    lens_panel("D734230 pressed silver skid plate",car,m["atlas"],FRONT_SKID,False,.010)
    for outline in FRONT_SHEET["skid_embosses_px"]:
        cover=front_outline(outline)
        for i,point in enumerate(cover):
            following=cover[(i+1)%len(cover)]
            line("skid press-tool radius",car,m["atlas"],[point,following],.003,recess=.014)
        lens_panel("raised skid plate embossment",car,m["atlas"],cover,False,.014)


def rear_lamp_return(car,m,side):
    # Fig. 11 shows a short taper into the quarter panel at the end of the
    # horizontal lens, sharing the tailgate lens height.
    outline=[(-2.275,.907),(-2.275,.973),(-2.103,.966),
             (-2.046,.952),(-2.111,.928),(-2.209,.902)]
    marks=[Vector((x,v,0.)) for x,v in outline]
    positions=[]
    for x,v in outline:
        px,py,pz=door_surface(x,v,side,False,True)
        positions.append((px,py+side*.005,pz))
    faces=[tuple(reversed(tri)) if side<0 else tri for tri in tessellate_polygon([marks])]
    surface("Light_Tail rear quarter lens return",positions,faces,m["red_lens"],car,True)


def rear(car,m,n,stage):
    lights=[loop_at(TAIL_LAMP,s) for s in (-1,1)]
    cap_with_openings("Angular rear tailgate stamping",car,m["body"],n,True,
                      [*lights,PLATE_WELL],(.751,TAIL_END))
    diffuser=rear_outline(REAR_SHEET["valance_outline_px"])
    cap_with_openings("Angular bumper upper fold",car,m["body"],n,True,[],(.675,.751))
    cap_with_openings("Angular painted bumper corner wraps",car,m["body"],n,True,
                      [diffuser],(TAIL_START,.675))
    trough=inset("D718188 rear valance pressed return",car,m["trim"],diffuser,True,-.019)
    lens_panel("D718188 dark lower diffuser panel",car,m["black"],trough,True,-.021)
    inside=inset("pressed number plate pocket",car,m["body"],PLATE_WELL,True,-.044)
    lens_panel("plate pocket glare shield",car,m["black"],inside,True,-.046)
    for side,opening in zip((-1,1),lights):
        inner=inset("long tail lens aperture depth",car,m["black"],opening,True,-.047)
        lens_panel("tail lamp backing frame behind outer lenses",car,m["intake"],inner,True,-.050)
        red=rear_outline([(397,497),(415,498),(419,502),(419,511),(395,512)])
        clear=rear_outline([(395,513),(419,513),(418,517),(394,519)])
        lens_panel("Light_Tail red inner optical element",car,m["red_lens"],loop_at(red,side),True,-.014)
        lens_panel("lower clear ribbed reverse lens",car,m["chrome"],loop_at(clear,side),True,-.017)
        optical_ring=rear_outline([(401,499),(412,500),(416,504),(413,509),(400,509),(398,505)])
        line("Light_Brake shaped red optic",car,m["optic_red"],loop_at(optical_ring,side),
             .003,rear=True,recess=-.009,closed=True)
        lens_panel("continuous curved rear lamp clear cover",car,m["lens"],opening,True,.002)
        rear_lamp_return(car,m,side)
    line("full width tailgate lower shut edge",car,m["black"],
         rear_outline(REAR_SHEET["tailgate_lower_shut_px"]),.0026,True,.0035)
    lens_panel("Atlas rear bumper centre inset",car,m["atlas"],
               rear_outline(REAR_SHEET["skid_plate_px"]),True,.018)
    for side in (-1,1):
        lens_panel("reverse bumper red reflector",car,m["red_lens"],
                   loop_at([(.77,.50),(.858,.493),(.873,.473),(.817,.466)],side),True,.017)
        pipe=group("turned rear exhaust trim",shell(side*.531,.365,True,.019),car)
        pipe.rotation_euler.z=pi/2
        radial("double wall exhaust rim",[(.05,-.014),(.052,.016),(.042,.017),(.038,.012),(.038,-.038)],
               m["chrome"],pipe,28)
        radial("deep dark exhaust opening",[(0,-.038),(.038,-.039)],m["intake"],pipe,26)


def road_wheels(car,m,stage):
    count={"master":72,"near":54,"middle":36,"traffic":26}[stage]
    for axle,(x,track) in enumerate(zip(AXLES,TRACKS)):
        for index,side in enumerate((1,-1)):
            upright=group(f"wheel hub {axle}_{index}",(x,side*track*.5,RADIUS),car)
            spin=group(f"Grp_Wheel_Steering_Rotating_{axle}_{index}",(0,0,0),upright)
            def ring(name,points,mat):
                points=[(r,w*side) for r,w in points]
                radial(name,points if side>0 else points[::-1],mat,spin,count)
            ring("255-55 R20 layered tyre carcass",[(.250,-.095),(.273,-.116),(.335,-.125),(.372,-.107),
                 (.389,-.079),(RADIUS,-.063),(RADIUS,.063),(.389,.080),(.373,.107),
                 (.332,.125),(.275,.116),(.251,.108)],m["rubber"])
            ring("Style 520 recessed rim barrel",[(.228,-.105),(.249,-.095),(.253,.078),
                 (.249,.124),(.239,.126),(.231,.113),(.222,.091),(.218,-.088)],m["atlas"])
            ring("machined iron disc",[(0,.014),(.065,.014),(.075,.039),(.169,.039),
                 (.174,.048),(.162,.049),(.078,.048),(.064,.026),(0,.026)],m["disc"])
            for i in range(5):
                for fan in (-1,1):
                    def spoke(u,v):
                        r=.057+.181*u
                        p=tau*i/5+fan*(.083+.142*u)+(.137-.105*u)*(2*v-1)
                        return r*cos(p),side*(.115+.012*u-.007*sin(pi*u)*sin(pi*v)),r*sin(p)
                    part=panel("Style 520 machined split spoke",spoke,10 if stage=="master" else 7,
                               4,m["atlas"],spin,(0,side,0),int(stage!="traffic"),True)
                    solid=part.modifiers.new("Forged spoke thickness","SOLIDIFY")
                    solid.thickness=.011
            ring("wheel hub machined lip",[(0,.132),(.032,.134),(.039,.137),(.056,.119)],m["atlas"])
            if stage in ("near","master"):
                for d in (-.040,0,.040):
                    bezier("outer tyre circumferential groove",[(.3942*cos(tau*i/42),d,.3942*sin(tau*i/42))
                           for i in range(42)],.0016,m["intake"],spin,True,3)


def mirrors(car,door,m):
    for side in (-1,1):
        stalk=bezier("body colour mirror stalk",[(.731,side*.909,1.277),(.693,side*.967,1.315),
                                                (.650,side*1.008,1.329)],.021,m["black"],car)
        def mirror_shell(u,v):
            x=.592+.162*u
            width,height=cubic([(0,.082,.050),(.25,.086,.054),(.58,.072,.048),
                                (.83,.045,.037),(1,.009,.013)],u)
            angle=tau*v
            return x,side*(1.024-.018*u+width*cos(angle)),1.342+.004*u+height*sin(angle)
        body=panel("full sculpted mirror housing",mirror_shell,19,24,m["body"],car,(0,-side,0),1)
        bezel=bezier("rearview EPDM surround",[mirror_shell(0,i/24) for i in range(24)],
                     .004,m["black"],car,True,4)
        mirror=panel("convex rearview insert",lambda r,t:(.592-.004*(1-r*r),side*(1.024+.076*r*cos(tau*t)),
                     1.342+.046*r*sin(tau*t)),6,28,m["chrome"],car,(-1,0,0),0)
        if side>0:
            for o in (stalk,body,bezel,mirror):
                reparent(o,door)


# Normalized broad, low-profile block letters. Closed loops after the first
# are the recessed counters. Each casting is rigid in its own mounting plane.
GLYPHS = {
    "R": (((0,0),(.23,0),(.23,.35),(.48,.35),(.74,0),(1,0),(.72,.40),
           (.93,.49),(1,.65),(1,.83),(.89,.96),(.75,1),(0,1)),
          ((.23,.57),(.72,.57),(.79,.63),(.79,.76),(.72,.80),(.23,.80))),
    "A": (((0,0),(.25,0),(.36,.23),(.68,.23),(.79,0),(1,0),(.63,1),(.39,1)),
          ((.44,.43),(.60,.43),(.52,.67))),
    "N": (((0,0),(.21,0),(.21,.66),(.77,0),(1,0),(1,1),(.79,1),(.79,.35),(.24,1),(0,1)),),
    "G": (((.08,.09),(.21,0),(.89,0),(1,.15),(1,.58),(.54,.58),(.54,.38),(.78,.38),(.78,.21),
           (.27,.21),(.22,.28),(.22,.72),(.27,.79),(1,.79),(1,1),(.22,1),(.07,.89),(0,.75),(0,.25)),),
    "E": (((0,0),(1,0),(1,.21),(.24,.21),(.24,.40),(.85,.40),(.85,.61),(.24,.61),
           (.24,.79),(1,.79),(1,1),(0,1)),),
    "O": (((0,.22),(.10,.06),(.23,0),(.77,0),(.90,.06),(1,.22),(1,.78),(.90,.94),
           (.77,1),(.23,1),(.10,.94),(0,.78)),
          ((.22,.32),(.30,.22),(.70,.22),(.78,.32),(.78,.68),(.70,.78),(.30,.78),(.22,.68))),
    "V": (((0,1),(.24,1),(.51,.29),(.77,1),(1,1),(.64,0),(.39,0)),),
}


def cast_badge_glyph(name, glyph, car, material, at, horizontal, upper, width, height):
    normal=horizontal.cross(upper).normalized()
    loops=GLYPHS[glyph]
    coordinates=[p for loop in loops for p in loop]
    constraints=[]
    offset=0
    for loop in loops:
        constraints.extend((offset+i,offset+(i+1)%len(loop)) for i in range(len(loop)))
        offset+=len(loop)
    points,edges,triangles,*_=delaunay_2d_cdt([Vector(p) for p in coordinates],constraints,[],0,1.e-7)
    faces=[]
    count=len(points)
    for tri in triangles:
        center=sum((points[i] for i in tri),Vector((0,0)))/3
        if inside(center,loops[0]) and not any(inside(center,loop) for loop in loops[1:]):
            a,b,c=(points[i] for i in tri)
            ordered=tri if (b-a).cross(c-a)>0 else tri[::-1]
            faces.append(tuple(i+count for i in ordered))
            faces.append(tuple(ordered[::-1]))
    for a,b in edges:
        if not any({a+count,b+count}.issubset(face) for face in faces):
            continue
        incident=[face for face in faces if a+count in face and b+count in face]
        if len(incident)!=1:
            continue
        outer=list(incident[0])
        if outer[(outer.index(a+count)+1)%3]!=b+count:
            a,b=b,a
        faces.append((a,b,b+count,a+count))
    vertices=[at+horizontal*(width*(x-.5))+upper*(height*(z-.5))+normal*depth
              for depth in (-.001,.0025) for x,z in points]
    obj=surface(name,vertices,faces,material,car)
    bevel=obj.modifiers.new("Small radiused cast edges","BEVEL")
    bevel.width=.00055
    bevel.segments=2
    bevel.affect="EDGES"


def badge_skin_x(y, z, rear, nose):
    if rear:
        return shell(y,z,True)[0]
    # The fascia is capped by the bonnet joint; the wordmark sits on the
    # front-facing lip that blends into the main hood. Sample both surfaces.
    hits=[]
    for i in range(41):
        v=i/40
        lo,hi=0.,1.
        for _ in range(10):
            mid=(lo+hi)*.5
            if nose(mid,v).y<y:
                lo=mid
            else:
                hi=mid
        p=nose((lo+hi)*.5,v)
        hits.append(p)
    lip=[a.lerp(b,(z-a.z)/(b.z-a.z)).x for a,b in zip(hits,hits[1:])
         if abs(b.z-a.z)>.00001 and min(a.z,b.z)<=z<=max(a.z,b.z)]
    return max([shell(y,z)[0],*lip])


def badge_pose(y, z, width, height, rear, nose):
    sign=-1 if rear else 1
    def skin(yy,zz):
        return badge_skin_x(yy,zz,rear,nose)
    horizontal=Vector((skin(y+sign*.015,z)-skin(y-sign*.015,z),sign*.030,0)).normalized()
    rise=Vector((skin(y,z+.008)-skin(y,z-.008),0,.016))
    upper=(rise-horizontal*horizontal.dot(rise)).normalized()
    at=Vector((skin(y,z),y,z))
    # Each word follows the curved stamping through the mounts, with no
    # per-letter scaling or bending. Reserve clearance over the full glyph.
    clearance=0.
    for u in (-.5,0.,.5):
        for v in (-.5,0.,.5):
            p=at+horizontal*(width*u)+upper*(height*v)
            clearance=max(clearance,sign*(skin(p.y,p.z)-p.x))
    at.x+=sign*(clearance+.0028)
    return at,horizontal,upper


def plates_and_letters(car,m,nose):
    font=bpy.data.fonts.load(str(ROOT/"assets/textures/city-font.otf"),check_existing=True)
    for rear in (False,True):
        sign=-1 if rear else 1
        label="Rear" if rear else "Front"
        basis=Matrix(((0,0,sign),(sign,0,0),(0,1,0)))
        z=1.030 if rear else .808
        x=sign*(max(sign*shell(y,z+e,rear)[0] for y in (-.217,0,.217) for e in (-.069,0,.069))+.007)
        box(label+" pressed plate 440x140mm",(x,0,z),(.006,.44,.14),m["blue"],car,.002)
        plate_lettering(label+" game plate "+PLATE,font,(x+sign*.0045,0,z),basis,m["type"],car)
        frame=[(x+sign*.0045,y,z+q) for y,q in ((-.214,-.063),(-.214,.063),(.214,.063),(.214,-.063))]
        for a,b in zip(frame,frame[1:]+frame[:1]):
            bezier(label+" plate border",[a,b],.0014,m["type"],car,res=2)
        end=label.lower()
        slots=BADGE["template_openings_px"][end]
        first,last=slots[0][0],slots[-1][1]
        center=(first+last)*.5
        scale=BADGE["projected_span_mm_estimate"][end]*.001/(last-first)
        height=BADGE["cap_height_mm_estimate"][end]*.001
        for index,(glyph,(left,right)) in enumerate(zip("RANGEROVER",slots)):
            y=sign*((left+right)*.5-center)*scale
            width=(right-left)*scale
            z=(1.207 if rear else 1.151)-.004*(abs(y)/.44)**2
            at,horizontal,upper=badge_pose(y,z,width,height,rear,nose)
            cast_badge_glyph(f"{label} RANGE ROVER raised {index} {glyph}",glyph,car,m["script"],
                             at,horizontal,upper,width,height)


def finishes():
    m=palette()
    m["body"].name="Base cabin palette paint"
    m.update({
        "body":paint("Body",(.006,.008,.011,1),.235,.28,.92),
        "black":paint("Piano black and window border",(.008,.010,.012,1),.225,.08,.51),
        "glass":paint("Tinted rear glass laminate",(.029,.036,.050,.77),.17,.02,.55),
        "door_glass":paint("Front side solar glass",(.045,.056,.074,.61),.16,.0,.50),
        "glass_front":paint("Natural windscreen laminate",(.052,.061,.081,.23),.105,.0,.48),
        "lens":paint("Separate optical clear polycarbonate",(.42,.47,.51,.14),.09,0,.54),
        "atlas":paint("Atlas satin milled surface",(.29,.32,.34,1),.34,.72,.20),
        "chrome":paint("Chrome optical reflectors",(.54,.57,.59,1),.22,.82,.24),
        "disc":paint("Iron brake discs",(.096,.10,.109,1),.46,.78,.02),
        "script":paint("Satin silver bonnet and tailgate lettering",(.76,.79,.81,1),.33,.41,.20),
        "rubber":paint("Carbon-filled tyre silica compound",(.016,.017,.019,1),.83,0,.02),
        "badge":paint("Bottle green enamel trim",(.018,.054,.038,1),.28,.08,.46),
        "day":paint("Clear LED guide",(.66,.73,.77,1),.22,.08,.18),
        "optical":paint("Curved optical lens",(.088,.143,.20,1),.11,.17,.71)
    })
    return m


def create(stage):
    m=finishes()
    car=group("RRS_L494_2015_BLACK")
    car["engineering_source"]="OEM p62 registered exterior / independent new surface mesh"
    car["angular_rear_revision"]="4005806"
    car["bonnet_drawing_revision"]="USD718188S1-FIG14"
    car["bonnet_asset_id"]=R29_HOOD["revision"]
    car["front_fascia_drawing"]="USD734230S1-FIG5"
    car["a_pillar_drawing"]="USD718188S1-FIG11/FIG14"
    car["game_plate_text"]=PLATE
    car["game_vehicle_id"]="RRS_L494_2015_BLACK"
    car["lod"]=stage
    n=GRIDS[stage][0]
    door=group("Grp_Door_Left_0",(true_x(291),.936,.850),car)
    body_sides(car,door,m,stage)
    plate_mount=deck_and_roof(car,m,stage)
    front(car,m,n,stage)
    rear(car,m,n,stage)
    road_wheels(car,m,stage)
    mirrors(car,door,m)
    plates_and_letters(car,m,plate_mount)
    if stage!="traffic":
        children=set(door.children)
        cabin(car,m)
        for child in set(door.children)-children:
            child.location.y-=.066
        liner=bpy.data.objects.get("Inside tailgate padded")
        if liner:
            bpy.data.objects.remove(liner,do_unlink=True)
    return car


def finish_mesh_topology():
    """Weld split points in the lens patches without crossing real panel gaps."""
    stats={"mesh_objects":0,"merged_vertices":0,"removed_loose_vertices":0,
           "open_boundary_edges":0,"non_manifold_branch_edges":0,"quad_faces":0,"triangle_faces":0}
    for obj in bpy.context.scene.objects:
        if obj.type!="MESH":
            continue
        stats["mesh_objects"]+=1
        bm=bmesh.new()
        bm.from_mesh(obj.data)
        before=len(bm.verts)
        # At 3 micrometres the operation removes coincident CDT/UV vertices
        # and preserves millimetre-scale stamped seams and lamp apertures.
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000003)
        stats["merged_vertices"]+=before-len(bm.verts)
        loose=[v for v in bm.verts if not v.link_edges]
        stats["removed_loose_vertices"]+=len(loose)
        bmesh.ops.delete(bm,geom=loose,context="VERTS")
        stats["open_boundary_edges"]+=sum(edge.is_boundary for edge in bm.edges)
        stats["non_manifold_branch_edges"]+=sum(len(edge.link_faces)>2 for edge in bm.edges)
        stats["quad_faces"]+=sum(len(face.verts)==4 for face in bm.faces)
        stats["triangle_faces"]+=sum(len(face.verts)==3 for face in bm.faces)
        bm.normal_update()
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()
    return stats


def export(folder):
    folder.mkdir(parents=True,exist_ok=True)
    for stage in GRIDS:
        for obj in list(bpy.data.objects):
            bpy.data.objects.remove(obj,do_unlink=True)
        for mat in list(bpy.data.materials):
            bpy.data.materials.remove(mat)
        bpy.context.scene.unit_settings.system="METRIC"
        create(stage)
        SURFACE_CHECKS[stage]=finish_mesh_topology()
        if stage=="master":
            bpy.ops.wm.save_as_mainfile(filepath=str(folder/"rrs_l494_exterior.blend"),compress=True)
        else:
            for obj in bpy.context.scene.objects:
                if obj.type=="CURVE":
                    obj.data.resolution_u=min(obj.data.resolution_u,2 if stage=="traffic" else 4)
                    obj.data.bevel_resolution=min(obj.data.bevel_resolution,int(stage!="traffic"))
            bpy.ops.export_scene.gltf(filepath=str(folder/f"rrs_l494_exterior_{stage}.glb"),
                export_format="GLB",export_extras=True,export_apply=True)
        print("PHOTO_REGISTERED_WRITTEN",stage,flush=True)
    (folder/"topology-audit.json").write_text(json.dumps(SURFACE_CHECKS,indent=2)+"\n")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    export(args.output)
