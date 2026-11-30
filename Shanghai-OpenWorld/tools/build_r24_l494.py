"""An original MY2015 North American Range Rover Sport HSE in metre-scale Blender coordinates."""
import argparse
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_v10_l494 import box, group, paint, panel, radial, surface, tube

LENGTH = 191.0 * .0254
AXLE = 115.1 * .0254
FRONT = 1.576  # front/rear overhang ratio estimated from the brochure orthographic side view
REAR = FRONT - AXLE
RADIUS = .385
PLATE = "沪B0F016"
ROOT = Path("/workspace") if not Path(__file__).resolve().parents[1].joinpath("assets").exists() else Path(__file__).resolve().parents[1]

# Half-width of the rocker, shoulder, and elevation of the lower greenhouse.
WAIST = [
    (-2.36,.868,.924,1.103),(-2.28,.914,.958,1.143),(-2.12,.935,.986,1.171),
    (-1.88,.941,1.005,1.183),(-1.35,.940,1.010,1.184),(-.95,.924,.994,1.18),
    (-.48,.915,.984,1.169),(.31,.914,.985,1.157),(.88,.916,.992,1.146),
    (1.30,.931,1.002,1.13),(1.65,.945,1.007,1.110),(1.98,.945,.990,1.067),
    (2.20,.929,.956,1.018),(2.31,.895,.915,.973),
]

# Roof crowns, excluding rails. The doors and roof glazing have a different tumblehome.
ROOF = [
    (-2.117,.66,1.624,1.662),(-1.98,.713,1.648,1.675),(-1.66,.743,1.682,1.716),
    (-1.12,.758,1.706,1.754),(-.52,.774,1.714,1.761),(-.08,.779,1.709,1.757),
    (.18,.774,1.682,1.729),(.37,.758,1.637,1.68),(.43,.748,1.597,1.641),
]

# Independently measured front and rear fascia heights and corner radii.
NOSE = [
    (.291,2.22,.750,.34),(.333,2.342,.817,.20),(.41,2.389,.886,.13),
    (.535,2.423,.940,.095),(.68,LENGTH*.5,.965,.081),(.805,2.416,.972,.090),
    (.912,2.381,.972,.116),(1.023,2.306,.947,.15),(1.073,2.215,.906,.17),
]
TAIL = [
    (.30,2.16,.726,.24),(.37,2.31,.839,.19),(.46,2.389,.902,.16),
    (.57,2.416,.950,.113),(.72,LENGTH*.5,.985,.12),(.895,2.401,.989,.133),
    (1.02,2.371,.966,.143),(1.106,2.331,.936,.145),(1.155,2.243,.879,.156),
]


def controls(rows, x):
    """Piecewise Hermite interpolation keeps the separate stamped patches aligned."""
    i = next((i for i in range(len(rows)-1) if x <= rows[i+1][0]), len(rows)-2)
    a,b = rows[i:i+2]
    left,right = rows[max(0,i-1)], rows[min(len(rows)-1,i+2)]
    step = b[0]-a[0]
    t = max(0., min(1., (x-a[0])/step))
    return tuple(
        (2*t**3-3*t*t+1)*a[n] + (t**3-2*t*t+t)*step*(b[n]-left[n])/(b[0]-left[0])
        + (-2*t**3+3*t*t)*b[n] + (t**3-t*t)*step*(right[n]-a[n])/(right[0]-a[0])
        for n in range(1,len(a))
    )


def patch(name, sample, nu, nv, material, parent, reverse=False):
    points = [sample(i/nu,j/nv) for i in range(nu+1) for j in range(nv+1)]
    stride = nv+1
    faces = [(i*stride+j,(i+1)*stride+j,(i+1)*stride+j+1,i*stride+j+1) for i in range(nu) for j in range(nv)]
    return surface(name, points, [tuple(reversed(f)) for f in faces] if reverse else faces, material, parent, True)


def catmull(points, resolution=5):
    extended = [points[0],*points,points[-1]]
    result = []
    for i in range(len(points)-1):
        p0,p1,p2,p3 = map(Vector,extended[i:i+4])
        for j in range(resolution):
            f = j/resolution
            result.append(.5 * ((2*p1) + (-p0+p2)*f + (2*p0-5*p1+4*p2-p3)*f*f + (-p0+3*p1-3*p2+p3)*f*f*f))
    return result+[Vector(points[-1])]


def round_box(name, at, size, material, parent, level=3, rotate=0.):
    obj = box(name, at, size, material, parent, min(size)*.38)
    obj.modifiers[0].segments = level
    obj.rotation_euler.y = rotate
    return obj


def rounded_poly(name, points, material, parent):
    # Close a gently bowed surface using a center fan. Panels can have non-coplanar points.
    center = sum([Vector(p) for p in points],Vector())/len(points)
    return surface(name,[tuple(center),*map(tuple,points)],[(0,i+1,(i+1)%len(points)+1) for i in range(len(points))],
                   material,parent,True)


def solid_lens(name, outline, material, parent):
    obj = rounded_poly(name, outline, material, parent)
    mod = obj.modifiers.new("Moulded lens wall","SOLIDIFY")
    mod.thickness = .006
    return obj


def side_point(x,z,side):
    rocker,shoulder,waist = controls(WAIST,x)
    # Low doors tuck inward before the waist rolls onto the hood.
    profile = [(.31,rocker-.016),(.43,rocker+.002),(.57,rocker+.023),
               (.68,rocker+.017),(.81,shoulder-.026),(.99,shoulder),
               (waist,shoulder-.046)]
    y, = controls(profile,z)
    wheel_flare = .026 * max(math.exp(-((x-FRONT)/.45)**2), math.exp(-((x-REAR)/.47)**2))
    y += wheel_flare * math.exp(-((z-.77)/.28)**2)
    return x, side*y, z


