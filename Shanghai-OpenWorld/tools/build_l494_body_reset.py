"""Independent MY2015 L494 HSE exterior. Metres; forward +X, driver +Y, up +Z.

References: JLR MY2015 brochure 24/60, early L494 rescue sheet, D726083
and D711293, Marelli p.268. Control sections reconstruct visible surfaces
from drawings and photos, with inferred depth where no CAD was available.
Only the existing cabin interfaces, font and accepted licence plate glyphs
are reused. No previous exterior mesh is opened or imported.
"""
import argparse
from math import cos, sin, pi, tau, sqrt
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt, tessellate_polygon

sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_r24_l494 import ROOT, PLATE, cabin, palette, plate_lettering
from build_v10_l494 import box, group, paint, radial, surface

FRONT=1.609
REAR=FRONT-2.92354
TIP=4.8514/2
TYRE=.386
# x, sill width, widest shoulder, belt width, shoulder height, sill height.
SECTIONS=[
    (-2.30,.854,.936,.864,1.225,.346),(-2.15,.908,.974,.923,1.239,.286),
    (-1.84,.936,.994,.942,1.239,.263),(-1.38,.954,.999,.953,1.239,.255),
    (-.88,.945,.993,.950,1.232,.246),(-.30,.923,.976,.937,1.227,.243),
    (.30,.916,.968,.926,1.219,.247),(.90,.927,.977,.927,1.211,.253),
    (1.43,.942,.995,.930,1.195,.276),(1.74,.928,.997,.922,1.171,.288),
    (2.02,.903,.977,.906,1.145,.294),(2.26,.865,.929,.871,1.103,.318)]
# z, outer half width at the bumper corner, x at centre, x at that corner.
NOSE=[(.251,.737,2.161,1.985),(.309,.830,2.320,2.106),(.414,.912,2.385,2.140),
      (.562,.953,2.415,2.174),(.717,.977,2.397,2.171),(.884,.987,2.373,2.178),
      (1.029,.981,2.369,2.180),(1.125,.944,2.328,2.176)]
TAIL=[(.252,.722,-2.112,-1.950),(.318,.829,-2.269,-2.049),(.463,.922,-2.368,-2.127),
      (.614,.963,-2.410,-2.164),(.766,.986,-2.397,-2.171),(.925,.988,-2.377,-2.189),
      (1.060,.981,-2.351,-2.197),(1.168,.961,-2.317,-2.180),(1.241,.910,-2.246,-2.129)]
# x, roof edge width, edge height, crown height.
TOP=[(-1.973,.669,1.654,1.699),(-1.78,.713,1.675,1.724),(-1.38,.744,1.699,1.749),
     (-.91,.760,1.719,1.772),(-.38,.764,1.724,1.781),(.10,.754,1.707,1.764),
     (.32,.730,1.676,1.729),(.44,.696,1.636,1.690)]
BONNET=[(.947,.800,1.209,1.230),(1.19,.881,1.207,1.224),
        (1.51,.922,1.178,1.206),(1.82,.925,1.156,1.183),
        (2.08,.904,1.128,1.153),(2.328,.875,1.093,1.151)]
GRILLE=[(-.538,1.044),(-.512,1.021),(-.506,.977),(-.481,.923),(-.432,.909),
        (.432,.909),(.481,.923),(.506,.977),(.512,1.021),(.538,1.044)]
INTAKE=[(-.597,.493),(-.557,.598),(-.504,.651),(-.448,.663),(.448,.663),
        (.504,.651),(.557,.598),(.597,.493),(.568,.429),(-.568,.429)]
HEAD=[(.544,1.055),(.604,1.070),(.824,1.091),(.918,1.115),(.947,1.108),
      (.951,1.085),(.926,1.029),(.875,.977),(.819,.949),(.610,.928),(.553,.938),(.535,.967)]
STOP=[(.517,1.192),(.668,1.197),(.839,1.188),(.927,1.172),(.951,1.145),
      (.942,1.108),(.903,1.084),(.867,1.036),(.824,1.017),(.541,1.019),(.519,1.037)]
PLATE_POCKET=[(-.331,.949),(-.308,1.065),(-.265,1.083),(.265,1.083),(.308,1.065),(.331,.949),(.282,.907),(-.282,.907)]
FOG=[(.655,.639),(.849,.653),(.887,.625),(.860,.543),(.818,.499),(.682,.503),(.657,.549)]
DETAILS={"master":(34,13,3), "near":(32,11,1), "middle":(19,8,1), "traffic":(12,5,1)}


def cubic(rows,x):
    """Piecewise cubic Bézier interpolation keyed by the physical section."""
    for i in range(len(rows)-1):
        if x<=rows[i+1][0]:
            break
    a,b=rows[i:i+2]
    prev,nxt=rows[max(0,i-1)],rows[min(i+2,len(rows)-1)]
    width=b[0]-a[0]
    t=max(0.,min(1.,(x-a[0])/width))
    u=1.-t
    values=[]
    for j in range(1,len(a)):
        h0=(b[j]-prev[j])/(b[0]-prev[0])*width/3
        h1=(nxt[j]-a[j])/(nxt[0]-a[0])*width/3
        values.append(u**3*a[j]+3*u*u*t*(a[j]+h0)+3*u*t*t*(b[j]-h1)+t**3*b[j])
    return values


def shell_face(y,z,rear=False,depth=0.):
    width,centre,corner=cubic(TAIL if rear else NOSE,z)
    yaw=abs(y)/width
    # Round the bumper wings from a flat centre into a defined side return.
    blend=.74*yaw**4+.26*yaw*yaw
    x=centre+(corner-centre)*blend
    return x+(-depth if rear else depth),y,z


