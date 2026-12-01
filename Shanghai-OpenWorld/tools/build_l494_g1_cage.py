"""Build a separate multi-station exterior study for G1 only."""
from pathlib import Path
from math import tau,cos,sin,sqrt
import json
import sys

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree


DATA = json.loads((Path(__file__).resolve().parents[1] /
    "references/l494_2015/dimensions.json").read_text())
AXLES = (DATA["rear_axle_x_mm"] / 1000, DATA["front_axle_x_mm"] / 1000)
RADIUS = DATA["tyre_nominal_diameter_mm"] / 2000
# X, closed lower datum, shoulder Z, roof crown Z, lower, shoulder and upper half widths.
# These are an independent proportion study. Widths between measured stations are estimates.
STATIONS = [
    (-2.4264,.614,.705,.740,.49,.70,.53),
    (-2.395,.558,.819,.911,.67,.843,.62),
    (-2.331,.470,1.018,1.144,.80,.918,.712),
    (-2.200,.370,1.160,1.311,.88,.958,.777),
    (-2.026,.327,1.197,1.504,.929,.980,.766),
    (-1.908,.301,1.208,1.666,.938,.989,.730),
    (-1.777,.259,1.208,1.748,.941,.989,.727),
    (-1.537,.264,1.207,1.768,.935,.990,.747),
    (-1.205,.266,1.209,1.774,.923,.989,.754),
    (-.842,.269,1.213,1.781,.916,.979,.759),
    (-.525,.270,1.213,1.781,.914,.969,.764),
    (-.254,.274,1.215,1.780,.918,.961,.763),
    (.031,.276,1.217,1.777,.923,.958,.751),
    (.252,.275,1.221,1.764,.926,.953,.725),
    (.385,.270,1.225,1.726,.930,.953,.716),
    (.585,.272,1.226,1.605,.932,.949,.733),
    (.770,.275,1.226,1.465,.934,.952,.773),
    (.958,.273,1.224,1.326,.943,.957,.824),
    (1.090,.259,1.213,1.240,.951,.968,.885),
    (1.332,.264,1.200,1.228,.951,.978,.901),
    (1.645,.276,1.179,1.212,.952,.985,.898),
    (1.893,.292,1.148,1.177,.938,.973,.875),
    (2.089,.307,1.106,1.141,.911,.948,.841),
    (2.248,.329,1.010,1.024,.871,.916,.808),
    (2.354,.344,.874,.930,.811,.884,.752),
    (2.411,.460,.737,.814,.703,.827,.670),
    (2.425,.559,.642,.724,.594,.746,.607),
]


def evaluate(x):
    for left, right in zip(STATIONS, STATIONS[1:]):
        if x <= right[0]:
            w = (x-left[0]) / (right[0]-left[0])
            return [a+(b-a)*w for a,b in zip(left[1:],right[1:])]
    return STATIONS[-1][1:]


def ring(x):
    lower, waist, roof, base_width, shoulder_width, upper_width = evaluate(x)
    wheel = min(abs(x-axle) for axle in AXLES)
    arch = lower
    if wheel < .447:
        arch = max(lower, .325 + .504*sqrt(1-(wheel/.447)**2))
    # The underfloor is inset from the tyre planes, which keeps the open wheel break.
    half = [(0, lower+.019), (base_width*.59, lower+.018),
            (base_width*.95, arch), (base_width*1.015, arch+.017),
            (base_width+(shoulder_width-base_width)*.68, arch+.63*(waist-arch)),
            (shoulder_width, waist-.012), (shoulder_width*.995, waist+.015),
            (upper_width*.48+shoulder_width*.52, waist+.49*(roof-waist)),
            (upper_width, roof-.030), (upper_width*.955, roof-.013),
            (upper_width*.68, roof-.004), (0, roof)]
    return [(x,y,z) for y,z in half]+[(x,-y,z) for y,z in reversed(half[1:-1])]