def arch_lower(x):
    r = .434
    d = min(abs(x-FRONT),abs(x-REAR))
    return max(.334, RADIUS + math.sqrt(max(0.,r*r-d*d))) if d<r else .334


def main_panels(car,m,near):
    for side,tag in ((1,"Left"),(-1,"Right")):
        hinges = []
        for j,(a,b) in enumerate(((-.52,.79),(-1.53,-.52))):
            y = side_point(b, .95, side)[1]
            door = group(f"Grp_Door_{tag}_{j}",(b,y,1.05),car)
            hinges.append(door)
        specs=[(-2.36,-1.53,None,"rear quarter"),(-1.53,-.52,hinges[1],"rear door"),(-.52,.79,hinges[0],"front door"),(.79,2.31,None,"fender")]
        for start,end,door,name in specs:
            parent=door or car
            gap=.005
            ox,oy,oz=parent.location if door else (0.,0.,0.)
            def sampler(u,v):
                x=start+gap+(end-start-2*gap)*u
                lower=arch_lower(x)
                upper=controls(WAIST,x)[2]
                if door:
                    lower=max(lower,.431)
                p=side_point(x,lower+(upper-lower)*v,side)
                return p[0]-ox,p[1]-oy,p[2]-oz
            part = patch(f"{tag} independently stamped {name}",sampler,37 if near else 19,12 if near else 6,m["body"],parent,side>0)
            mod = part.modifiers.new("Hem thickness","SOLIDIFY")
            mod.thickness=.008
            if door:
                seam = [sampler(0,t/12) for t in range(12)] + [sampler(t/20,1) for t in range(20)]
                seam += [sampler(1,t/12) for t in range(12,0,-1)] + [sampler(t/20,0) for t in range(20,0,-1)]
                tube(f"{tag} recessed {name} shut line",[(x,y-side*.004,z) for x,y,z in seam],.004,m["trim"],parent,0,True)
                x=end-.244 if name=="rear door" else start+.204
                _,y,z=side_point(x,1.109,side)
                round_box("Door handle pocket",(x-ox,y-oy+side*.003,z-oz),(.191,.026,.048),m["trim"],door)
                round_box("Painted pull handle",(x-ox,y-oy+side*.018,z-oz+.004),(.168,.020,.023),m["body"],door)
        patch(f"{tag} sculpted rocker sill",lambda u,v: ((x:=-1.006+2.26*u),side*(.889+.034*math.sin(v*math.pi)+.010*math.sin(math.pi*u)),.274+.183*v),
              22 if near else 10,6,m["trim"],car,side>0)
        tube(f"{tag} slim satin rocker insert",catmull([(-1.0,side*.891,.413),(-.64,side*.923,.417),(.43,side*.923,.429),(1.10,side*.919,.430)]),.008,m["atlas"],car,1)
        for axle,x in enumerate((FRONT,REAR)):
            arch = []
            for i in range(37 if near else 19):
                angle = (-.087+(math.pi+.174)*i/(36 if near else 18))
                x2,z = x+.434*math.cos(angle),RADIUS+.434*math.sin(angle)
                _,y,_ = side_point(x2,z,side)
                arch.append((x2,y+side*.002,z))
            tube(f"{tag} folded fender hem {axle}",arch,.009,m["body"],car,2)
            patch(f"{tag} wheel tub {axle}",lambda u,v: (x+.432*math.cos(u*math.pi),side*(.735+v*.233),RADIUS+.432*math.sin(u*math.pi)),
                  30 if near else 15,4,m["rubber"],car,side>0)
        for points,name,style in [
            ([(1.128,1.090),(.860,1.097),(.539,1.070),(.641,.995),(.884,.988),(1.033,1.021)],"swept fender vent","trim"),
            ([(1.10,1.073),(.866,1.076),(.566,1.059),(.699,1.035),(.927,1.031)],"split Atlas fender bar","atlas"),
        ]:
            obj = car if name.startswith("swept") else car
            coords = [(x,side_point(x,z,side)[1]+side*(.007 if style=="trim" else .012),z) for x,z in points]
            solid_lens(f"{tag} {name}",coords,m[style],obj)
        front_rear=hinges[0]
        px,py,pz=front_rear.location
        for name,at,size,mat in [
            ("mirror saddle",(.82,.922,1.274),(.133,.176,.085),"trim"),
            ("mirror cap",(.86,1.027,1.315),(.228,.166,.130),"body"),
            ("mirror glass",(.755,1.031,1.314),(.025,.144,.086),"mirror"),
        ]:
            x,y,z=at
            round_box(f"{tag} {name}",(x-px,side*y-py,z-pz),size,m[mat],front_rear,5 if near else 2)
        tube(f"{tag} mirror signal repeater",[(.818-px,side*1.099-py,1.293-pz),(.912-px,side*1.092-py,1.291-pz)],.006,m["atlas"],front_rear,1)
        side_glass(car,m,side,near,hinges)

    def bonnet(u,v):
        x=.965+1.296*u
        width = .913-.126*max(0.,(u-.51)/.49)**2
        y=(2*v-1)*width
        ridge = math.exp(-((abs(y)-.55)/.17)**2)*.025
        return x-.132*(abs(y)/width)**4*u**3, y, 1.173-.106*u*u+ridge-.086*(abs(y)/width)**4
    patch("Clamshell bonnet twin press ridges",bonnet,36 if near else 17,30 if near else 13,m["body"],car)
    for side in (-1,1):
        edge=[bonnet(i/32,.02 if side<0 else .98) for i in range(33)]
        tube("Bonnet shut line",[(x,y,z+.001) for x,y,z in edge],.005,m["trim"],car,1)
    patch("Panoramic roof and aluminium rails",lambda u,v: roof_point(-2.117+2.547*u,v),37 if near else 18,22 if near else 11,m["body"],car)
    patch("Tinted sliding panoramic glass",lambda u,v: roof_point(-1.59+1.668*u,.10+.80*v,.003),25 if near else 12,18 if near else 9,m["roof_glass"],car)
    for side in (-1,1):
        rail = [(x,side*(.676+.014*math.cos(i*math.pi/17)),min(1.78054,roof_point(x,.5)[2]+.038)) for i in range(18) for x in [-1.50+i*.083]]
        tube("Roofrail land and trim",rail,.012,m["trim"],car,2)
    patch("Laminated bowed forward windscreen",lambda u,v: glass_point(.43,.965,u,v,True),24 if near else 12,18 if near else 9,m["windshield"],car)
    patch("Raked heated rear tailgate glass",lambda u,v: glass_point(-2.117,-2.29,u,v,False),22 if near else 11,16 if near else 8,m["glass"],car,True)
    for side in (-1,1):
        coords=[glass_point(.43,.965,i/15,.005 if side<0 else .995,True) for i in range(16)]
        tube("Windshield black perimeter",coords,.019,m["trim"],car,2)
    for k in (0,1):
        curve=[(.92-k*.05,y,1.179+.010*(1-abs(y))) for y in ((-.63,-.39,.10) if k==0 else (.08,.29,.69))]
        tube("Wiper blade and articulated link",curve,.010,m["trim"],car,2)
    patch("Integrated rear spoiler wings",lambda u,v: (-2.235+.239*u,(2*v-1)*(.724+.04*u),1.637+.041*u-.030*(2*v-1)**4),
          12,20 if near else 12,m["body"],car)
    tube("Light_Brake_high mounted", [(-2.215,y,1.649-.02*abs(y)) for y in (-.374,-.184,0,.184,.374)], .007,m["optic_red"],car,1)
    round_box("Bottom sealed floor and undertray",(-.06,0,.308),(3.86,1.557,.193),m["trim"],car,2)
    round_box("Transmission bulkhead",(.698,0,.642),(.20,1.64,.43),m["trim"],car,2)