def panel(name,point,nu,nv,material,parent,normal,sub=1,weighted=False):
    coords=[point(i/nu,j/nv) for i in range(nu+1) for j in range(nv+1)]
    quads=[]
    for i in range(nu):
        for j in range(nv):
            k=i*(nv+1)+j
            quads.append((k,k+nv+1,k+nv+2,k+1))
    k=quads[len(quads)//2]
    a,b,_,c=(Vector(coords[i]) for i in k)
    if (b-a).cross(c-a).dot(Vector(normal))<0:
        quads=[q[::-1] for q in quads]
    obj=surface(name,coords,quads,material,parent,True)
    uv=obj.data.uv_layers.active
    for loop in obj.data.loops:
        i,j=divmod(loop.vertex_index,nv+1)
        uv.data[loop.index].uv=(i/nu,j/nv)
    if sub:
        crease=obj.data.attributes.new("crease_edge","FLOAT","EDGE")
        for edge in obj.data.edges:
            a,b=(divmod(v,nv+1) for v in edge.vertices)
            if (a[0]==b[0] and a[0] in (0,nu)) or (a[1]==b[1] and a[1] in (0,nv)):
                crease.data[edge.index].value=1.
        modifier=obj.modifiers.new("Catmull–Clark panel surface","SUBSURF")
        modifier.levels=sub
        modifier.render_levels=sub
    if weighted:
        modifier=obj.modifiers.new("Weighted stamped-panel normals","WEIGHTED_NORMAL")
        modifier.keep_sharp=True
        modifier.weight=35
    return obj


def bezier(name,points,radius,material,parent,closed=False,res=5):
    curve=bpy.data.curves.new(name,"CURVE")
    curve.dimensions="3D"
    curve.resolution_u=res
    curve.bevel_depth=radius
    curve.bevel_resolution=2 if res>=5 else 1
    spline=curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points)-1)
    spline.use_cyclic_u=closed
    for point,coord in zip(spline.bezier_points,points):
        point.co=coord
        point.handle_left_type=point.handle_right_type="AUTO"
    obj=bpy.data.objects.new(name,curve)
    bpy.context.collection.objects.link(obj)
    obj.parent=parent
    curve.materials.append(material)
    return obj


def within(y,z,outline):
    inside=False
    for (a,b),(c,d) in zip(outline,outline[1:]+outline[:1]):
        if (b>z)!=(d>z) and y<(c-a)*(z-b)/(d-b)+a:
            inside=not inside
    return inside


def face_skin(car,mat,rear,holes,count):
    shape=TAIL if rear else NOSE
    z0,z1=shape[0][0],shape[-1][0]
    rows=max(15,count)
    cols=rows*2
    def p(i,j):
        z=z0+(z1-z0)*i/rows
        width=cubic(shape,z)[0]
        return (width*(2*j/cols-1),z)
    boundary=[p(0,j) for j in range(cols)]+[p(i,cols) for i in range(rows)]
    boundary += [p(rows,j) for j in range(cols,0,-1)]+[p(i,0) for i in range(rows,0,-1)]
    coords=[]
    edges=[]
    for loop in (boundary,*holes):
        start=len(coords)
        coords.extend(loop)
        edges.extend((start+i,start+(i+1)%len(loop)) for i in range(len(loop)))
    for i in range(1,rows):
        for j in range(1,cols):
            yz=p(i,j)
            if not any(within(*yz,loop) for loop in holes):
                coords.append(yz)
    verts,_,tris,*_=delaunay_2d_cdt([Vector(p) for p in coords],edges,[],0,1.e-6)
    kept=[]
    for tri in tris:
        y,z=sum((verts[i] for i in tri),Vector((0,0)))/3
        if within(y,z,boundary) and not any(within(y,z,loop) for loop in holes):
            kept.append(tri[::-1] if rear else tri)
    return surface("Wraparound tail stamping" if rear else "Wraparound nose stamping",
                   [shell_face(*v,rear) for v in verts],kept,mat,car,True)


def mirrored(loop,side):
    return [(y*side,z) for y,z in loop]


def fill(name,outline,mat,car,rear=False,depth=0.):
    # Subdivide triangles so the fitted front/rear panel also curves between
    # image-plane landmarks. Lens thickness is a separate pocket.
    n=4
    points=[]
    faces=[]
    vectors=[Vector((y,z,0)) for y,z in outline]
    for tri in tessellate_polygon([vectors]):
        a,b,c=(vectors[i] for i in tri)
        base=len(points)
        for i in range(n+1):
            for j in range(n+1-i):
                p=a+(b-a)*i/n+(c-a)*j/n
                points.append(shell_face(p.x,p.y,rear,depth))
        index=lambda i,j:base+i*(n+1)-i*(i-1)//2+j
        forward=(b-a).cross(c-a).z>0
        for i in range(n):
            for j in range(n-i):
                faces.append((index(i,j),index(i+1,j),index(i,j+1)))
                if j<n-i-1:
                    faces.append((index(i,j+1),index(i+1,j),index(i+1,j+1)))
        if forward==rear:
            size=n*n
            faces[-size:]=[f[::-1] for f in faces[-size:]]
    return surface(name,points,faces,mat,car,True)


