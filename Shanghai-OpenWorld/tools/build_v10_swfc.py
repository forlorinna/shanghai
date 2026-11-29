"""Reconstruct the SWFC tower and podium, then export independent Blender LODs."""
from argparse import ArgumentParser
from functools import partial
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
from blender_landmarks import PALETTE, save_landmark

DOSSIER = TOOLS.parent / "assets/source_dossiers/A002-swfc"
CONTROL = json.loads((DOSSIER / "section-controls.json").read_text())
GEOMETRY = CONTROL["geometry"]
DEPTHS = [(row["height"], row["half_depth"]) for row in CONTROL["depth_controls"]]
HALF_DIAGONAL = GEOMETRY["side_m"] / math.sqrt(2)
ROOF = GEOMETRY["max_height_m"]
SILL, LINTEL = [row["height"] for row in GEOMETRY["opening"]]
SHELL_MATERIALS = ["Glazing", "GlassDark", "Roof", "PortalAluminum"]

PALETTE.update({
    "SWFCPodiumStone": ("727879", 0, .75),
    "SWFCPodiumRoof": ("555b5a", 0, .78),
    "SWFCPodiumGlass": ("506671", .07, .24),
    "SWFCPodiumMetal": ("a3aaa9", .60, .41),
})


def depth(height):
    """Monotone Hermite interpolation of the traced curved-section controls."""
    for i, ((a, p), (b, q)) in enumerate(zip(DEPTHS, DEPTHS[1:])):
        if height > b:
            continue
        l, lp = DEPTHS[max(0, i - 1)]
        r, rp = DEPTHS[min(i + 2, len(DEPTHS) - 1)]
        t = (height - a) / (b - a)
        secant = (q - p) / (b - a)
        m = max(3.0 * secant, (q - lp) / (b - l))
        n = max(3.0 * secant, (rp - p) / (r - a))
        return ((2*t**3 - 3*t*t + 1) * p + (t**3 - 2*t*t + t)*(b-a)*m
                + (-2*t**3 + 3*t*t) * q + (t**3 - t*t)*(b-a)*n)
    return DEPTHS[-1][1]


def section(height, offset=0.0):
    a = HALF_DIAGONAL
    d = min(a - .036, depth(height))
    edge = a - d
    displacement = offset * math.sqrt(2)
    return [(-a-displacement,height,0), (-edge,height,-d-offset),
            (edge,height,-d-offset), (a+displacement,height,0),
            (edge,height,d+offset), (-edge,height,d+offset)]


def polygon_solid(name, rings, palette, materials):
    """Create a temporary Blender solid with outward winding for exact CSG."""
    count = len(rings[0])
    vertices = [(x, -z, y) for ring in rings for x, y, z in ring]
    faces = [tuple(reversed(range(count)))]
    for row in range(len(rings) - 1):
        for side in range(count):
            i, j = row*count + side, row*count + (side+1) % count
            faces.append((i,j,j+count,i+count))
    faces.append(tuple(range(len(vertices)-count,len(vertices))))
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    for label in palette:
        data.materials.append(materials[label])
    wire = bmesh.new()
    wire.from_mesh(data)
    bmesh.ops.recalc_face_normals(wire, faces=list(wire.faces))
    wire.to_mesh(data)
    wire.free()
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return obj


def opening_width(y):
    low, high = GEOMETRY["opening"]
    return low["half_width"] + (high["half_width"]-low["half_width"])*(y-SILL)/(LINTEL-SILL)


def tower_skin(mesh, levels):
    materials = {label: bpy.data.materials.new("_csg_"+label) for label in SHELL_MATERIALS}
    tower = polygon_solid("Tower Envelope", [section(y) for y in levels], SHELL_MATERIALS, materials)
    for face in tower.data.polygons:
        normal = face.normal
        if abs(normal.z) > .72:
            face.material_index = 2
        elif abs(normal.x) < .25:
            face.material_index = 1

    tool = []
    for y in [SILL, LINTEL]:
        w = opening_width(y)
        tool.append([(-w,y,-54),(w,y,-54),(w,y,54),(-w,y,54)])
    cutter = polygon_solid("Sky Deck Cutter", tool, SHELL_MATERIALS, materials)
    for face in cutter.data.polygons:
        face.material_index = 3

    cut = tower.modifiers.new("Inverted trapezoid through tower", "BOOLEAN")
    cut.operation = "DIFFERENCE"
    cut.solver = "EXACT"
    cut.object = cutter
    bpy.context.view_layer.update()
    evaluated = tower.evaluated_get(bpy.context.evaluated_depsgraph_get())
    checked = evaluated.to_mesh()
    try:
        topology = bmesh.new()
        topology.from_mesh(checked)
        if any(not edge.is_manifold for edge in topology.edges):
            raise RuntimeError("The cut tower shell is no longer manifold")
        topology.free()
        for face in checked.polygons:
            material = checked.materials[face.material_index]
            label = material.name.removeprefix("_csg_")
            points = [checked.vertices[i].co for i in face.vertices]
            mesh.face(label, *((p.x,p.z,-p.y) for p in reversed(points)))
    finally:
        evaluated.to_mesh_clear()
        for obj in [tower,cutter]:
            data = obj.data
            bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.meshes.remove(data)
        for material in materials.values():
            bpy.data.materials.remove(material)