def roof_point(x,v,raise_z=0):
    width,edge,crown=controls(ROOF,x)
    q=2*v-1
    return (x,q*width,edge+(crown-edge)*(1-q*q)+raise_z)


def glass_point(roof_x,base_x,u,v,front=True):
    sign=1 if front else -1
    x=roof_x+(base_x-roof_x)*u
    width=.750+u*.139 if front else .700+u*.180
    q=2*v-1
    crown= (1.644 if front else 1.662)*(1-u)+(1.171 if front else 1.163)*u
    return (x+sign*.056*(1-q*q)*math.sin(math.pi*u),q*width,crown-.055*q*q)


def side_glass(car,m,side,near,hinges):
    controls_window=[
        (-2.290,.878,1.152,.876,1.155),(-2.135,.887,1.169,.749,1.472),
        (-1.995,.899,1.171,.732,1.639),(-1.64,.942,1.173,.766,1.684),
        (-1.18,.944,1.163,.766,1.697),(-.55,.939,1.158,.775,1.706),
        (.15,.930,1.144,.769,1.671),(.382,.912,1.141,.751,1.612),
        (.662,.915,1.132,.826,1.365),(.938,.924,1.123,.888,1.16),
    ]
    def coord(x,v):
        bottom_y,bottom_z,top_y,top_z=controls(controls_window,x)
        return (x,side*(bottom_y+(top_y-bottom_y)*v+.011*math.sin(math.pi*v)),bottom_z+(top_z-bottom_z)*v)
    for a,b,name,door in [(-2.28,-1.535,"cargo quarter",None),(-1.535,-.526,"rear",hinges[1]),(-.526,.786,"front",hinges[0]),(.786,.939,"A-pillar foot",None)]:
        parent=door or car
        offset=parent.location if door else Vector()
        def sample(u,v):
            point=coord(a+.015+(b-a-.030)*u,.042+.915*v)
            return Vector(point)-offset
        if b-a>.20:
            obj=patch(f"{name} dark side glass {side}",sample,24 if near else 11,8 if near else 4,m["front_side_glass"] if name=="front" else m["glass"],parent,side>0)
            obj.modifiers.new("Laminated glazing section","SOLIDIFY").thickness=.004
        for edge in (0,1):
            tube(f"{name} upper and lower gasket {side} {edge}",[sample(i/25,edge) for i in range(26)],.017,m["trim"],parent,1)
        for edge in (0,1):
            tube(f"{name} stamped window support {side} {edge}",[sample(edge,i/10) for i in range(11)],.025 if edge==0 else .019,m["trim"],parent,2)
    tube(f"Black A-pillar {side}",[coord(.42+.51*i/22,.97) for i in range(23)],.032,m["trim"],car,2)
    tube(f"Continuous silver waist moulding {side}",[(x,side*controls(WAIST,x)[1]-side*.021,controls(WAIST,x)[2]-.009)
           for i in range(41) for x in [-2.29+i*(3.21/40)]],.007,m["atlas"],car,1)


def face_point(q,z,rear=False,offset=0.):
    x,w,curve=controls(TAIL if rear else NOSE,z)
    return (-(x-curve*abs(q)**3.2+offset) if rear else x-curve*abs(q)**3.2+offset,q*w,z)


def face_part(name,outline,m,parent,rear=False,offset=.012):
    return solid_lens(name,[face_point(q,z,rear,offset) for q,z in outline],m,parent)