def rim(name,loop,mat,car,rear,depth,scale=.92):
    mid=sum((Vector(p) for p in loop),Vector((0,0)))/len(loop)
    inner=[mid.lerp(Vector(p),scale) for p in loop]
    n=len(loop)
    def point(u,v):
        i=min(n-1,int(u*n))
        f=u*n-i
        outer=Vector(loop[i]).lerp(Vector(loop[(i+1)%n]),f)
        middle=inner[i].lerp(inner[(i+1)%n],f)
        y,z=outer.lerp(middle,v)
        return shell_face(y,z,rear,depth*v)
    obj=panel(name,point,n*3,5,mat,car,(-1 if rear else 1,0,0),sub=0)
    # Interior bezels are visible from both outside and along the lens edge.
    rear_faces=[tuple(reversed(p.vertices)) for p in obj.data.polygons]
    coordinates=[tuple(v.co) for v in obj.data.vertices]
    back=surface(name+" back",coordinates,rear_faces,mat,car,True)
    back.data.materials[0]=mat
    return [tuple(p) for p in inner]


def crease_arch(x,sill):
    length=min(abs(x-FRONT),abs(x-REAR))
    r=.430
    return max(sill,.253+.559*sqrt(max(0.,1-(length/r)**2))) if length<r else sill


def door_window(u,t,side):
    x0=.944-3.112*u
    x1=.433-2.368*u
    wtop,ztop,_=cubic(TOP,x1)
    _,_,w0,z0,_=cubic(SECTIONS,x0)
    # The side windows lie inset beneath the roof overhang and black pillars.
    return (x0+(x1-x0)*t,side*(w0+(wtop-w0)*t+.014*sin(pi*t)),
            z0+(ztop-z0)*t-.013*sin(pi*u)*sin(pi*t))


def side_shell(x,v,side,corner=0):
    sill,wide,belt,zhi,zfloor=cubic(SECTIONS,x)
    floor=crease_arch(x,zfloor)
    z=floor+(zhi-floor)*v
    t=(z-zfloor)/(zhi-zfloor)
    wi,=cubic([(0,sill-.031),(.20,sill),(.38,sill+.010),(.56,wide-.047),
               (.72,wide-.021),(.85,wide),(.94,wide-.009),(1,belt)],t)
    flare=.025*max(0.,1-min(abs(x-FRONT),abs(x-REAR))/.52)*sin(pi*v)**2
    wi+=flare
    # Meet each full-width bumper exactly at its side return.
    if corner:
        recipe=NOSE if corner==1 else TAIL
        target_z=max(recipe[0][0],min(z,recipe[-1][0]))
        end_width,_,end_x=cubic(recipe,target_z)
        t_end=min(1.,max(0.,(abs(x)-2.02)/.24))
        smooth=t_end*t_end*(3-2*t_end)
        x=x+(end_x-x)*smooth
        wi=wi+(end_width-wi)*smooth
        z=z+(target_z-z)*smooth
    return x,side*wi,z


def move_door(obj,door):
    obj.parent=door
    obj.location=-door.location


def sides(car,door,m,stage):
    n,v,detail=DETAILS[stage]
    for side in (-1,1):
        for a,b,desc,end in (
            (-2.26,-1.18,"pressed rear quarter",-1),
            (-1.174,-.213,"sculpted rear door",0),
            (-.207,.919,"sculpted front door",0),
            (.925,2.26,"pressed front wing",1),
        ):
            def sample(u,t):
                x=a+(b-a)*u
                if "rear quarter" in desc or "rear door" in desc:
                    influence=max(0.,1-abs(x+1.176)/.43)
                    x+=influence*(.146*(1-t)**2-.047*t*t)
                return side_shell(x,t,side,end)
            obj=panel(desc,sample,n,v,m["body"],car,(0,side,0),detail)
            if side==1 and desc=="sculpted front door":
                move_door(obj,door)
        # The true door seals cover the gap under the outer skins.
        def inner_skin(u,t):
            x=-1.267+2.240*u
            a,b,z=side_shell(x,t,side)
            return a,b-side*.035,z-.005
        panel("black rubber behind door shut lines",inner_skin,n,6,m["black"],car,(0,side,0))
        for a,b,low,hi,key in ((.014,.331,.067,.951,"front side glazing"),
                               (.360,.657,.067,.956,"rear door glazing"),
                               (.694,.967,.086,.920,"quarter glass")):
            obj=panel(key,lambda u,t:door_window(a+(b-a)*u,low+(hi-low)*t,side),
                      n,6,m["glass"] if a>.3 else m["front_glass"],car,(0,side,0))
            line=[door_window(a+(b-a)*i/16,low,side) for i in range(17)]
            line += [door_window(b,low+(hi-low)*i/7,side) for i in range(1,8)]
            line += [door_window(b-(b-a)*i/16,hi,side) for i in range(1,17)]
            line += [door_window(a,hi-(hi-low)*i/7,side) for i in range(1,7)]
            seal=bezier(key+" black ceramic seal",line,.008,m["black"],car,True,3)
            if side==1 and a<.2:
                move_door(obj,door)
                move_door(seal,door)
        for lo,hi,key in ((0,.02,"A pillar"),(.322,.371,"B pillar"),(.645,.708,"C pillar"),(.952,1.,"floating D pillar")):
            p=panel(key,lambda u,v:door_window(lo+(hi-lo)*u,v,side),8,7,m["black"],car,(0,side,0))
            if side==1 and key=="B pillar":
                move_door(p,door)
        seal=panel("pressed hidden flange over the door windows",
                   lambda u,v:door_window(u,.944+.056*v,side),n,3,m["black"],car,(0,side,0))
        for start,end,animated in ((0,.344,side==1),(.345,1,False)):
            seal=panel("window waist seal",lambda u,v:door_window(start+(end-start)*u,.067*v,side),
                      n,3,m["black"],car,(0,side,0))
            if animated:
                move_door(seal,door)
        for axle in (FRONT,REAR):
            def arch(u,t):
                angle=pi*(.012+.976*u)
                x=axle+.430*cos(angle)
                z=.253+.559*sin(angle)
                t0=side_shell(x,0,side)[1]
                return x,t0-side*(.007+.19*t),z-.007-.083*t
            panel("deep wheelhouse return",arch,n,5,m["black"],car,(0,side,0))
        for x in (-.989,-.102):
            coords=[]
            for shift,height in ((-.074,.875),(-.057,.903),(.048,.904),(.073,.880),(.042,.864),(-.052,.861)):
                xx,yy,z=side_shell(x+shift,height,side)
                coords.append((xx,yy+side*.012,z))
            handle=bezier("recessed door pull satin top",coords,.009,m["satin"],car,True)
            if side==1 and x>-.2:
                move_door(handle,door)
        for i in range(3):
            p=[]
            for x,v0 in ((.999,.89),(1.042,.828),(1.139,.824),(1.290,.859)):
                xx,yy,z=side_shell(x,v0+i*.028,side)
                p.append((xx,yy+side*.007,z))
            bezier("Atlas fender vent blade",p,.004,m["satin"],car,res=4)
        def rocker(u,v):
            return side_shell(-.860+2.00*u,.101*v,side)
        panel("inset rocker and lower protection",rocker,n,5,m["trim"],car,(0,side,0))