def lerp(a, b, t):
    return tuple(u+(v-u)*t for u,v in zip(a,b))


def facade(mesh, mode):
    """Glazing joints and shallow aluminum strips follow each six-sided section."""
    if mode == "far":
        return
    step = 4.46 if mode == "near" else 13.38
    for index in range(1, math.ceil(ROOF / step) - 1):
        y = index*step
        next_y = min(y+step, ROOF-.6)
        if y < LINTEL+.4 and next_y > SILL-.3:
            continue
        ring = section(y, .060)
        above = section(next_y, .061)
        for edge, (a, b) in enumerate(zip(ring, ring[1:]+ring[:1])):
            if math.dist(a,b) < 1.0:
                continue
            mesh.face("Silver", a,b,(b[0],y+.047,b[2]),(a[0],y+.047,a[2]))
            if mode != "near":
                continue
            cols = max(1, round(math.dist(a,b)/1.57))
            c,d = above[edge],above[(edge+1) % 6]
            for col in range(1,cols):
                along = col/cols
                side = .012/cols
                mesh.face("Silver",lerp(a,b,along-side),lerp(a,b,along+side),
                          lerp(c,d,along+side),lerp(c,d,along-side))

    for sign in (-1,1):
        for end in (-1,1):
            a,b = (SILL+.05,LINTEL-.05)
            mesh.beam("Silver",(end*opening_width(a), a, sign*(depth(a)+.06)),
                      (end*opening_width(b), b, sign*(depth(b)+.06)), .17, 5)
        mesh.beam("Silver",(-opening_width(LINTEL),LINTEL,sign*(depth(LINTEL)+.05)),
                  (opening_width(LINTEL),LINTEL,sign*(depth(LINTEL)+.05)),.14,5)


def podium(mesh, mode):
    footprint = [tuple(p) for p in CONTROL["podium"]["outline_local_xz"]]
    levels = [0., .31, 5.08, 5.34, 10.00, 10.24, 14.76, 15.06, 20.85, 22.]
    if mode != "near":
        levels = [0., .38, 5.34, 20.85, 22.]
    for a,b in zip(footprint,footprint[1:]+footprint[:1]):
        dx,dz = (b[0]-a[0],b[1]-a[1])
        length = math.hypot(dx,dz)
        # The archived footprint is CCW in the Blender/Godot horizontal plane.
        nx,nz = dz/length,-dx/length
        columns = max(1, round(length/(2.1 if mode=="near" else 5.1)))
        def point(part,y,recess=0):
            return (a[0]+part*dx-recess*nx,y,a[1]+part*dz-recess*nz)
        for floor,(low,high) in enumerate(zip(levels,levels[1:])):
            thin = high-low < 1.4
            panel = "SWFCPodiumStone" if thin else "SWFCPodiumGlass"
            if thin or mode == "far":
                mesh.face(panel,point(0,low),point(1,low),point(1,high),point(0,high))
                continue
            gap = .027/length
            for i in range(columns):
                l,r = i/columns,(i+1)/columns
                frame = "SWFCPodiumMetal" if i%4 else "SWFCPodiumStone"
                mesh.face(panel,point(l+gap,low+.048,.072),point(r-gap,low+.048,.072),
                          point(r-gap,high-.042,.072),point(l+gap,high-.042,.072))
                mesh.face(frame,point(l,low),point(l+gap,low),point(l+gap,high),point(l,high))
                mesh.face(frame,point(r-gap,low),point(r,low),point(r,high),point(r-gap,high))
    mesh.face("SWFCPodiumRoof",*((x,22.,z) for x,z in reversed(footprint)))
    if mode == "far":
        return
    # Public east elevation shows a recessed lower entrance, long overhang
    # and stone base. The photo does not provide measurable bracket positions.
    for x,z,span in [(-87.5,62.7,14.4),(51.6,49.2,19.2)]:
        points = [(x-span/2,5.8,z),(x+span/2,5.8,z),
                  (x+span/2,5.37,z+5.8),(x-span/2,5.37,z+5.8)]
        mesh.face("SWFCPodiumRoof",*points)
        mesh.face("SWFCPodiumMetal",*[(a,b-.17,c) for a,b,c in reversed(points)])
        for step in range(3 if mode == "near" else 1):
            mesh.box("SWFCPodiumStone",(x,.09+.12*step,z+5.45-.54*step),
                     span,.18+.24*step,1.02)
        for part in [0.,1.]:
            a=x-span*.5+part*span
            mesh.beam("SWFCPodiumMetal",(a,.22,z+5.4),(a,5.43,z+5.4),.12,8)


def model(mesh, mode):
    steps={"near":108,"mid":39,"far":21}[mode]
    levels = sorted({*(ROOF*i/steps for i in range(steps+1)),SILL,LINTEL,
                     float(GEOMETRY["main_roof_m"])})
    tower_skin(mesh,levels)
    facade(mesh,mode)
    podium(mesh,mode)


def build(destination=TOOLS.parent / "assets/models", reset_scene=True):
    for detail in ("near","mid","far"):
        save_landmark("swfc",detail,partial(model,mode=detail),destination/"landmarks",
                      destination/"source_blend",reset_scene=reset_scene)


if __name__ == "__main__":
    parser=ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=TOOLS.parent/"assets/models")
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    build(args.output)
