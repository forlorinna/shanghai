"""Original game-scale reconstruction of a 2015 Range Rover Sport L494 HSE.

Dimensions come from the Land Rover North America MY2015 brochure. The body
sections and details are hand reconstructed from published views. No brochure
imagery or third-party mesh data is incorporated.
"""
import argparse
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
LENGTH = 191.0 * .0254
AXLE = 115.1 * .0254
WHEEL_R = .385
FRONT = 1.57
REAR = FRONT - AXLE
PLATE = "沪B0F016"

# x, rocker half-width, belt half-width, contour at hood/belt, lower edge.
SECTIONS = [
    (-2.412,.79,.80,1.080,.409), (-2.360,.897,.927,1.205,.361),
    (-2.23,.942,.975,1.241,.33), (-1.98,.949,1.008,1.249,.305),
    (-1.64,.950,1.020,1.243,.284), (-1.12,.936,1.019,1.232,.273),
    (-.65,.916,.993,1.221,.272), (.02,.912,.995,1.215,.272),
    (.66,.918,1.005,1.219,.278), (1.18,.937,1.024,1.246,.288),
    (1.64,.943,1.023,1.250,.295), (1.97,.935,.999,1.185,.318),
    (2.18,.910,.952,1.108,.334), (2.334,.858,.891,1.027,.384),
    (2.413,.76,.805,.941,.438),
]