def fascia(car,m,near):
    for rear in (False,True):
        row=TAIL if rear else NOSE
        z_min,z_max=row[0][0],row[-1][0]
        patch("Tailgate and rear wrapped bumper" if rear else "One-piece sculpted HSE bumper",
              lambda u,v:face_point(2*v-1,z_min+(z_max-z_min)*u,rear),25 if near else 12,46 if near else 24,m["body"],car,not rear)

    def outline(name,polygon,mat,rear=False,offset=.012):
        return face_part(name,polygon,m[mat],car,rear,offset)

    outline("Gloss black upper grille aperture surround",
            [(-.576,1.016),(.576,1.016),(.570,.978),(.493,.876),(.435,.852),(-.435,.852),(-.493,.876),(-.570,.978)],"trim")
    outline("HSE Atlas thin perimeter",
            [(-.529,1.000),(.529,1.000),(.495,.897),(.431,.871),(-.431,.871),(-.495,.897)],"atlas",offset=.019)
    outline("Offset inner radiator well",
            [(-.510,.992),(.510,.992),(.474,.909),(.425,.888),(-.425,.888),(-.474,.909)],"intake",offset=.022)
    for row,z in enumerate((.918,.964)):
        for i in range(11):
            q=-.447+i*.089+(row*.011)
            rh=(.047,.018)
            profile=[(q-rh[0],z),(q-rh[0]*.66,z-rh[1]),(q+rh[0]*.66,z-rh[1]),(q+rh[0],z),(q+rh[0]*.66,z+rh[1]),(q-rh[0]*.66,z+rh[1])]
            tube("Rhombus Atlas grille web",[face_point(x,y,offset=.029) for x,y in profile],.0045,m["atlas"],car,1,True)
    outline("Wide lower intake and tow eye cover",
            [(-.759,.373),(.759,.373),(.714,.537),(.596,.679),(.494,.698),(-.494,.698),(-.596,.679),(-.714,.537)],"trim")
    outline("Silver shaped lower skid apron",
            [(-.68,.365),(.68,.365),(.549,.434),(.493,.465),(-.493,.465),(-.549,.434)],"atlas",offset=.026)
    outline("Deep lower intake chamber",
            [(-.580,.468),(.580,.468),(.510,.630),(.432,.649),(-.432,.649),(-.510,.630)],"intake",offset=.009)
    for z in (.496,.535,.577,.619):
        tube("Lower radiator vane",[face_point(q,z,offset=.016) for q in (-.48,-.36,-.12,.12,.36,.48)],.005,m["trim"],car,1)
    for side,tag in ((1,"Left"),(-1,"Right")):
        def mirror(v): return [(side*q,z) for q,z in v]
        outline(f"{tag} angular 2015 xenon recess",mirror([(.528,.983),(.690,1.031),(.864,1.035),(.993,1.017),(1,.958),(.902,.888),(.568,.889),(.525,.928)]),"intake",offset=.023)
        for center,z,radius in ((.647,.944,.041),(.802,.965,.031)):
            profile=[(side*(center+.055*math.cos(a*math.tau/44)),z+radius*math.sin(a*math.tau/44)) for a in range(44)]
            ring=[face_point(q,h,offset=.050) for q,h in profile]
            tube(f"Light_Day_{tag} twin ring",ring,.0065,m["optic_white"],car,2,True)
            disk=[(side*(center+.034*math.cos(a*math.tau/24)),z+radius*.64*math.sin(a*math.tau/24)) for a in range(24)]
            outline(f"Light_Low_Beam_{tag} xenon projector",disk,"optic_white",offset=.047)
        outline(f"{tag} curved clear xenon lens",mirror([(.529,.976),(.696,1.023),(.864,1.026),(.985,1.011),(.996,.963),(.892,.902),(.564,.898),(.532,.925)]),"head_glass",offset=.061)
        tube(f"Light_Indicator_{tag} front lower strip",[face_point(side*q,z,offset=.043) for q,z in [(.852,.946),(.904,.947),(.962,.973)]],.007,m["amber"],car,1)
        outline(f"{tag} separate fog lamp pocket",mirror([(.690,.674),(.945,.670),(.923,.523),(.774,.511)]),"intake",offset=.021)
        outline(f"{tag} clear fog lamp",mirror([(.767,.552),(.899,.564),(.906,.606),(.747,.600)]),"optic_white",offset=.034)
        outline(f"{tag} wrap-around rear light black surround",mirror([(.541,1.091),(.835,1.107),(.965,1.121),(.990,1.075),(.974,1.010),(.857,.978),(.586,.982)]),"intake",True,.027)
        outline(f"{tag} textured red rear optical housing",mirror([(.565,1.082),(.846,1.096),(.969,1.112),(.976,1.055),(.918,1.007),(.607,.998)]),"red_lens",True,.036)
        tail_ribbon=mirror([(.596,1.073),(.849,1.085),(.958,1.101),(.928,1.044),(.847,1.020),(.620,1.017)])
        tube(f"Light_Brake_{tag} curved red pipe",[face_point(q,z,True,.046) for q,z in tail_ribbon],.008,m["optic_red"],car,2,True)
        tube(f"Light_Indicator_{tag} rear strip",[face_point(side*q,1.034,True,.048) for q in (.687,.773,.868)],.006,m["amber"],car,1)
        outline(f"{tag} rear bumper reflector",mirror([(.824,.564),(.945,.575),(.950,.531),(.850,.516)]),"optic_red",True,.029)
        exhaust=[face_point(side*(.62+.065*math.cos(i*math.tau/36)),.394+.034*math.sin(i*math.tau/36),True,.016) for i in range(36)]
        tube(f"{tag} twin brushed exhaust oval",exhaust,.010,m["atlas"],car,2,True)
        solid_lens(f"{tag} exhaust cavity",[(x-.002,y,z) for x,y,z in exhaust],m["intake"],car)
    outline("Rear brushed tailgate waist", [(-.86,1.106),(.86,1.106),(.791,1.089),(-.791,1.089)],"atlas", True,.020)
    outline("Rear license plate recess", [(-.316,1.010),(.316,1.010),(.271,.808),(-.271,.808)],"trim",True,.023)
    outline("Rear underbody valance", [(-.83,.369),(.83,.369),(.769,.485),(.641,.516),(-.641,.516),(-.769,.485)],"trim",True,.017)