# Z, centre X, half-width and depth of the short folded corner return.
# The pre-facelift HSE tail has a raked upper plane, a nearly planar tailgate,
# and a lower bumper face that stands proud of both.
REAR_FOLDS = [
    (.398,-2.217,.718,.099),
    (.538,-2.352,.834,.085),
    (.653,-2.4264,.911,.062),
    (.751,-2.374,.958,.085),
    (1.075,-2.338,.974,.105),
    (1.194,-2.297,.952,.107),
    (1.294,-2.212,.826,.091),
    (1.685,-1.800,.682,.047),
]
REAR_FACE_EDGE = .89
REAR_SPAN = (-1.,-REAR_FACE_EDGE,0.,REAR_FACE_EDGE,1.)


def rear_surface(front_rings):
    rows,cols=len(REAR_FOLDS),len(REAR_SPAN)
    def index(row,col):
        return row*cols+col
    vertices=[]
    for z,x,width,return_depth in REAR_FOLDS:
        for fraction in REAR_SPAN:
            shoulder=max(0.,(abs(fraction)-REAR_FACE_EDGE)/(1.-REAR_FACE_EDGE))
            vertices.append((x+return_depth*shoulder,width*fraction,z+.006*shoulder))
    faces=[(index(row,col),index(row+1,col),index(row+1,col+1),index(row,col+1))
           for row in range(rows-1) for col in range(cols-1)]
    perimeter = [index(0,col) for col in range(2,cols)]
    perimeter += [index(row,cols-1) for row in range(1,rows)]
    perimeter += [index(rows-1,col) for col in range(cols-2,-1,-1)]
    perimeter += [index(row,0) for row in range(rows-2,-1,-1)]
    perimeter += [index(0,1)]
    assert len(perimeter)==len(front_rings[0])
    final_ring = [Vector(vertices[i]) for i in perimeter]
    first = [Vector(v) for v in front_rings[0]]
    # A tight support row next to the corner preserves the bevel, with a
    # wider transition row toward the quarter panel to keep the side smooth.
    rings = [[a.lerp(b,weight) for a,b in zip(final_ring,first)] for weight in (.055,.43)]
    connected=perimeter
    for positions in [*rings,*front_rings]:
        start=len(vertices)
        count=len(connected)
        vertices.extend(positions)
        following=list(range(start,start+count))
        faces.extend((connected[i],following[i],following[(i+1)%count],connected[(i+1)%count])
                     for i in range(count))
        connected=following
    faces.append(tuple(reversed(connected)))
    crease = {}
    for row in (2,3,5,6):
        for col in range(cols-1):
            crease[frozenset((index(row,col),index(row,col+1)))]= .91 if row in (3,6) else .79
    for row in range(1,rows-1):
        for col in (1,3):
            crease[frozenset((index(row,col),index(row+1,col)))]=.76
    return vertices,faces,crease