def top_panel(u,v):
    x=-1.973+2.413*u
    w,edge,crown=cubic(TOP,x)
    t=2*v-1
    return x,w*t,edge+(crown-edge)*(1-abs(t)**2.6)


def bonnet_panel(u,v,high=False):
    x=BONNET[0][0]+(BONNET[-1][0]-BONNET[0][0])*u
    w,edge,crown=cubic(BONNET,x)
    t=2*v-1
    a=abs(t)
    ridge=.018*sin(pi*(.08+.87*u))*max(0.,1-abs(a-.68)*5)**2
    crease=(.004 if high else 0)*sin(pi*u)**2*max(0.,1.-abs(a-.70)*16)**2
    return x-.079*u**5*a**3,w*t,edge+(crown-edge)*(1-a**3.2)+ridge+crease


def glass_and_deck(car,m,stage):
    n,v,s=DETAILS[stage]
    panel("double-curvature floating roof paint",top_panel,n,v,m["body"],car,(0,0,1),s)
    panel("flush panoramic laminate",lambda u,v:(
        (p:=top_panel(.16+.71*u,.12+.76*v))[0],p[1],p[2]+.003),n,7,m["roof_glass"],car,(0,0,1),s)
    for front in (True,False):
        def rake(u,t):
            side=-1 if u<.5 else 1
            x,y,z=door_window(0. if front else 1.,t,side)
            e=2*u-1
            warp=1-e*e
            return (x+(.071 if front else -.068)*warp*sin(pi*(.21+.72*t)),
                    abs(y)*e,z+.016*warp)
        panel("heated rear window" if not front else "laminated windscreen",
              rake,n,9,m["front_glass"] if front else m["glass"],car,(1 if front else -1,0,.7),s)
        # The steep bottom edge closes into a shaped cowl instead of a gap.
        def scuttle(u,t):
            x,y,z=rake(u,0)
            if front:
                xb,yb,zb=bonnet_panel(0,u)
            else:
                xb,yb,zb=shell_face(y,1.236,True)
            return Vector((x,y,z)).lerp(Vector((xb,yb,zb)),t)
        panel("swept windscreen scuttle" if front else "tailgate glass lower surround",
              scuttle,n,7,m["black"] if front else m["body"],car,(1 if front else -1,0,1))
        for p in (.2,.53) if front else (.49,):
            coords=[Vector(rake(p+i*.019,.053+i*.009))+
                    Vector((.008 if front else -.008,0,.003)) for i in range(12)]
            bezier("articulated windscreen wiper",coords,.0048,m["trim"],car,res=4)
    def spoiler(u,v):
        a=2*v-1
        x=-2.127+.250*u
        y=(.654+.042*u)*a
        _,edge,crown=cubic(TOP,-1.885)
        z=edge+(crown-edge)*(1-abs(a)**2)-.033*(1-u)+.011*sin(pi*u)
        return x,y,z
    spoiler_obj=panel("integrated compound-curve roof spoiler",spoiler,n,9,m["body"],car,(0,0,1),s)
    thickness=spoiler_obj.modifiers.new("Spoiler trailing return","SOLIDIFY")
    thickness.thickness=.028
    bezier("Light_Brake third stop bar",[Vector(spoiler(0,i/15))+Vector((-.004,0,-.012))
           for i in range(2,14)],.0041,m["red_lens"],car)
    vane=lambda u,v:(-1.402+.138*u,(2*v-1)*.031*sin(pi*u),1.742+.055*sin(pi*u)*(1-abs(2*v-1)))
    panel("shark fin roof aerial",vane,12,7,m["black"],car,(0,0,1),1)


def lens(name,centre,radii,depth,mat,car,count,rear=False):
    y,z=centre
    ry,rz=radii
    def shape(u,v):
        a=tau*v
        return shell_face(y+ry*u*cos(a),z+rz*u*sin(a),rear,depth+.012*(1-u*u))
    return panel(name,shape,7,count,mat,car,(-1 if rear else 1,0,0),0)