def make_text(name,words,font,at,basis,size,material,parent,spacing=1.0):
    data=bpy.data.curves.new(name,"FONT")
    data.font=font
    data.body=words
    data.size=size
    data.space_character=spacing
    data.align_x="CENTER"
    data.align_y="CENTER"
    data.resolution_u=4
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    obj.parent=parent
    obj.location=at
    obj.rotation_euler=basis.to_euler()
    data.materials.append(material)
    return obj


def plate_lettering(name,font,at,basis,material,parent):
    # The figure 1 character cells are 45 by 90 mm, with a 10 mm separator.
    centers = (37.5,94.5,173.5,230.5,287.5,344.5,401.5)
    vertices = []
    faces = []
    for character, center in zip(PLATE,centers):
        glyph = make_text("Temporary plate character",character,font,(0,0,0),Matrix.Identity(3),.1,material,parent)
        bpy.context.view_layer.update()
        evaluated = glyph.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = evaluated.to_mesh()
        low_x = min(v.co.x for v in mesh.vertices)
        high_x = max(v.co.x for v in mesh.vertices)
        low_z = min(v.co.y for v in mesh.vertices)
        high_z = max(v.co.y for v in mesh.vertices)
        width = .043 if character != "1" else .021
        offset = len(vertices)
        for vertex in mesh.vertices:
            x = (center-220)*.001 + ((vertex.co.x-low_x)/(high_x-low_x)-.5)*width
            z = ((vertex.co.y-low_z)/(high_z-low_z)-.5)*.089
            vertices.append(Vector(at)+basis@Vector((x,z,0)))
        faces.extend(tuple(offset+i for i in face.vertices) for face in mesh.polygons)
        evaluated.to_mesh_clear()
        bpy.data.objects.remove(glyph,do_unlink=True)
    offset = len(vertices)
    for i in range(20):
        angle = math.tau*i/20
        vertices.append(Vector(at)+basis@Vector((-.086+.005*math.cos(angle),.005*math.sin(angle),0)))
    faces.append(tuple(range(offset,len(vertices))))
    label = surface(name,vertices,faces,material,parent)
    label["registration"] = PLATE
    label["layout_reference"] = "GA 36-2018 Figure 1 440x140 small car"


def livery(car,m):
    font=bpy.data.fonts.load(str(ROOT/"assets/textures/city-font.otf"),check_existing=True)
    for side in (1,-1):
        rear=side<0
        tag="Rear" if rear else "Front"
        basis=Matrix(((0,0,side),(side,0,0),(0,1,0)))
        z=.902 if rear else .777
        # The central recess fixes the rear plate within the tailgate handle surround.
        # The front bracket sits within the bumper centre; both are metre-scale.
        x=face_point(0,z,rear,.014 if not rear else .029)[0]
        round_box(f"{tag} 440x140 plate carrier",(x,0,z),(.008,.440,.140),m["type"],car,2)
        round_box(f"{tag} blue retroreflective surface",(x+side*.005,0,z),(.002,.427,.128),m["blue"],car,2)
        # GA 36 small-car punctuation and typography treatment, custom virtual number.
        plate_lettering(f"{tag} game plate {PLATE}",font,(x+side*.0068,0,z),basis,m["type"],car)
        for y in (-.1125,.1125):
            round_box(f"{tag} circular plate fastener",(x+side*.0073,y,z+.0575),(.008,.012,.012),m["atlas"],car,2)
        if rear:
            tube("Light_Tail_license_plate_top_fixture",[(x-.007,-.211,z+.077),(x-.005,.211,z+.077)],.006,m["type"],car,2)
        badge_z=1.073 if not rear else 1.130
        badge_x=face_point(0,badge_z,rear,.016)[0]
        make_text(f"{tag} carefully spaced manufacturer lettering","R A N G E   R O V E R",font,(badge_x,0,badge_z),basis,.042,m["atlas"],car,1.14)
    make_text("Rear SPORT lettering","S P O R T",font,(-2.397,.609,.928),Matrix(((0,0,-1),(-1,0,0),(0,1,0))),.029,m["atlas"],car)


def upholstery(name,center,rings,m,parent,radius_steps=30):
    points=[]
    for axis,width,height in rings:
        for k in range(radius_steps):
            t=k*math.tau/radius_steps
            y=math.copysign(abs(math.sin(t))**.65,math.sin(t))*width
            z=math.copysign(abs(math.cos(t))**.70,math.cos(t))*height
            points.append((center[0]+axis,center[1]+y,center[2]+z))
    faces=[]
    for j in range(len(rings)-1):
        for i in range(radius_steps):
            nxt=(i+1)%radius_steps
            faces.append((j*radius_steps+i,j*radius_steps+nxt,(j+1)*radius_steps+nxt,(j+1)*radius_steps+i))
    faces+=[tuple(reversed(range(radius_steps))),tuple(range((len(rings)-1)*radius_steps,len(points)))]
    return surface(name,points,faces,m,parent,True)


