"""Build a separate multi-station exterior study for G1 only."""
from pathlib import Path
from math import tau,cos,sin,sqrt
import json
import sys

import bpy
import bmesh


DATA = json.loads((Path(__file__).resolve().parents[1] /
    "references/l494_2015/dimensions.json").read_text())
AXLES = (DATA["rear_axle_x_mm"] / 1000, DATA["front_axle_x_mm"] / 1000)
RADIUS = DATA["tyre_nominal_diameter_mm"] / 2000
# X, closed lower datum, shoulder Z, roof crown Z, lower, shoulder and upper half widths.
# These are an independent proportion study. Widths between measured stations are estimates.
STATIONS = [
    (-2.4264,.641,.841,.876,.60,.77,.60),
    (-2.395,.541,.941,1.099,.76,.863,.715),
    (-2.331,.421,1.069,1.207,.855,.930,.750),
    (-2.200,.323,1.176,1.315,.906,.965,.789),
    (-2.026,.263,1.198,1.500,.931,.979,.786),
    (-1.908,.254,1.210,1.676,.938,.989,.735),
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
    (2.089,.310,1.108,1.149,.911,.952,.852),
    (2.248,.340,1.057,1.100,.869,.931,.818),
    (2.354,.352,.960,1.026,.790,.889,.740),
    (2.411,.485,.824,.934,.702,.830,.674),
    (2.425,.599,.790,.878,.594,.738,.575),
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
    rings=[ring(x) for x in x_values]
    sides=len(rings[0])
    vertices=[v for strip in rings for v in strip]
    faces=[]
    for r in range(len(rings)-1):
        for i in range(sides):
            j=(i+1)%sides
            faces.append((r*sides+i,(r+1)*sides+i,(r+1)*sides+j,r*sides+j))
    faces += [tuple(range(sides)),tuple(range(len(vertices)-sides,len(vertices)))[::-1]]
    cage=mesh_object("Independent G1 exterior section cage",vertices,faces,clay)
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
    scene["stage"]="G1 dimensional study only"
    scene["reference"]="2015 MY HSE brochure. See references/l494_2015/"
    output.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(output/"L494_G1_CONTROL_CAGE.blend"),compress=True)


if __name__=="__main__":
    build(Path(sys.argv[sys.argv.index("--")+1]))