def front_lamps(side,car,m,stage):
    well=mirrored(HEAD,side)
    inner=rim("formed headlamp housing depth",well,m["black"],car,False,-.066,.94)
    fill("pressure cast headlamp rear housing",inner,m["intake"],car,False,-.068)
    y,z=side*.791,1.026
    lens("dark ellipsoidal projector reflector",(y,z),(.053,.041),-.047,m["chrome"],car,24)
    lens("convex tinted projector objective",(y,z),(.039,.031),-.031,m["optic_glass"],car,28)
    cup=[(.565,.975),(.581,1.006),(.625,1.020),(.669,1.014),(.690,.996),
         (.688,.966),(.661,.948),(.602,.945),(.578,.955)]
    fill("inboard ribbed reflector chamber",mirrored(cup,side),m["reflector"],car,False,-.041)
    bezier("inboard silver optical surround",[shell_face(*p,False,-.035) for p in mirrored(cup,side)],
           .0042,m["chrome"],car,True,4)
    if stage=="near":
        for i in range(6):
            y0=.592+.012*i
            bezier("moulded individual reflector flute",[shell_face(side*y0,.956,False,-.036),
                 shell_face(side*(y0-.003),.974,False,-.034),shell_face(side*y0,1.005,False,-.036)],.0014,m["satin"],car)
    drl=[(.687,.951),(.736,.948),(.791,.953),(.838,.969),(.863,.997),(.882,1.033),(.890,1.071)]
    bezier("Light_Day rising outer light guide",[shell_face(*p,False,-.022) for p in mirrored(drl,side)],.0049,m["white"],car)
    for j in range(3 if stage=="near" else 2):
        y0=.902+j*.009
        bezier("Light_Indicator_"+("Left" if side>0 else "Right")+" optical rib",
               [shell_face(side*y0,h,False,-.021) for h in (1.006+j*.009,1.037+j*.009,1.057+j*.009)],
               .0025,m["amber"],car)
    fill("independent curved headlamp polycarbonate",well,m["lens"],car,False,.002)


def tail_lamps(side,car,m,stage):
    outer=mirrored(STOP,side)
    inner=rim("tail lamp deep black housing",outer,m["black"],car,True,-.047)
    fill("tail-lamp shell inboard return",inner,m["intake"],car,True,-.050)
    loop=[(.548,1.102),(.550,1.144),(.579,1.176),(.745,1.176),(.772,1.151),
          (.778,1.117),(.750,1.085),(.583,1.077)]
    wedge=[(.785,1.176),(.900,1.159),(.928,1.150),(.923,1.121),
           (.892,1.104),(.856,1.071),(.789,1.070)]
    fill("Light_Tail left rectangular optical cell",mirrored(loop,side),m["red_lens"],car,True,-.021)
    fill("Light_Tail folded_outer_red_wing",mirrored(wedge,side),m["red_lens"],car,True,-.018)
    strip=[(.545,1.040),(.832,1.045),(.863,1.067),(.550,1.069)]
    fill("lower clear ribbed reverse lens",mirrored(strip,side),m["reflector"],car,True,-.022)
    bezier("Light_Brake tail guide",[shell_face(*p,True,-.014) for p in
           mirrored([(.575,1.149),(.565,1.118),(.590,1.096),(.717,1.097),(.747,1.124)],side)],
           .0045,m["optic_red"],car)
    if stage=="near":
        for i in range(12):
            y=.566+i*.021
            bezier("clear rear channel flute",[shell_face(side*y,z,True,-.013) for z in (1.045,1.062)],.0013,m["satin"],car)
    fill("swept independent tail-lamp glazing",outer,m["lens"],car,True,.002)


def front_bumper(car,m,stage):
    throat=rim("piano black upper grille surround",GRILLE,m["black"],car,False,-.031,.91)
    fill("radiator pack backing mesh",throat,m["intake"],car,False,-.049)
    for row,(w,z) in enumerate(((.472,1.012),(.445,.947))):
        for vertical in (-.010,.010):
            bezier("formed Atlas grille web edge",
                   [shell_face(w*i/12,z+vertical,False,-.014) for i in range(-12,13,4)],.0027,m["satin"],car,res=4)
        for i in range(9):
            y=-w+(i+.5)*(2*w/9)
            c=w/9
            shape=[(y-c,z),(y-c*.56,z+.011),(y+c*.56,z+.011),(y+c,z),
                   (y+c*.56,z-.011),(y-c*.56,z-.011)]
            bezier("Atlas horizontal punched hexagon",[shell_face(*p,False,-.013) for p in shape],
                   .003,m["satin"],car,True,3)
        if row==1:
            emblem=[(.327+.051*cos(k*tau/24),z+.019*sin(k*tau/24)) for k in range(24)]
            fill("raised oval radiator badge",emblem,m["badge"],car,False,-.007)
            bezier("oval chrome edge",[shell_face(*p,False,-.005) for p in emblem],.0019,m["chrome"],car,True,3)
    aperture=rim("full-depth lower intake surround",INTAKE,m["trim"],car,False,-.065,.91)
    fill("inset radiator and ducts",aperture,m["intake"],car,False,-.075)
    for z in (.491,.544,.606):
        bezier("aero transverse lower grille slat",[shell_face(i*.085,z,False,-.044) for i in range(-5,6)],.009,m["trim"],car,res=4)
    shield=[(-.558,.439),(-.505,.478),(.505,.478),(.558,.439),(.535,.373),
            (.441,.345),(-.441,.345),(-.535,.373)]
    fill("rolled Atlas undertray leading blade",shield,m["satin"],car,False,.007)
    for y0 in (-.283,.283):
        fill("undertray recessed black tow channel",[(y0-.087,.363),(y0-.076,.411),(y0+.076,.411),(y0+.087,.363)],
             m["intake"],car,False,.011)
    for side in (-1,1):
        b=mirrored(FOG,side)
        pit=rim("independent lateral bumper duct",b,m["trim"],car,False,-.055)
        fill("lateral HSE duct depth",pit,m["intake"],car,False,-.063)
        lower=mirrored([(.689,.573),(.822,.582),(.838,.563),(.822,.539),(.708,.536),(.689,.550)],side)
        fill("milled Atlas fog lamp aperture",lower,m["satin"],car,False,-.019)
        lens("inset HSE fog reflector",(side*.757,.556),(.037,.013),-.013,m["dull_chrome"],car,22)