def cabin(car,m):
    # Sculpted dashboard section, separate passenger beam and angled centre stack.
    dash_rows=[(-.888,.52,1.067),(-.766,.56,1.133),(-.405,.53,1.164),(-.217,.53,1.149),
               (0,.50,1.135),(.229,.513,1.158),(.443,.486,1.186),(.652,.526,1.155),(.878,.566,1.067)]
    def dash(u,v):
        y=-.884+1.768*u
        xb,z=controls(dash_rows,y)
        x=xb+(.873-xb)*v
        z-=.092*v*v
        return (x,y,z)
    patch("Sculpted twin-brow LHD dashboard skin",dash,56,19,m["leather"],car)
    patch("Dashboard fascia with curved instrument cowling",
          lambda u,v: ((p:=dash(u,0))[0]-.012*math.sin(math.pi*v),p[1],p[2]-(.28-.035*math.cos(u*math.pi*2))*v),
          55,13,m["leather"],car,True)
    tube("Passenger satin dashboard insert",catmull([(.567,-.845,1.042),(.565,-.632,1.036),(.549,-.376,1.039),(.538,-.222,1.059)]),.017,m["atlas"],car,4)
    for y in (-.765,.765):
        ventilation(car,m,.532,y,1.089,.148,.063,"Outer dash vent")
    instrument=group("Left hand instrument unit",(.447,.447,1.126),car)
    round_box("Instrument cluster satin moulding",(0,0,0),(.026,.394,.167),m["atlas"],instrument,5)
    round_box("Black cluster fascia",(-.016,0,0),(.013,.378,.155),m["intake"],instrument,5)
    for y in (-.105,.106):
        ring=[(-.025,y+math.sin(i*math.tau/65)*.062,math.cos(i*math.tau/65)*.060) for i in range(65)]
        tube("Chrome circular analog dial rim",ring,.0027,m["atlas"],instrument,2,True)
        solid_lens("Dark gauge face",[(x+.001,q,z) for x,q,z in ring],m["screen"],instrument)
        for i in range(25):
            angle=math.radians(130+i*11.1)
            mark=.048 if i%3==0 else .054
            tube("Graphic gauge index",[(-.027,y+math.sin(angle)*mark,math.cos(angle)*mark),(-.027,y+math.sin(angle)*.057,math.cos(angle)*.057)],.0010,m["type"],instrument,0)
        tube("Needle assembly",[(-.028,y,0),(-.028,y+.028,-.023)],.0021,m["optic_red"],instrument,1)
    round_box("TFT trip data reservoir",(-.029,0,-.008),(.005,.071,.089),m["screen"],instrument,3)
    round_box("Stack tapered solid console",(.410,0,.932),(.202,.433,.361),m["leather"],car,5,-.10)
    round_box("Satin console surround",(.310,0,1.015),(.037,.376,.202),m["atlas"],car,4,-.13)
    round_box("Recessed InControl media display",(.284,0,1.024),(.014,.252,.126),m["screen"],car,4,-.13)
    for y in (-.158,.158):
        ventilation(car,m,.281,y,1.028,.048,.140,"Tall central air vent")
    for i in range(7):
        round_box("Media tactile button",(.282,(i-3)*.039,.927),(.018,.025,.012),m["trim"],car,2)
    round_box("HVAC piano-black controls",(.295,0,.864),(.052,.338,.090),m["intake"],car,4)
    for y in (-.108,0,.108):
        upholstery("Individual knurled dual-zone HVAC dial",(.272,y,.866),
                  [(-.024,.012,.012),(-.021,.019,.019),(-.006,.021,.021),
                   (.008,.020,.020),(.012,.014,.014)],m["atlas"],car,36)
        round_box("HVAC rotary temperature inset",(.248,y,.866),(.006,.032,.032),m["trim"],car,4)
    upholstery("Wide leather centre tunnel",(0,0,.702),
              [(-.94,.111,.115),(-.66,.168,.13),(-.24,.181,.145),(.10,.181,.146),(.34,.164,.172),(.48,.141,.17)],m["leather"],car)
    patch("Raised console fascia",lambda u,v: (-.64+1.06*u,(2*v-1)*(.128+.032*math.sin(math.pi*u)),.846+.071*u**2-.015*(2*v-1)**2),
          30,20,m["atlas"],car)
    round_box("Black gear trim base",(.11,0,.889),(.218,.177,.033),m["trim"],car,5)
    round_box("Selector satin stem",(.134,0,.963),(.105,.082,.118),m["atlas"],car,6,-.28)
    round_box("Shift lever leather cap",(.118,0,.988),(.102,.072,.058),m["leather"],car,6,-.28)
    for x in (-.362,-.207):
        tube("Brushed cupholder collar",[(x+.068*math.sin(t*math.tau/56),.068*math.cos(t*math.tau/56),.866) for t in range(56)],.007,m["atlas"],car,2,True)
        solid_lens("Cupholder anti-slip mat",[(x+.064*math.sin(t*math.tau/32),.064*math.cos(t*math.tau/32),.862) for t in range(32)],m["intake"],car)
    round_box("Padded centre armrest",(-.675,0,.875),(.391,.296,.097),m["leather"],car,6)
    wheel=group("Grp_Steering",(.303,.447,1.077),car)
    path=[(.075*math.sin(i*math.tau/72),.177*math.cos(i*math.tau/72),.177*math.sin(i*math.tau/72)) for i in range(72)]
    tube("Oval wrapped steering wheel rim",path,.019,m["leather"],wheel,4,True)
    for side in (-1,1):
        tube("Radius-formed satin steering multi-control spoke",catmull([(-.010,side*.03,-.007),(-.019,side*.078,-.012),(-.016,side*.140,.011),(-.016,side*.170,.026)]),.021,m["atlas"],wheel,4)
        round_box("Matte steering switch cluster",(-.031,side*.104,.013),(.018,.071,.043),m["trim"],wheel,4)
    tube("Lower steering Y bridge",catmull([(-.01,-.060,-.027),(-.038,-.025,-.118),(-.065,0,-.163),(-.038,.025,-.118),(-.01,.060,-.027)]),.014,m["atlas"],wheel,3)
    round_box("Tapered leather airbag center pad",(-.036,0,-.012),(.068,.169,.119),m["leather"],wheel,6)
    round_box("Dark instrument lower enclosure",(.541,.446,.958),(.268,.415,.172),m["leather"],car,4)
    for y,w in ((.391,.040),(.523,.064)):
        round_box("Footwell pedal rubber pad",(.684,y,.563),(.024,w,.092),m["trim"],car,3,-.21)
    for x0 in (-.241,-1.25):
        for sign in (-1,1):
            seat(car,m,x0,sign*.465)
    seat(car,m,-1.266,0,.88)
    round_box("Cargo deck",(-1.917,0,.69),(.788,1.70,.111),m["carpet"],car,3)
    round_box("Inside tailgate padded",(-2.302,0,.951),(.085,1.867,.39),m["leather"],car,5)
    round_box("Cabin floor textile",(-.648,0,.475),(3.48,1.685,.095),m["carpet"],car,4)
    round_box("Rear-view mounted frameless glass",(.277,0,1.51),(.079,.247,.069),m["mirror"],car,4)
    tube("Rear view mirror holder",[(.339,0,1.535),(.394,0,1.578)],.012,m["trim"],car,2)
    for child in tuple(car.children):
        if not child.name.startswith("Grp_Door_"):
            continue
        sign=1 if "Left" in child.name else -1
        width=1.310 if child.name.endswith("_0") else .995
        upholstery("Door card sculpted padded leather",(-width*.5,-sign*.063,-.147),
                  [(-width*.474,.014,.16),(-width*.353,.042,.252),(.13,.047,.257),(width*.349,.037,.211),(width*.474,.018,.151)],m["leather"],child)
        round_box("Door floating pull armrest",(-width*.44,-sign*.100,-.163),(width*.73,.103,.044),m["trim"],child,4)
        round_box("Door satin insert",(-width*.47,-sign*.097,-.052),(width*.74,.018,.020),m["atlas"],child,4)
        round_box("Interior door bright release",(-width*.25,-sign*.095,.004),(.090,.035,.017),m["atlas"],child,3)
        round_box("Door loudspeaker recessed polymer",(-width*.31,-sign*.077,-.281),(.194,.021,.131),m["intake"],child,4)