def mesh_object(name, coords, faces, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(coords,[],faces)
    volume=bmesh.new()
    volume.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(volume,faces=list(volume.faces))
    volume.to_mesh(mesh)
    volume.free()
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def side_guides(scene, cage):
    """Lay glass and beltline measurement guides on the fitted surface itself."""
    group = bpy.data.collections.new("G1 guide marks - no render or export")
    scene.collection.children.link(group)
    tree = BVHTree.FromObject(cage,bpy.context.evaluated_depsgraph_get())
    paths = {
        "A to D glass opening": [(-2.05,1.252),(-1.76,1.669),(-1.23,1.698),
                                 (-.64,1.704),(.24,1.696),(.47,1.624),
                                 (.70,1.466),(.929,1.282),(.58,1.256),
                                 (-.15,1.246),(-1.075,1.247),(-2.05,1.252)],
        "B pillar": [(-.265,1.697),(-.116,1.247)],
        "C pillar": [(-1.153,1.697),(-1.283,1.247)],
        "Shoulder and lamp wrap": [(-2.17,1.123),(-1.83,1.184),(-1.123,1.188),
                                   (-.35,1.194),(.39,1.199),(1.03,1.192),
                                   (1.60,1.147),(2.13,1.068)],
    }
    for side in (-1,1):
        for name,anchors in paths.items():
            points=[]
            for a,b in zip(anchors,anchors[1:]):
                for i in range(11):
                    at=Vector(a).lerp(Vector(b),i/11)
                    hit,*_=tree.ray_cast(Vector((at.x,2.0*side,at.y)),Vector((0,-side,0)),3.0)
                    if hit is None:
                        raise ValueError(f"Guide {name} falls outside the exterior shell: {at}")
                    points.append((hit.x,hit.y+side*.003,hit.z,1.))
            curve=bpy.data.curves.new(name,"CURVE")
            curve.dimensions="3D"
            spline=curve.splines.new("POLY")
            spline.points.add(len(points)-1)
            spline.points.foreach_set("co",[value for point in points for value in point])
            obj=bpy.data.objects.new(f"{name} {side:+d}",curve)
            group.objects.link(obj)
            obj.hide_render=True


def build(output):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    clay=bpy.data.materials.new("G1 non-production neutral clay")
    clay.diffuse_color=(.42,.47,.53,1)
    tire=bpy.data.materials.new("G1 tyre datum")
    tire.diffuse_color=(.12,.14,.17,1)
    # Along the wheel breaks the control slices are distributed by the measured
    # axle rather than a coarse grid.
    x_values=sorted({row[0] for row in STATIONS}|{
        round(axle+delta,5) for axle in AXLES
        for delta in (-.448,-.415,-.36,-.27,-.13,0,.13,.27,.36,.415,.448)})
    rings=[ring(x) for x in x_values if x>=-1.777]
    vertices,faces,creases=rear_surface(rings)
    cage=mesh_object("Independent G1 exterior section cage",vertices,faces,clay)
    crease=cage.data.attributes.new("crease_edge","FLOAT","EDGE")
    for edge in cage.data.edges:
        crease.data[edge.index].value=creases.get(frozenset(edge.vertices),0.)
    mod=cage.modifiers.new("Continuous section surface","SUBSURF")
    mod.levels=2
    mod.render_levels=2
    for axle,track in zip(AXLES,(DATA["rear_track_mm"],DATA["front_track_mm"])):
        for sign in (-1,1):
            section=[(-.1275,RADIUS-.044),(-.114,RADIUS-.012),(-.086,RADIUS),
                     (.086,RADIUS),(.114,RADIUS-.012),(.1275,RADIUS-.044)]
            samples=72
            coords=[(axle+radius*cos(tau*i/samples),sign*track/2000+y,
                     RADIUS+radius*sin(tau*i/samples)) for y,radius in section
                    for i in range(samples)]
            panels=[]
            for layer in range(len(section)-1):
                for i in range(samples):
                    j=(i+1)%samples
                    panels.append((samples*layer+i,samples*layer+j,
                                   samples*(layer+1)+j,samples*(layer+1)+i))
            panels.extend([tuple(range(samples)),tuple(range(len(coords)-samples,len(coords)))[::-1]])
            mesh_object(f"Tyre envelope datum {axle:.3f} {sign:+d}",coords,panels,tire)
    # The roof overhang is a separate structural dimension. This short
    # continuous study strip carries its actual tip without simulating trim.
    strips=[]
    for x,width,z in [(-2.021,.650,1.724),(-1.975,.667,1.739),(-1.908,.683,1.755),
                      (-1.825,.696,1.769),(-1.755,.710,1.758)]:
        strips.extend((x,width*f,z-.021*f*f) for f in (-1,-.5,0,.5,1))
    panels=[(i*5+j,(i+1)*5+j,(i+1)*5+j+1,i*5+j+1) for i in range(4) for j in range(4)]
    spoiler=mesh_object("G1 roof overhang datum",strips,panels,clay)
    contour=spoiler.modifiers.new("Overhang thickness","SOLIDIFY")
    contour.thickness=.019
    # Thin size marker objects in the scene tree, not geometry or game export.
    for name,position in [("rear axle",(AXLES[0],0,RADIUS)),("front axle",(AXLES[1],0,RADIUS)),("floor",(0,0,0))]:
        datum=bpy.data.objects.new(name,None)
        scene.collection.objects.link(datum)
        datum.location=position
        datum.empty_display_size=.15
    side_guides(scene,cage)
    scene["stage"]="G1 dimensional study only"
    scene["reference"]="2015 MY HSE brochure. See references/l494_2015/"
    output.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(output/"L494_G1_CONTROL_CAGE.blend"),compress=True)


if __name__=="__main__":
    build(Path(sys.argv[sys.argv.index("--")+1]))