def rear_bumper(car,m):
    return_loop=rim("pressed tailgate licence plate pocket return",PLATE_POCKET,m["body"],car,True,-.036)
    fill("recessed licence plate mount",return_loop,m["black"],car,True,-.041)
    for side in (-1,1):
        bezier("tapered shoulder of the liftgate",
               [shell_face(y*side,z,True,.003) for y,z in ((.337,1.085),(.417,1.118),(.505,1.126))],
               .0027,m["black"],car,res=3)
    bezier("liftgate lower shut edge",[shell_face(y,z,True,.002) for y,z in
           ((-.864,.781),(-.807,.748),(-.578,.714),(0,.708),(.578,.714),(.807,.748),(.864,.781))],
           .0028,m["intake"],car,res=4)
    insert=[(-.858,.489),(-.771,.529),(-.549,.543),(-.440,.568),(.440,.568),
            (.549,.543),(.771,.529),(.858,.489),(.819,.371),(.720,.324),
            (-.720,.324),(-.819,.371)]
    fill("curved charcoal diffuser and lower rear valance",insert,m["trim"],car,True,.012)
    for side in (-1,1):
        reflect=mirrored([(.773,.509),(.874,.509),(.885,.486),(.847,.469),(.768,.480)],side)
        fill("real rear red bumper reflector",reflect,m["red_lens"],car,True,.013)
        mouth=group("rear rolled exhaust pipe",shell_face(side*.615,.392,True,.007),car)
        mouth.rotation_euler.z=pi*.5
        radial("stainless double-wall exhaust collar",[(.050,-.028),(.050,.017),(.046,.022),
               (.041,.018),(.041,-.026)],m["chrome"],mouth,32)
        radial("dark inner exhaust bore",[(0,-.028),(.041,-.027)],m["intake"],mouth,28)


def wheels(car,m,stage):
    count={"near":52,"middle":34,"traffic":24}[stage]
    for axle,x in enumerate((FRONT,REAR)):
        track=1.68910 if axle==0 else 1.68402
        for slot,side in enumerate((1,-1)):
            hub=group(f"wheel upright {axle}_{slot}",(x,side*track/2,TYRE),car)
            roll=group(f"Grp_Wheel_Steering_Rotating_{axle}_{slot}",(0,0,0),hub)
            def ring(name,profile,mat):
                turned=[(r,w*side) for r,w in profile]
                radial(name,turned if side==1 else turned[::-1],mat,roll,count)
            ring("255/55R20 rounded touring rubber",[(.250,-.110),(.309,-.126),(.352,-.126),
                  (.375,-.110),(.386,-.075),(.386,.075),(.375,.110),(.349,.127),
                  (.303,.126),(.254,.112),(.250,.099)],m["rubber"])
            ring("20 inch recessed Style 520 wheel barrel",[(.228,-.082),(.250,-.082),(.252,.112),
                 (.248,.129),(.237,.131),(.228,.094),(.218,.083),(.218,-.076)],m["satin"])
            ring("rotor and hub",[(0,-.014),(.071,-.014),(.082,.035),(.169,.035),(.173,.044),
                 (.169,.053),(.081,.053),(.067,.027),(0,.027)],m["rotor"])
            for i in range(5):
                for j in (-1,1):
                    ang=tau*i/5
                    def spoke(u,v):
                        r=.056+.183*u
                        a=ang+(j*(.05+.118*u)+(2*v-1)*(.145-.097*u))
                        return r*cos(a),side*(.107+.021*u-.009*sin(pi*u)*sin(pi*v)),r*sin(a)
                    steps={"near":12,"middle":9,"traffic":6}[stage]
                    obj=panel("forged concave Style 520 split spoke",spoke,steps,4,m["satin"],roll,(0,side,0),
                              int(stage!="traffic"),weighted=stage=="near")
                    mod=obj.modifiers.new("Machined spoke depth","SOLIDIFY")
                    mod.thickness=.012
            ring("machined centre hub cap",[(0,.131),(.041,.132),(.050,.128),(.063,.113)],m["satin"])


def mirrors(car,door,m,stage):
    for side in (-1,1):
        def cap(u,v):
            a=pi*u
            b=tau*v
            return .642+.111*cos(a),side*(1.029+.081*sin(a)*cos(b)),1.314+.056*sin(a)*sin(b)
        obj=panel("body-colour mirror cap",cap,14,24,m["body"],car,(1,0,0),0)
        glass=panel("silver mirror backing laminate",lambda u,v:(
            .541,side*(1.029+.070*u*cos(tau*v)),1.314+.042*u*sin(tau*v)),
            6,24,m["chrome"],car,(-1,0,0),0)
        stalk=bezier("aerodynamic mirror hinge",[(.679,side*.917,1.280),(.679,side*.974,1.297),
                                               (.654,side*1.025,1.308)],.018,m["black"],car)
        if side==1:
            for node in (obj,glass,stalk):
                move_door(node,door)