def ventilation(parent,m,x,y,z,w,h,name):
    round_box(name+" outer bezel",(x,y,z),(.022,w,h),m["atlas"],parent,4)
    round_box(name+" recessed channel",(x-.014,y,z),(.011,w*.84,h*.87),m["intake"],parent,3)
    for i in range(5):
        round_box(name+" transverse vane",(x-.023,y,z-h*.31+i*h*.155),(.012,w*.78,.004),m["trim"],parent,2)


def seat(parent,m,x,y,w=1):
    upholstery("Sculpted Oxford leather seat cushion",(x,y,.657),
             [(-.242,.178*w,.051),(-.194,.226*w,.096),(-.086,.235*w,.098),(.081,.234*w,.080),(.258,.211*w,.070),(.286,.163*w,.049)],m["leather"],parent,34)
    patch("Oxford contoured lumbar seat back",
          lambda u,v: ((q:=2*v-1)*q*.053+x-.249-.088*u+.039*math.sin(u*math.pi),
                        y+q*(.224-.057*u*u)*w,.717+.473*u+.030*(1-q*q)*u),
          30,26,m["leather"],parent,True)
    for sign in (-1,1):
        ys=y+sign*.168*w
        tube("Oxford seat edge piping",catmull([(x+.272,ys,.708),(x+.024,ys,.730),(x-.178,ys,.753),(x-.226,ys,.944),(x-.294,ys,1.115)]),
             .008,m["seat_stitch"],parent,3)
        tube("Head restraint chrome shaft",[(x-.306, y+sign*.071*w,1.162),(x-.332,y+sign*.071*w,1.252)],.009,m["atlas"],parent,2)
    upholstery("Padded rounded head restraint",(x-.342,y,1.231),
             [(-.080,.073*w,.048),(-.063,.111*w,.074),(.021,.120*w,.081),(.060,.084*w,.056)],m["leather"],parent,28)