def paint(name, rgba, roughness, metal=0.0, coat=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = rgba
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Coat Weight"].default_value = coat
    bsdf.inputs["Coat Roughness"].default_value = .19
    if rgba[3] < 1:
        bsdf.inputs["Alpha"].default_value = rgba[3]
        mat.surface_render_method = "DITHERED"
    return mat


def group(name, location=(0,0,0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    return obj


def surface(name, verts, faces, material, parent=None, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    mesh.materials.append(material)
    uv = mesh.uv_layers.new(name="Meter-scale UV")
    for face in mesh.polygons:
        face.use_smooth = smooth
        axis = max(range(3), key=lambda n: abs(face.normal[n]))
        u, v = [n for n in range(3) if n != axis]
        for loop in face.loop_indices:
            co = mesh.vertices[mesh.loops[loop].vertex_index].co
            uv.data[loop].uv = (co[u], co[v])
    return obj


def box(name, point, size, material, parent=None, bevel=.014):
    verts = [(sx*size[0]*.5,sy*size[1]*.5,sz*size[2]*.5)
             for sx,sy,sz in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),
                              (-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    obj = surface(name, verts, [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],material,parent)
    obj.location = point
    if bevel:
        bevel_modifier = obj.modifiers.new("Rolled edge", "BEVEL")
        bevel_modifier.width = bevel
        bevel_modifier.segments = 3
        normals = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return obj


def tube(name, points, radius, material, parent=None, segments=2, closed=False):
    curve = bpy.data.curves.new(name,"CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius
    curve.bevel_resolution = segments
    curve.use_fill_caps = True
    path = curve.splines.new("POLY")
    path.points.add(len(points)-1)
    for i, p in enumerate(points):
        path.points[i].co = (*p,1)
    path.use_cyclic_u = closed
    obj = bpy.data.objects.new(name,curve)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    curve.materials.append(material)
    return obj


def radial(name, profile, material, parent=None, steps=56):
    verts = [(math.cos(i*math.tau/steps)*r,y,math.sin(i*math.tau/steps)*r)
             for r,y in profile for i in range(steps)]
    faces = [(j*steps+i,(j+1)*steps+i,(j+1)*steps+(i+1)%steps,j*steps+(i+1)%steps)
             for j in range(len(profile)-1) for i in range(steps)]
    return surface(name,verts,faces,material,parent,True)


def panel(name, sides, material, parent=None):
    obj = surface(name,sides,[tuple(range(len(sides)))],material,parent)
    solid = obj.modifiers.new("Panel thickness", "SOLIDIFY")
    solid.thickness = .006
    return obj


def ring_section(row):
    x,rocker,belt,top,base = row
    return [(x, y, z) for y,z in [
        (-rocker,base),(-belt*.98,base*.22+.65*.78),(-belt,top-.10),
        (-belt*.95,top-.025),(-belt*.83,top),(-belt*.4,top+.018),(0,top+.024),
        (belt*.4,top+.018),(belt*.83,top),(belt*.95,top-.025),
        (belt,top-.10),(belt*.98,base*.22+.65*.78),(rocker,base),
        (rocker*.62,base-.02),(-rocker*.62,base-.02),
    ]]


def hull(parent, materials, interior):
    def interpolate(a,b,t):
        return tuple(x+(y-x)*t for x,y in zip(a,b))
    rows = [row for a,b in zip(SECTIONS,SECTIONS[1:]) for row in [a,interpolate(a,b,.5)]]
    rows.append(SECTIONS[-1])
    count = len(ring_section(rows[0]))
    verts = [v for row in rows for v in ring_section(row)]
    faces = [tuple(reversed(range(count)))]
    faces += [(j*count+i,j*count+(i+1)%count,(j+1)*count+(i+1)%count,(j+1)*count+i)
              for j in range(len(rows)-1) for i in range(count)]
    faces.append(tuple((len(rows)-1)*count+i for i in range(count)))
    faces = [tuple(reversed(face)) for face in faces]
    obj = surface("Aluminium swept body shell", verts, faces, materials["body"],parent,True)
    if interior:
        # Clear the main cabin and the driver's door aperture so the hinged
        # panel exposes the interior, while preserving the sill and pillars.
        cutters = [
            ("Passenger compartment void",(-.676,0,1.014),(2.842,1.780,1.09)),
            ("Front left door aperture",(.011,.973,.904),(1.213,.581,.625)),
        ]
        for name, point, size in cutters:
            cut = box(name,point,size,materials["trim"],bevel=0)
            mod = obj.modifiers.new(name,"BOOLEAN")
            mod.object = cut
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=mod.name)
            bpy.data.objects.remove(cut,do_unlink=True)
    for axle, x in enumerate((FRONT,REAR)):
        bpy.ops.mesh.primitive_cylinder_add(vertices=72,radius=.429,depth=2.4,
                                          end_fill_type="NGON",location=(x,0,.386))
        cut = bpy.context.object
        cut.rotation_euler.x = math.pi*.5
        mod = obj.modifiers.new("Wheel opening " + str(axle), "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = cut
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cut,do_unlink=True)
        for side in (-1,1):
            arch = [(x+.430*math.cos(a*math.pi/28),side*(.961+.047*math.sin(a*math.pi/28)),.386+.430*math.sin(a*math.pi/28))
                    for a in range(29)]
            tube(f"Wheel arch formed edge {axle} {side}",arch,.024,materials["trim"],parent)
    return obj


def greenhouse(parent,m):
    # Profile of the early L494. The rear roof drops gently into the raked tailgate.
    rows = [(-2.255,.853,1.173,1.218),(-2.08,.86,1.585,1.631),
            (-1.91,.837,1.704,1.743),(-1.42,.827,1.727,1.756),
            (-.75,.817,1.743,1.774),(-.08,.810,1.736,1.77),
            (.325,.81,1.708,1.744),(.477,.814,1.67,1.70),
            (1.00,.878,1.259,1.28)]
    # Scale the crown to the brochure's roof-rail height while leaving the swept bonnet alone.
    roof_verts = [(x,y*w,z+(c-z)*(1-y*y)) for x,w,z,c in rows[1:-1] for y in (-1,-.7,-.36,0,.36,.7,1)]
    roof_faces = [(j*7+i,j*7+i+1,(j+1)*7+i+1,(j+1)*7+i)
                  for j in range(len(rows)-3) for i in range(6)]
    roof = surface("Separate falling roof skin",roof_verts,[tuple(reversed(face)) for face in roof_faces],m["body"],parent,True)
    roof.modifiers.new("Roof skin depth","SOLIDIFY").thickness = .022
    for side in (-1,1):
        def edge(x, roof_h, width):
            return (x,side*width,roof_h)
        # Side windows progress from the rear quarter to the swept front pillar.
        upper = [(-2.04,1.61,.831),(-1.80,1.698,.831),(-1.34,1.72,.827),
                 (-.67,1.733,.817),(.416,1.675,.817),(.98,1.252,.927)]
        lower = [(-2.195,1.196,.927),(-1.84,1.226,.966),(-1.34,1.235,.980),
                 (-.67,1.228,.972),(.416,1.231,.971),(.98,1.226,.970)]
        for j, name in enumerate(("tail edge","quarter","rear door","front door","windscreen pillar")):
            points = [edge(*lower[j]),edge(*upper[j]),edge(*upper[j+1]),edge(*lower[j+1])]
            if j in (0,4):
                panel(f"{name} opaque {side}",points,m["trim"],parent)
            else:
                panel(f"{name} side glazing {side}",points,m["glass"],parent)
            if j in (1,2,3):
                tube(f"Window vertical seal {side} {j}",[edge(*lower[j]),edge(*upper[j])],.027,m["trim"],parent)
        tube(f"Belt moulding {side}",[edge(*p) for p in lower],.022,m["trim"],parent)
        tube(f"Roof halo {side}",[edge(*p) for p in upper],.021,m["trim"],parent)
    panel("Sloped windshield",[(1.004,-.877,1.258),(.468,-.811,1.679),(.468,.811,1.679),(1.004,.877,1.258)],m["windshield"],parent)
    panel("Inclined tailgate glass",[(-2.253,.818,1.193),(-2.053,.827,1.608),(-2.053,-.827,1.608),(-2.253,-.818,1.193)],m["glass"],parent)
    box("Rear spoiler",(-2.124,0,1.688),(.235,1.78,.058),m["trim"],parent)
    for side in (-1,1):
        tube("Windscreen wiper",[(.966,side*.702,1.292),(.898,side*.21,1.337)],.014,m["trim"],parent)
        tube("Roof rail",[(.188,side*.692,1.760),(-.24,side*.694,1.780),(-1.65,side*.696,1.762)],.012,m["trim"],parent)


def fascia(parent,m):
    for side, tag in ((-1,"Right"),(1,"Left")):
        front_patch = [(2.330,side*.532,1.020),(2.290,side*.874,1.068),(2.140,side*.958,1.101),
                       (2.177,side*.927,1.004),(2.326,side*.548,.943)]
        panel(f"Early L494 headlamp outer {tag}",front_patch,m["lens"],parent)
        line = [(x+.006,y,z) for x,y,z in front_patch[:3]]
        tube("Light_Day_"+tag,line,.016,m["white"],parent)
        for shift in (.016,.115):
            box("Light_Low_Beam_"+tag,(2.322,side*(.605+shift),.990),(.040,.064,.052),m["white"],parent,.008)
        tube("Light_Indicator_"+tag,[(2.299,side*.782,1.033),(2.158,side*.938,1.074)],.010,m["amber"],parent)
        rear_patch = [(-2.337,side*.486,1.091),(-2.286,side*.879,1.136),(-2.150,side*.970,1.123),
                      (-2.174,side*.965,1.015),(-2.334,side*.521,1.023)]
        panel(f"Wraparound tail lamp {tag}",rear_patch,m["red_lens"],parent)
        tube("Light_Brake_"+tag,[(-2.345,side*.514,1.064),(-2.287,side*.870,1.098),(-2.182,side*.951,1.086)],.017,m["red"],parent)
        tube("Light_Indicator_"+tag,[(-2.317,side*.679,1.049),(-2.247,side*.94,1.071)],.012,m["amber"],parent)
        tube("Tailgate seam "+tag,[(-2.328,side*.67,.574),(-2.386,side*.762,.777),(-2.317,side*.876,1.104),(-2.173,side*.827,1.548)],.010,m["trim"],parent)
        box("Foglamp bezel "+tag,(2.258,side*.794,.62),(.094,.223,.102),m["trim"],parent)
        box("Foglamp "+tag,(2.303,side*.796,.619),(.010,.135,.026),m["lens"],parent,.005)
        box("Bright exhaust "+tag,(-2.341,side*.671,.414),(.145,.203,.067),m["bright"],parent,.024)
        box("Exhaust opening "+tag,(-2.417,side*.671,.415),(.011,.164,.035),m["trim"],parent,.006)
    box("Upper radiator surround",(2.363,0,.990),(.082,1.104,.175),m["trim"],parent,.029)
    box("Lower radiator opening",(2.326,0,.616),(.154,1.164,.239),m["trim"],parent,.035)
    for z in (.943,.977,1.011,1.045):
        tube("Flat radiator blade",[(2.409,-.494,z),(2.409,-.29,z+.007),(2.409,.29,z+.007),(2.409,.494,z)],.009,m["bright"],parent)
    for z in (.542,.581,.624,.664,.704):
        tube("Lower grille louvre",[(2.405,-.52,z),(2.420,0,z-.008),(2.405,.52,z)],.009,m["gray"],parent)
    for y in (-.42,-.28,-.14,0,.14,.28,.42):
        tube("Lower grille rib",[(2.414,y,.52),(2.421,y,.713)],.008,m["trim"],parent)
    box("Front undertray",(2.234,0,.424),(.390,1.44,.075),m["gray"],parent,.029)
    box("Tailgate finish panel",(-2.375,0,1.031),(.070,1.107,.082),m["trim"],parent,.012)
    box("Rear diffuser",(-2.232,0,.434),(.360,1.41,.100),m["gray"],parent,.032)
    tube("Center high mounted stop lamp",[(-2.218,-.311,1.654),(-2.218,.311,1.654)],.011,m["red"],parent)


def doors_interiors(parent,m):
    for side, label in ((1,"Left"),(-1,"Right")):
        for index,(lead,aft) in enumerate(((.666,-.637),(-.655,-1.565))):
            hinge = group(f"Grp_Door_{label}_{index}",(lead,side*.936,.95),parent)
            def local(x,y,z):
                return (x-lead,y-side*.936,z-.95)
            outer = [local(lead-.013,side*.998,1.176),local(aft+.014,side*.993,1.183),
                     local(aft+.027,side*.977,.60),local(lead-.013,side*.981,.58)]
            panel(f"Sculpted door {label} {index}",outer,m["body"],hinge)
            tube("Door shut line",outer,.009,m["trim"],hinge,closed=True)
            # Interior door card and handle remain part of the hinged assembly.
            box("Grained interior door card",local((lead+aft)*.5,side*.903,.831), (lead-aft-.07,.059,.485),m["leather"],hinge,.031)
            box("Interior satin release",local(lead-.23,side*.862,1.007),(.11,.025,.038),m["bright"],hinge,.011)
            box("Pull armrest",local((lead+aft)*.5,side*.87,.895),(lead-aft-.21,.032,.071),m["gray"],hinge,.025)
            box("Recessed exterior handle",local(aft+.157,side*1.007,1.127),(.169,.036,.033),m["gray"],hinge,.011)
        tube("Front fender vent border",[(.704,side*1.008,1.15),(1.029,side*1.015,1.157),(.967,side*1.002,1.054),(.733,side*.993,1.022)],.013,m["bright"],parent,closed=True)
        box("Front fender vent",(.865,side*1.006,1.102),(.267,.021,.068),m["trim"],parent,.009)
        box("Mirror arm",(.722,side*.949,1.321),(.192,.191,.051),m["trim"],parent,.026)
        box("Door-mounted mirror "+label,(.765,side*1.033,1.351),(.235,.153,.119),m["body"],parent,.044)
        box("Mirror backing glass "+label,(.665,side*1.034,1.351),(.008,.124,.072),m["mirror"],parent,.020)
    box("Passenger floor",(0,0,.463),(3.65,1.744,.057),m["carpet"],parent,.026)
    box("Ebony molded dashboard",(.744,0,1.032),(.412,1.77,.233),m["leather"],parent,.086)
    box("Passenger aluminum trim",(.565,-.423,1.032),(.042,.760,.043),m["bright"],parent,.012)
    box("Center climate/audio panel",(.509,0,.928),(.125,.388,.227),m["gray"],parent,.025)
    box("Recessed 2015 infotainment glass",(.448,0,1.009),(.009,.262,.135),m["screen"],parent,.009)
    for y in (-.158,.158):
        box("Outer vertical center vent",(.443,y,1.018),(.019,.048,.142),m["trim"],parent,.007)
        for z in (.968,.991,1.017,1.045,1.071):
            box("Vent directional blade",(.432,y,z),(.012,.045,.004),m["gray"],parent,.002)
    for y in (-.106,0,.106):
        box("Analog climate rotary",(.441,y,.871),(.035,.046,.040),m["bright"],parent,.010)
    box("Center transmission tunnel",(-.097,0,.719),(1.194,.348,.309),m["leather"],parent,.082)
    box("Bridge console trim",(.201,0,.851),(.489,.276,.055),m["bright"],parent,.018)
    box("Early automatic shift lever",(.242,-.004,.914),(.072,.091,.106),m["trim"],parent,.026)
    box("Center elbow bolster",(-.449,0,.878),(.467,.316,.088),m["leather"],parent,.042)
    box("Instrument brow",(.611,.452,1.155),(.277,.431,.160),m["trim"],parent,.051)
    box("Instrument recess",(.468,.452,1.119),(.018,.376,.115),m["screen"],parent,.019)
    for y in (.363,.555):
        tube("Analog gauge satin bezel",[(.454,y+math.cos(i*math.tau/40)*.044,1.117+math.sin(i*math.tau/40)*.040) for i in range(40)],.003,m["bright"],parent,closed=True)
    steering = group("Grp_Steering",(.322,.444,1.058),parent)
    tube("Three-spoke steering wheel",[(math.sin(t*math.tau/48)*.043,math.cos(t*math.tau/48)*.179,math.sin(t*math.tau/48)*.179) for t in range(48)],.019,m["leather"],steering,closed=True)
    box("Airbag center trim",(0,0,0),(.068,.178,.109),m["trim"],steering,.021)
    for y in (-.132,.132):
        tube("Outer steering spoke",[(0,math.copysign(.039,y),-.027),(.001,y,-.035)],.018,m["bright"],steering)
    tube("Lower split steering spoke",[(0,-.025,-.03),(-.036,0,-.152),(0,.025,-.03)],.013,m["bright"],steering)
    for y in (.395,.541):
        box("Pedal",(.730,y,.635),(.026,.079,.128),m["gray"],parent,.013)
    for row,x in enumerate((-.252,-1.30)):
        for side in (-1,1):
            y=side*.482
            box("Leather contoured seat base",(x,y,.648),(.524,.490,.191),m["leather"],parent,.062)
            back = box("Seat backrest",(x-.234,y,.925),(.181,.472,.508),m["leather"],parent,.065)
            back.rotation_euler.y = -.15
            for offset in (-.201,.201):
                box("Side seat bolster",(x+.02,y+offset,.729),(.447,.071,.088),m["leather"],parent,.038)
            box("Padded headrest",(x-.258,y,1.243),(.147,.273,.172),m["leather"],parent,.048)
            if row == 0:
                for yy in (y-.078,y+.078):
                    tube("Headrest contact rail",[(x-.257,yy,1.101),(x-.257,yy,1.192)],.008,m["bright"],parent)
    box("Leather rear middle seat",(-1.329,0,.661),(.44,.435,.202),m["leather"],parent,.047)
    box("Padded rear middle back",(-1.544,0,.925),(.155,.432,.445),m["leather"],parent,.051)
    box("Mirror stem",(.249,0,1.566),(.067,.051,.094),m["trim"],parent,.012)
    box("Interior rear-view mirror",(.203,0,1.517),(.064,.267,.057),m["mirror"],parent,.019)


def wheels(parent,m,lod):
    for a,x in enumerate((FRONT,REAR)):
        track = (66.5 if a==0 else 66.3)*.0254
        for column,side in enumerate((1,-1)):
            hub = group(f"Grp_Wheel_{a}_{column}",(x,track*.5*side,WHEEL_R),parent)
            steer = group(f"Grp_Wheel_Steering_{a}_{column}",parent=hub)
            spin = group(f"Grp_Wheel_Steering_Rotating_{a}_{column}",parent=steer)
            tire = [(r,s*side) for r,s in [
                (.261,-.137),(.317,-.139),(.357,-.139),(.377,-.114),(.384,-.081),(.385,.077),
                (.379,.109),(.360,.133),(.317,.142),(.259,.139),(.261,-.137),
            ]]
            radial("20-inch HSE road tyre",tire,m["rubber"],spin,64 if lod else 30)
            rim = [(r,s*side) for r,s in [(.185,-.093),(.24,-.092),(.253,.098),(.257,.128),(.247,.141),(.237,.142),(.230,.121),(.225,.097),(.185,.065)]]
            radial("Cast rim channel",rim,m["bright"],spin,60 if lod else 30)
            radial("Brake disc profile",[(r,s*side) for r,s in [(.004,.032),(.14,.032),(.176,.048),(.178,.058),(.173,.063),(.058,.063)]],m["gray"],spin,48 if lod else 24)
            box("Brake caliper",(.126,.048*side,.129),(.075,.05,.065),m["gray"],steer,.013)
            for k in range(5):
                angle=k*math.tau/5
                for split in (-1,1):
                    spoke=[]
                    for r,t,y in [(.050,-.028,.118),(.128,-.020,.123),(.236,-.010+.014*split,.126),(.235,.008+.014*split,.125),(.128,.023,.125),(.052,.025,.118)]:
                        t+=split*max(0,r-.09)*.26
                        spoke.append((r*math.cos(angle)-t*math.sin(angle), y*side, r*math.sin(angle)+t*math.cos(angle)))
                    panel("Five split spoke",spoke,m["bright"],spin)
            radial("Wheel hub",[(r,s*side) for r,s in [(0,.144),(.046,.143),(.059,.137),(.066,.118)]],m["gray"],spin,32)
            if lod:
                for i in range(5):
                    t=i*math.tau/5
                    radial("Lug head",[(0,0),(.008,0),(.008,.009*side),(0,.009*side)],m["bright"],
                           group("Lug position",(math.cos(t)*.047,side*.135,math.sin(t)*.047),spin),6)
                for sign in (-1,1):
                    for i in range(49):
                        tread_angle=i*math.tau/49
                        tread=[(math.cos(t)*r,s,math.sin(t)*r) for t,r,s in
                               [(tread_angle-.021,.384,sign*.025),(tread_angle+.009,.385,sign*.06),(tread_angle+.046,.379,sign*.105),(tread_angle+.017,.378,sign*.103)]]
                        panel("Tread siping",tread,m["groove"],spin)


def number_plate(parent,m):
    typeface = bpy.data.fonts.load(str(ROOT/"assets/textures/city-font.otf"))
    for direction, x in ((1,LENGTH*.5),(-1,-LENGTH*.5)):
        badge = "Front" if direction>0 else "Rear"
        z = .809 if direction>0 else .825
        box(f"{badge} plate border", (x,0,z),(.010,.440,.140),m["white"],parent,.003)
        box(f"{badge} game blue plate",(x+direction*.0053,0,z),(.001,.432,.132),m["blue"],parent,.003)
        text = bpy.data.curves.new(f"{badge} plate letters","FONT")
        text.font = typeface
        text.body = PLATE
        text.align_x = "CENTER"
        text.align_y = "CENTER"
        text.size = .084
        text.space_character = 1.10
        obj = bpy.data.objects.new(f"{badge} game plate {PLATE}",text)
        bpy.context.collection.objects.link(obj)
        obj.parent = parent
        obj.location = (x+direction*.0062,0,z)
        obj.rotation_euler = Matrix(((0,0,direction),(direction,0,0),(0,1,0))).to_euler()
        text.materials.append(m["white"])
        bpy.context.view_layer.update()
        if obj.dimensions.y > .406:
            obj.scale.x *= .406/obj.dimensions.y
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.ops.object.convert(target="MESH")


def make(lod):
    parent = group("RRS_L494_2015_BLACK")
    parent["game_vehicle_id"] = "RRS_L494_2015_BLACK"
    parent["game_plate_text"] = PLATE
    colors = {
        "body": ("Santorini black game finish",(.013,.018,.023,1),.27,.62,.48),
        "trim": ("Textured black polymer",(.018,.022,.026,1),.54,.05,0),
        "gray": ("Dark satin aluminum",(.074,.085,.096,1),.38,.62,0),
        "bright": ("HSE diamond turned alloy",(.40,.43,.46,1),.29,.71,0),
        "glass": ("Side privacy glass",(.057,.091,.119,.38),.17,.11,.32),
        "windshield": ("Laminated front glazing",(.055,.109,.142,.19),.15,.10,.28),
        "mirror": ("Mirror backing",(.41,.49,.56,1),.10,.81,0),
        "lens": ("Smoked clear lamp housing",(.078,.109,.118,1),.24,.30,.28),
        "red_lens": ("Red lamp housing",(.19,.011,.02,1),.22,.18,.28),
        "leather": ("Ebony textured leather",(.038,.044,.051,1),.67,.03,0),
        "screen": ("Instrument dark glass",(.012,.021,.029,1),.31,.07,.22),
        "carpet": ("Dark cabin carpet",(.023,.027,.030,1),.92,0,0),
        "red": ("Brake optical material",(.51,.019,.032,1),.26,.11,.15),
        "amber": ("Indicator optical material",(.58,.198,.014,1),.26,.07,.10),
        "white": ("White optical or type detail",(.90,.94,1,1),.29,.13,.12),
        "blue": ("Game ordinary-car plate blue",(.006,.084,.329,1),.34,.11,0),
        "rubber": ("Road tyre rubber",(.023,.026,.027,1),.76,.0,0),
        "groove": ("Cut rubber tread valleys",(.009,.009,.011,1),.93,0,0),
    }
    m={k:paint(*values) for k,values in colors.items()}
    hull(parent,m,lod)
    greenhouse(parent,m)
    fascia(parent,m)
    wheels(parent,m,lod)
    if lod:
        doors_interiors(parent,m)
    number_plate(parent,m)
    return parent


def build(destination, reset_scene=True):
    if reset_scene:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    destination.mkdir(parents=True,exist_ok=True)
    for name, detail in (("near",True),("traffic",False)):
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        make(detail)
        bpy.context.scene.unit_settings.system = "METRIC"
        if detail:
            bpy.ops.wm.save_as_mainfile(filepath=str(destination/"rrs_l494_2015.blend"),copy=True)
        bpy.ops.export_scene.gltf(filepath=str(destination/f"rrs_l494_v10_{name}.glb"),
                                 export_format="GLB", export_animations=False, export_extras=True)
    print(f"L494_MODEL-WRITTEN wheelbase={AXLE:.6f} length={LENGTH:.6f} plate={PLATE}")


if __name__ == "__main__":
    import sys
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination",type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    build(args.destination)