# JLR-style wide-spaced lettering drawn as solid geometry using explicit
# strokes. Overall wordmark positions follow the original HSE brochure.
GLYPHS={
    "R": [[(0,0),(0,1),(.69,1),(.9,.83),(.9,.65),(.69,.5),(0,.5)],
          [(.47,.50),(.95,0)]],
    "A": [[(0,0),(.43,1),(.55,1),(1,0)],[((.2),.39),(.80,.39)]],
    "N": [[(0,0),(0,1),(1,0),(1,1)]],
    "G": [[(.95,.85),(.74,1),(.23,1),(0,.79),(0,.24),(.23,0),(.78,0),(1,.21),(1,.46),(.57,.46)]],
    "E": [[(1,1),(0,1),(0,0),(1,0)],[(0,.51),(.83,.51)]],
    "O": [[(.22,0),(0,.22),(0,.78),(.22,1),(.78,1),(1,.78),(1,.22),(.78,0),(.22,0)]],
    "V": [[(0,1),(.44,0),(.56,0),(1,1)]],
}


def front_and_rear_names(car,m):
    for rear in (False,True):
        sign=-1 if rear else 1
        for glyph,y in zip("RANGEROVER",(-.307,-.249,-.191,-.133,-.075,.075,.133,.191,.249,.307)):
            w,h=(.037,.027) if rear else (.035,.024)
            for strokes in GLYPHS[glyph]:
                points=[]
                for u,v in strokes:
                    yy=sign*(y+(u-.5)*w)
                    if rear:
                        points.append(shell_face(yy,1.218+(v-.5)*h,True,.003))
                    else:
                        tip=Vector(bonnet_panel(1.,.5+yy/1.75))
                        x,_,z=tip.lerp(Vector(shell_face(yy,1.124)),.82-.66*v)
                        points.append((x+.003,yy,z+.0012))
                # Individual solid metal strokes preserve the flat-ended type.
                for a,b in zip(points,points[1:]):
                    a,b=Vector(a),Vector(b)
                    direction=b-a
                    normal=Vector((-1.,0,0)) if rear else Vector((.31,0,.95))
                    across=direction.cross(normal).normalized()*.0017
                    mesh=surface("tailgate badge "+glyph if rear else "bonnet badge "+glyph,
                                 [a-across,a+across,b+across,b-across],[(0,1,2,3)],m["chrome"],car)
                    solid=mesh.modifiers.new("Raised metal letterface","SOLIDIFY")
                    solid.thickness=.0014


def owner_plates(car,m):
    font=bpy.data.fonts.load(str(ROOT/"assets/textures/city-font.otf"),check_existing=True)
    for rear in (False,True):
        z=.962 if rear else .746
        sign=-1 if rear else 1
        x=sign*(max(sign*shell_face(y,z+h,rear)[0] for h in (-.069,0,.069)
                   for y in (-.22,0,.22))+.012)
        prefix="Rear" if rear else "Front"
        board=box(prefix+" 440 x 140 mm pressed plate",(x,0,z),(.006,.44,.14),m["blue"],car,.002)
        basis=Matrix(((0,0,sign),(sign,0,0),(0,1,0)))
        at=x+sign*.005
        plate_lettering(prefix+" game plate "+PLATE,font,(at,0,z),basis,m["type"],car)
        border=[(at,y,z+h) for y,h in ((-.214,-.063),(-.214,.063),(.214,.063),(.214,-.063))]
        for a,b in zip(border,border[1:]+border[:1]):
            bezier(prefix+" plate border",[a,b],.0017,m["type"],car,res=3)
        if rear:
            bezier("Light_Tail_license_plate_top_fixture",[(x-.006,-.184,z+.077),(x-.006,.184,z+.077)],
                   .0038,m["type"],car)


def material_set():
    m=palette()
    m.update({
        "body":paint("Body",(.008,.0095,.012,1),.241,.29,.90),
        "black":paint("gloss black moulding",(.012,.014,.016,1),.24,.085,.45),
        "glass":paint("privacy tempered glass",(.016,.023,.032,.78),.17,.01,.53),
        "front_glass":paint("lightly tinted windshield laminate",(.034,.050,.069,.38),.125,0,.58),
        "lens":paint("optically clear polycarbonate",(.29,.35,.40,.145),.095,0,.68),
        "optic_glass":paint("projector optical glass",(.069,.123,.184,1),.105,.09,.74),
        "reflector":paint("smoked anodised optical reflector",(.078,.083,.093,1),.34,.64,.17),
        "satin":paint("finished HSE Atlas satin",(.184,.199,.218,1),.353,.58,.21),
        "chrome":paint("polished chromed lettering and optics",(.57,.60,.64,1),.24,.80,.25),
        "dull_chrome":paint("frosted fog reflector",(.24,.265,.29,1),.305,.62,.32),
        "rotor":paint("machined brake disc iron",(.13,.14,.16,1),.42,.75),
        "badge":paint("dark green enamel badge",(.015,.049,.029,1),.30,.12,.45),
        "white":paint("diffuse prismatic white light guide",(.75,.81,.86,1),.26,0,.21),
    })
    return m