def wheel_scaffolding(car,m,near):
    for axle,x in enumerate((FRONT,REAR)):
        track=(66.5 if axle==0 else 66.3)*.0254
        for column,side in enumerate((1,-1)):
            identifier=f"{axle}_{column}"
            pivot=group(f"Grp_Wheel_{identifier}",(x,track*.5*side,RADIUS),car)
            steer=group(f"Grp_Wheel_Steering_{identifier}",parent=pivot)
            spin=group(f"Grp_Wheel_Steering_Rotating_{identifier}",parent=steer)
            tire=[(.247,-.117),(.279,-.134),(.326,-.147),(.354,-.145),(.371,-.128),(.381,-.105),
                  (.385,-.075),(.385,.073),(.381,.102),(.370,.132),(.346,.144),(.306,.145),(.260,.132),(.247,.115),(.247,-.117)]
            radial("Road tyre and rolled sidewall",[(r,y*side) for r,y in tire],m["rubber"],spin,72 if near else 38)
            barrel=[(.242,-.09),(.252,.015),(.254,.123),(.258,.139),(.251,.146),(.233,.139),(.227,.118),(.215,.102),(.229,-.087),(.242,-.09)]
            radial("Style 520 cast alloy rim and turned flange",[(r,y*side) for r,y in barrel],m["atlas"],spin,68 if near else 36)
            radial("Brake rotor machined planes",[(r,y*side) for r,y in [(0,.043),(.168,.043),(.181,.054),(.180,.065),(.077,.065),(0,.065)]],m["alloy"],spin,49 if near else 31)
            round_box("Brake caliper body",(.110,side*.075,.148),(.096,.066,.074),m["trim"],steer,4)
            for branch in range(5):
                a=branch*math.tau/5
                for sign in (-1,1):
                    profile=[(.050,-.024,.143),(.074,-.028,.144),(.128,-.023,.142),(.209,-.016,.132),(.245,-.013,.130),
                             (.251,.003,.126),(.230,.018,.127),(.169,.021,.138),(.087,.025,.144),(.049,.028,.144)]
                    points=[]
                    for r,t,v in profile:
                        t+=sign*(.010+max(r-.081,0)*.21)
                        points.append((r*math.cos(a)-t*math.sin(a),v*side,r*math.sin(a)+t*math.cos(a)))
                    spoke=solid_lens("Style 520 Y split sculpted spoke",points,m["atlas"],spin)
                    bevel=spoke.modifiers.new("Machined rounded edges","BEVEL")
                    bevel.width=.003
                    bevel.segments=2 if near else 1
            radial("Smooth center cap",[(r,y*side) for r,y in [(0,.150),(.040,.150),(.053,.145),(.071,.128)]],m["trim"],spin,36 if near else 25)
            for i in range(5):
                a=i*math.tau/5
                lug=group("Wheel bolt axis",(.050*math.cos(a),side*.145,.05*math.sin(a)),spin)
                radial("Machined wheel bolt",[(r,y*side) for r,y in [(0,0),(.009,0),(.008,.006),(0,.006)]],m["atlas"],lug,8)
            if near:
                for j in range(42):
                    t=j*math.tau/42
                    def tread(t0,off_y,r):
                        return math.cos(t+t0)*r,off_y,math.sin(t+t0)*r
                    outline=[tread(-.014,-.084,.383),tread(-.005,-.029,.386),tread(.021,.045,.386),tread(.016,.083,.383),tread(.007,.052,.386),tread(-.014,-.037,.386)]
                    rounded_poly("Directional tread narrow channel",outline,m["intake"],spin)


def palette():
    colors={
        "body":("Body",(.021,.025,.030,1),.27,.51,.60),
        "trim":("Gloss and satin black structural polymer",(.029,.033,.039,1),.39,.06,.13),
        "intake":("Deep textured matte intake and cavities",(.008,.010,.013,1),.74,0.,0.),
        "atlas":("HSE Atlas satin hardware and wheel spokes",(.48,.49,.51,1),.38,.59,.16),
        "alloy":("Rough alloy and rotor",(.27,.28,.30,1),.39,.53,.03),
        "rubber":("Tyre sidewall and shoulder",(.027,.028,.029,1),.84,0.,0.),
        "glass":("Dark tinted rear and quarter tempered glass",(.027,.044,.058,.42),.22,.02,.45),
        "front_side_glass":("Passenger side tempered glass",(.047,.066,.085,.21),.23,.01,.41),
        "windshield":("Front windscreen laminated clear and blue",(.089,.123,.161,.13),.21,.02,.39),
        "roof_glass":("Panoramic solar tint",(.035,.053,.071,1),.16,.12,.65),
        "head_glass":("Clear xenon lens",(.53,.61,.65,.17),.19,.03,.42),
        "red_lens":("Ruby tail lamp moulding",(.332,.013,.028,1),.32,.08,.34),
        "optic_red":("Taillight red optical pipe",(.79,.026,.045,1),.27,.07,.36),
        "amber":("Amber signal strip",(.92,.342,.028,1),.25,.08,.26),
        "optic_white":("LED and xenon optics",(.70,.77,.80,1),.24,.29,.31),
        "type":("White plate outline and embossed characters",(.93,.95,.96,1),.36,.04,.14),
        "blue":("Small combustion car plate blue",(.017,.106,.420,1),.44,.10,.20),
        "leather":("Ebony Oxford semi matte leather",(.063,.066,.070,1),.62,.01,.10),
        "seat_stitch":("Ebony Oxford edge stitching",(.092,.093,.088,1),.74,.0,.0),
        "carpet":("Deep ebony footwell textile",(.024,.026,.027,1),.96,0.,0.),
        "screen":("Instrument and media lens",(.021,.047,.068,1),.21,.10,.24),
        "mirror":("Reflective silver mirror",(.76,.81,.85,1),.08,.89,.50),
    }
    return {k:paint(*values) for k,values in colors.items()}


def make(near):
    car=group("RRS_L494_2015_BLACK")
    car["game_vehicle_id"]="RRS_L494_2015_BLACK"
    car["game_plate_text"]=PLATE
    car["generation"]="R24 2015 North American HSE LHD calibrated controls"
    car["body_control_coordinate_system"]="Blender +X front, +Y left, +Z up, metres"
    m=palette()
    main_panels(car,m,near)
    fascia(car,m,near)
    livery(car,m)
    wheel_scaffolding(car,m,near)
    if near:
        cabin(car,m)
    return car


def export_gltf(path):
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",export_animations=False,export_extras=True,
                             export_texcoords=True,export_apply=True,export_draco_mesh_compression_enable=False)


def build(destination, reset_scene=True):
    if reset_scene:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    destination.mkdir(parents=True,exist_ok=True)
    for lod in ("near","traffic"):
        for obj in list(bpy.context.scene.objects):
            bpy.data.objects.remove(obj,do_unlink=True)
        make(lod=="near")
        bpy.context.scene.unit_settings.system="METRIC"
        if lod=="near":
            bpy.ops.wm.save_as_mainfile(filepath=str(destination/"rrs_l494_2015.blend"),copy=True,compress=True)
        export_gltf(destination/f"rrs_l494_v10_{lod}.glb")
    print(f"R24_L494_MODEL_WRITTEN wheelbase={AXLE:.6f} length={LENGTH:.6f} plate={PLATE}")


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("destination",type=Path)
    opts=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    build(opts.destination)