def make(stage,baked=None):
    n,v,s=DETAILS[stage]
    m=material_set()
    car=group("RRS_L494_2015_BLACK")
    car["game_vehicle_id"]="RRS_L494_2015_BLACK"
    car["game_plate_text"]=PLATE
    car["generation"]="independent-l494-body-reset"
    car["lod"]=stage
    door=group("Grp_Door_Left_0",(.922,.944,.858),car)
    sides(car,door,m,stage)
    glass_and_deck(car,m,stage)
    bonnet=panel("independent clamshell bonnet",lambda u,v:bonnet_panel(u,v,stage=="master"),
                 n,v+3,m["body"],car,(0,0,1),s)
    if baked:
        material=m["body"].copy()
        material.name="Body Bonnet"
        nodes=material.node_tree.nodes
        tex=nodes.new("ShaderNodeTexImage")
        tex.image=baked
        normal=nodes.new("ShaderNodeNormalMap")
        node=nodes.get("Principled BSDF")
        material.node_tree.links.new(tex.outputs["Color"],normal.inputs["Color"])
        material.node_tree.links.new(normal.outputs["Normal"],node.inputs["Normal"])
        bonnet.data.materials[0]=material
    for side in (-1,1):
        def saddle(u,t):
            x,y,z=bonnet_panel(u,1. if side>0 else 0.)
            boundary=Vector(side_shell(x,1.,side,1))
            boundary.z-=.004
            tip=Vector((x,y+side*.006,z-.008))
            return tip.lerp(boundary,t)
        panel("curved front-wing saddle under the hood shutline",saddle,n,5,m["body"],car,(0,0,1),1)
        def edge(u,t):
            return Vector(bonnet_panel(u,1. if side>0 else 0.))+Vector((0,side*.005*t,-.016*t))
        panel("rolled clamshell edge flange",edge,n,5,m["body"],car,(0,side,.2),1)
    def hood_nose(u,v):
        x,y,z=bonnet_panel(1,v)
        end=shell_face(y,1.124)
        return Vector((x,y,z)).lerp(Vector(end),u)
    panel("front folded bonnet lip blending down to bumper",hood_nose,7,n,m["body"],car,(1,0,.3),1)
    face_skin(car,m["body"],False,[GRILLE,INTAKE,*[mirrored(p,sgn) for p in (HEAD,FOG) for sgn in (1,-1)]],n)
    face_skin(car,m["body"],True,[PLATE_POCKET,*[mirrored(STOP,sign) for sign in (1,-1)]],n)
    for side in (-1,1):
        front_lamps(side,car,m,stage)
        tail_lamps(side,car,m,stage)
    front_bumper(car,m,stage)
    rear_bumper(car,m)
    mirrors(car,door,m,stage)
    wheels(car,m,"near" if stage=="master" else stage)
    front_and_rear_names(car,m)
    owner_plates(car,m)
    if stage in ("near","middle","master"):
        before_cabin=set(door.children)
        cabin(car,m)
        # Seat legacy animated inner trim behind the thinner pressed skin.
        # Only the cabin's newly added children move; the shell, seals,
        # exterior handle and hinge retain their authored mount points.
        for lining in set(door.children)-before_cabin:
            lining.location.y-=.052
        liner=bpy.data.objects.get("Inside tailgate padded")
        if liner:
            bpy.data.objects.remove(liner,do_unlink=True)
        panel("luggage compartment inner moulding",lambda u,v:shell_face(
              (2*v-1)*.84,.63+.58*u,True,-.107),12,16,m["leather"],car,(1,0,0))
    return car


def reset():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    bpy.context.scene.unit_settings.system="METRIC"


def bake_bonnet(path):
    """Selected-to-active tangent-space normal transfer from stamped master."""
    reset()
    high=panel("high bonnet",lambda u,v:bonnet_panel(u,v,True),38,28,paint("stamp source",(.1,.1,.1,1),.4),
               None,(0,0,1),3)
    mat=paint("bake target",(.1,.1,.1,1),.4)
    low=panel("low bonnet",bonnet_panel,16,10,mat,None,(0,0,1),1)
    img=bpy.data.images.new("L494 clamshell tangent bake",width=1024,height=1024,alpha=False)
    img.colorspace_settings.name="Non-Color"
    node=mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image=img
    mat.node_tree.nodes.active=node
    high.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active=low
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    scene.cycles.samples=8
    bpy.ops.object.bake(type="NORMAL",normal_space="TANGENT",use_selected_to_active=True,
                        cage_extrusion=.014,max_ray_distance=.037,margin=12)
    img.filepath_raw=str(path)
    img.file_format="PNG"
    img.save()
    print("BODY_RESET_BAKED",path,flush=True)


def export(folder):
    folder.mkdir(parents=True,exist_ok=True)
    normal=folder/"l494_clamshell_normal.png"
    bake_bonnet(normal)
    for stage in ("master","near","middle","traffic"):
        reset()
        baked=None if stage in ("master","traffic") else bpy.data.images.load(str(normal),check_existing=True)
        make(stage,baked)
        if stage=="master":
            bpy.ops.wm.save_as_mainfile(filepath=str(folder/"rrs_l494_exterior.blend"),compress=True)
        else:
            for obj in bpy.context.scene.objects:
                if obj.type=="CURVE":
                    obj.data.resolution_u=min(obj.data.resolution_u,{"near":5,"middle":3,"traffic":2}[stage])
                    obj.data.bevel_resolution=min(obj.data.bevel_resolution,0 if stage=="traffic" else 1)
            bpy.ops.export_scene.gltf(filepath=str(folder/f"rrs_l494_exterior_{stage}.glb"),
                                     export_format="GLB",export_extras=True,export_apply=True)
        print("BODY_RESET_WRITTEN",stage,flush=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    export(args.output)
