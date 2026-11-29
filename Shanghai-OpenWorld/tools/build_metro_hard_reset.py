"""Reproducible original public-space, rolling stock and corridor meshes for Godot."""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector
sys.path.insert(0, str(Path(__file__).resolve().parent))
from blender_landmarks import Meshes, rgb

PALETTE = {
    "stone": ("9e9d96", 0, .42), "stone_alt": ("8b8c87", 0, .48), "granite": ("9e8069", 0, .29),
    "champagne": ("a0844d", .57, .44), "wood": ("9a7344", 0, .59), "burgundy": ("70565c", .14, .48),
    "grout": ("626562", 0, .68), "pale": ("cac9bd", 0, .47),
    "blue_stone": ("636e7b", 0, .42), "cream": ("a98c74", 0, .49),
    "soffit": ("414749", .12, .66), "alloy": ("bac2c2", .73, .37),
    "steel": ("748486", .67, .31), "black": ("253035", .18, .56),
    "yellow": ("d2a845", 0, .55), "green": ("83b936", .05, .47),
    "olive": ("8e7951", .18, .38), "plum": ("9465a9", .08, .46),
    "red": ("b32c3f", .06, .49), "white": ("e4e2db", .14, .34),
    "lamp": ("f5f1de", 0, .27), "azure": ("66bfdf", .15, .38),
    "warm": ("e6a862", .21, .39), "glass": ("84afb7", .22, .17),
    "track": ("3e3b38", .05, .85), "seat": ("667e89", 0, .4),
}

def material(name):
    color, metal, rough = PALETTE[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    col = (*rgb(color), 1)
    mat.diffuse_color = col
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if name in ("lamp","azure","warm","red"):
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = 1.4 if name == "lamp" else .24
    if name == "glass":
        mat.surface_render_method = "DITHERED"
        bsdf.inputs["Alpha"].default_value = .28
    return mat

def commit(key, m):
    for part, (verts, polys) in m.groups.items():
        mesh = bpy.data.meshes.new(part)
        mesh.from_pydata(verts, [], polys)
        mesh.update()
        obj = bpy.data.objects.new(f"{key}_{part}", mesh)
        bpy.context.collection.objects.link(obj)
        mesh.materials.append(bpy.data.materials.get(part) or material(part))
        # Meter-space planar UVs for subsequent photographed surface substitutions.
        uv = mesh.uv_layers.new(name="Metric")
        for face in mesh.polygons:
            axis = max(range(3), key=lambda i: abs(face.normal[i]))
            axes = [i for i in range(3) if i != axis]
            for i in face.loop_indices:
                p = verts[mesh.loops[i].vertex_index]
                uv.data[i].uv = (p[axes[0]] * .5, p[axes[1]] * .5)

def station(accent, scheme, half, street_access=False):
    m = Meshes(True)
    feature = {"l2":"stone","nanjing":"blue_stone","l14":"champagne","yuyuan":"cream",
               "tiantong":"pale","pudong":"pale","pudong14":"pale"}.get(scheme, "stone")
    # Public island section, station hall and black track wall.
    m.box("grout", (0,-.12,2.5), 2*half+1,.23,7.3)
    m.box("grout", (0,3.90,22), 31,.19,16)
    m.box("track", (0,-.69,-2.71), 2*half+1,.26,3.2)
    m.box("soffit",(0,1.7,-4.36),2*half+1,5,.22)
    for x in range(-half,half+1):
        for iz in range(7):
            z = -.88+iz*1.03
            stone = "granite" if scheme in ("l14","pudong14","tiantong") else ("stone_alt" if (x*7+iz*3)%17==0 else "stone")
            m.face(stone,(x-.496,.012,z-.507),(x-.496,.012,z+.507),
                   (x+.496,.012,z+.507),(x+.496,.012,z-.507))
        m.box("yellow",(x,.019,-.56),.992,.019,.29)
        for iz in range(2 if abs(x)<27 else 1):
            for ix in range(4 if abs(x)<27 else 2):
                m.lathe("yellow", x-.37+ix*.246, -.63+iz*.13, [(.029,.043),(.037,.036)], 6)
        m.box("track",(x,-.61,-2.65),.32,.12,2.42)
    for z in [-3.37,-1.94]:
        m.box("steel",(0,-.49,z),2*half+1,.14,.073)
    for x in range(-15,16):
        for z in range(14,30):
            m.box("granite" if scheme == "l14" else ("stone_alt" if (x*13+z*3)%11==0 else "pale"),(x,4.001,z+.48),.992,.018,.992)
    m.box("yellow",(0,4.022,22),.32,.018,15.2)
    # Platform edge mullions and fixed glazing between moving door openings.
    for x in range(-half+2,half-1,5):
        for offset in [-1.06,1.06]:
            m.box("alloy",(x+offset,1.22,-1.18),.085,2.45,.12)
        m.box("glass",(x+2.5,1.23,-1.18),2.87,2.15,.048)
        m.box("black",(x+2.5,.25,-1.18),2.90,.50,.1)
        m.box("yellow",(x+2.5,.77,-1.146),2.82,.04,.025)
        if x%10 == 0:
            m.box("black",(x+2.5,1.72,-1.13),.43,.48,.055)
            m.box("azure",(x+2.5,1.72,-1.10),.35,.39,.018)
    m.box("white",(0,2.53,-1.18),2*half+1,.44,.32)
    m.box(accent,(0,2.36,-.995),2*half+1,.063,.037)
    # Platform cladding, joint lines, suspended spandrels and sidewalls.
    for x,w in [(-(half+2.2)*.5,half-1.7),((half+2.2)*.5,half-1.7)]:
        m.box(feature,(x,1.96,6.20),w,3.9,.22)
        if scheme in ("pudong14", "tiantong"):
            for y in (.12, .83, 1.58, 2.68, 3.50):
                m.box("black" if y==.12 else "grout",(x,y,6.078),w,.05 if y==.12 else .012,.038)
            for ix in range(math.ceil(w/1.2)):
                panel_x = x-w/2+.58+ix*1.2
                if panel_x < x+w/2:
                    m.box("grout",(panel_x,1.99,6.074),.011,3.64,.024)
        else:
            m.box(accent,(x,2.7,6.07),w,.18,.03)
    for x in [-half-.5,half+.5]:
        m.box(feature,(x,2.1,2.5),.32,4.2,7.45)
    for x in range(-half+3,half-2,3):
        if abs(x) < 4:
            continue
        m.box("soffit",(x,4.05,2.1),2.93,.21,8.2)
        for z in [.7,4.7]:
            if scheme not in ("pudong14", "tiantong"):
                m.box("lamp",(x,3.91,z),2.55,.045,.11)
    for x in [-25,-15,-6,6,15,25]:
        m.box("steel",(x,.14,3.7),.71,.28,.72)
        m.box("white",(x,1.97,3.7),.65,3.4,.70)
        m.box("burgundy" if scheme=="l2" else "alloy",(x,3.77,3.7),.74,.29,.77)
        for y in [1.15,2.1,3.08]:
            m.box("grout",(x,y,3.347),.65,.008,.01)
    if scheme in ("pudong14", "tiantong"):
        # Reference photos show lines of light along the length of the public platform.
        for mid in (-(half+3.4)/2, (half+3.4)/2):
            span = half-3.45
            m.box("white",(mid,3.90,2.56),span,.11,7.32)
            for z in (.22, 4.90):
                m.box("black",(mid,3.83,z),span,.09,.93 if scheme=="pudong14" else .44)
                m.box("lamp",(mid,3.772,z),span,.033,.64 if scheme=="pudong14" else .075)
            if scheme=="tiantong":
                for i in range(24):
                    m.box("black",(mid,3.80,1.1+i*.12),span,.095,.050)
            else:
                m.box("black",(mid,3.831,2.62),span,.078,.46)
                for j in range(math.ceil(span/3.0)):
                    vent_x = mid-span/2+1.0+j*3
                    if vent_x < mid+span/2:
                        m.box("alloy",(vent_x,3.782,2.62),.38,.040,.24)
    elif scheme == "l14":
        for x in range(-half+1,half,2):
            m.box("black",(x,3.61,6.07),.035,.65,.043)
            for i in range(8):
                px=x-1+i*.25
                m.beam("wood",(px,3.82,-.49),(px,4.41,5.99),.066,4)
    else:
        for i in range(int((2*half-.8)/.54)):
            x = -half+.5+i*.54
            if abs(x)>3.3:
                m.box("alloy",(x,3.85,2.2),.075,.12,7.68)
    # 24 visible treads. A separate low-angle physics ramp keeps traversal smooth.
    for i in range(24):
        z = 6.1 + (i+.5) / 3
        y = (i + 1) / 6
        m.box("stone",(0,y-.083,z),1.38,.166,.336)
        m.box("alloy",(0,y+.007,z-.152),1.38,.018,.035)
    for x in [-2.06,-.72,.72,2.06]:
        m.beam("steel",(x,.91,6.05),(x,4.91,14.12),.052,10)
        for i in range(8):
            z=6.1+i
            m.beam("alloy",(x,i*.5,z),(x,.91+i*.5,z),.036)
            m.face("glass",(x,i*.5+.12,z),(x,i*.5+.62,z),(x,(i+1)*.5+.62,z+1),(x,(i+1)*.5+.12,z+1))
    for x in [-15.54,15.54]:
        for z,d in [(18.35,8.7),(28.8,2.4)]:
            m.box(feature,(x,5.9,z),.24,3.8,d)
    if street_access:
        for x in (-8.68,8.68):
            m.box(feature,(x,5.95,30.10),13.64,3.9,.25)
        m.box(feature,(0,7.70,30.10),3.72,.40,.25)
    else:
        m.box(feature,(0,5.95,30.10),31,3.9,.25)
    for x,w in [(-8.8,13.4),(8.8,13.4)]:
        m.box(feature,(x,5.9,13.9),w,3.8,.20)
    # Distinct linear, stepped, or wave ceiling systems.
    if scheme == "l14":
        m.box("soffit",(0,8.02,22),31,.17,16)
        for bay in [-11,-4,4,11]:
            for i in range(28):
                x = bay+(i-13.5)*.225
                for j in range(12):
                    za, zb = 14+j*1.333, 14+(j+1)*1.333
                    def top(z):
                        return 7.53 - .39*math.sin((z-14)*.20)*math.cos((x-bay)*.36)
                    m.beam("wood",(x,top(za),za),(x,top(zb),zb),.047,4)
                    if i==6 or i==19:
                        m.beam("lamp",(x,top(za)-.051,za),(x,top(zb)-.051,zb),.036,4)
        for x in [-12.7,-7.8,7.8,12.7]:
            for z in [16.3,27.7]:
                m.box("white",(x,5.77,z),.69,3.55,.83)
                m.box("black",(x,7.54,z),.82,.35,.94)
    elif scheme == "yuyuan":
        for i in range(52):
            x = -15.4 + i * .6
            for j in range(20):
                za, zb = 14 + j * .8, 14 + (j+1)*.8
                def wave(z):
                    return 7.5 + .58*math.sin(x*.27 + z*.46)
                m.beam("warm" if (i//5)%3==0 else "white",(x,wave(za),za),(x,wave(zb),zb),.12,4)
                if i%4==0:
                    m.beam("lamp",(x,wave(za)-.12,za),(x,wave(zb)-.12,zb),.024,4)
    else:
        m.box("soffit",(0,7.95,22),31,.16,16)
        if scheme=="tiantong":
            for x in range(-14,15):
                m.box("black",(x,7.78,22),.24,.17,15.90)
                m.box("lamp",(x+.43,7.68,22),.085,.052,15.90)
        else:
            for z in range(15,30):
                m.box("alloy",(0,7.78,z),30.85,.17,.056)
            for x in range(-14,15,4):
                m.box("lamp",(x,7.68,22),.13,.07,14.8)
        if scheme == "nanjing":
            m.box("blue_stone",(0,7.19,29.85),29,.23,.13)
    # Turnstile row, station-help point, scanner, vending bank and platform furniture.
    for x in [-2.7,-1.35,0,1.35,2.7]:
        m.box("steel",(x,4.51,19.2),.37,1.02,1.02)
        m.box("black",(x,5.033,19.2),.38,.065,1.06)
        m.box("lamp",(x,5.072,19.53),.11,.016,.11)
        m.box(accent,(x,4.83,19.73),.26,.055,.023)
    for x in [-9.75,-8.9,-8.05]:
        m.box("alloy",(x,4.87,28.08),.70,1.74,.49)
        m.box("black",(x,5.17,27.82),.52,.49,.048)
        m.box("azure",(x,5.20,27.79),.38,.29,.025)
        m.box(accent,(x,4.75,27.81),.30,.08,.043)
    m.box("steel",(3.35,4.64,23.4),1.2,1.28,.73)
    m.box("black",(3.35,4.76,23.01),.79,.75,.05)
    m.box("black",(3.35,4.43,22.74),1.17,.12,.69)
    for x in [2.87,3.82]:
        m.box("steel",(x,5.6,23.35),.12,.73,.4)
    m.box("steel",(3.35,5.98,23.35),1.07,.12,.42)
    m.box("alloy",(8,4.52,27.6),3.2,1.04,1.40)
    m.box("glass",(8,5.70,26.92),3.12,1.29,.064)
    m.box("black",(8,5.03,26.88),3.47,.11,.56)
    for x in [-19,17]:
        for i in range(4):
            m.box("seat",(x+(i-1.5)*.48,.47,4.95),.43,.105,.49)
            m.box("seat",(x+(i-1.5)*.48,.74,5.2),.43,.44,.089)
        for dx in [-.72,.72]:
            m.box("steel",(x+dx,.24,4.95),.06,.48,.40)
        m.box("black",(x,2.85,3.1),2.3,.41,.13)
        m.box("azure",(x,2.85,3.026),2.08,.27,.022)
    for x in [-12.5,12.5]:
        m.box("steel",(x,7.19,29.88),1.58,.34,.11)
        for offset in range(-7,8):
            m.box("soffit",(x+offset*.084,7.2,29.812),.021,.28,.021)
        m.box("red",(x,4.71,29.90),.53,1.42,.21)
        m.box("white",(x,5.04,29.78),.26,.24,.02)
    return m

def rolling_stock(accent):
    m = Meshes(True)
    # One 20m unit has an open gangway, four passenger doors per flank and underfloor equipment.
    m.box("black",(0,-.15,0),19.8,.34,2.82)
    m.box("stone",(0,.003,0),19.8,.027,2.78)
    m.box("white",(0,2.56,0),19.65,.24,2.8)
    m.box("black",(0,2.72,0),10.6,.15,1.67)
    for x in [-7.5,-2.5,2.5,7.5]:
        for z in [-1.38,1.38]:
            m.box(accent,(x,.83,math.copysign(1.435,z)),3,.32,.025)
            # Cut through the shell at window level: distinct sill/window/header panels.
            m.box("white",(x,.53,z),3,1.06,.095)
            m.box("white",(x,2.16,z),3,.62,.095)
            for dx in [-1.35,1.35]:
                m.box("white",(x+dx,1.46,z),.30,.8,.095)
            m.box("glass",(x,1.46,z),2.40,.80,.055)
            for dx in [-1.06,-.53,0,.53,1.06]:
                m.box("seat",(x+dx,.46,z*.78),.505,.105,.48)
                m.box("seat",(x+dx,.75,z*.92),.505,.48,.115)
            m.beam("steel",(x-1.35,.03,z*.45),(x-1.35,2.39,z*.45),.026)
            for dx in [-.9,-.3,.3,.9]:
                m.beam("alloy",(x+dx,2.36,z*.53),(x+dx,2.03,z*.53),.021,6)
                m.beam("black",(x+dx-.082,2.03,z*.53),(x+dx+.082,2.03,z*.53),.031,6)
    for z in [-.82,.82]:
        m.beam("steel",(-9.88,2.37,z),(9.88,2.37,z),.028)
        m.box("lamp",(0,2.42,z*.65),19.64,.042,.08)
    for x in [-6.62,6.62]:
        m.box("track",(x,-.40,0),2.6,.37,1.97)
        for dx in [-.91,.91]:
            m.beam("alloy",(x+dx,-.43,-.88),(x+dx,-.43,.88),.11,10)
            for z in [-.83,.83]:
                m.beam("black",(x+dx,-.43,z-.067),(x+dx,-.43,z+.067),.34,20)
                m.beam("steel",(x+dx,-.43,z-.083),(x+dx,-.43,z+.083),.22,18)
    return m

def nose(accent):
    m = Meshes(True)
    sections = [(0,1.405,2.6),(.38,1.40,2.60),(.85,1.30,2.47),(1.14,1.13,2.31)]
    profiles = []
    for x, w, h in sections:
        profiles.append([(x,y,z) for y,z in [(-.25,-w*.88),(-.12,-w),(.77,-w),
                         (h*.79,-w),(h-.14,-w*.74),(h,w*-.47),(h,w*.47),
                         (h-.14,w*.74),(h*.79,w),(.77,w),(-.12,w),(-.25,w*.88)]])
    for a,b in zip(profiles,profiles[1:]):
        for j in range(len(a)):
            k = (j+1)%len(a)
            m.face(accent if j in [1,9] else ("black" if j in [2,8] else "white"),
                   a[j],b[j],b[k],a[k])
    m.face("black", *profiles[-1])
    m.box("black",(1.151,1.61,0),.042,1.20,1.92)
    m.box("glass",(1.181,1.72,0),.038,.74,1.77)
    m.box(accent,(1.171,.42,0),.048,.39,2.19)
    for z in [-.81,.81]:
        m.box("lamp",(1.2,.71,z),.058,.19,.28)
        m.box("red",(1.192,.48,z),.05,.09,.14)
    return m

def door(accent, screen=False):
    m = Meshes(True)
    m.box("steel" if screen else "white",(0,.33,0),.96,.65,.068)
    m.box("steel" if screen else "white",(0,2.05,0),.96,.32,.068)
    for x in [-.437,.437]:
        m.box("alloy",(x,1.29,0),.083,1.26,.072)
    m.box("glass",(0,1.31,0),.81,1.31,.043)
    m.box(accent,(0,.59,.042),.94,.087,.017)
    return m

def corridor():
    m = Meshes(True)
    m.box("stone",(0,-.09,0),4,.18,6.02)
    for side in [-1,1]:
        m.box("blue_stone",(side*2.08,1.65,0),.18,3.3,6.02)
        m.box("alloy",(side*1.99,.25,0),.055,.38,6.02)
    m.box("soffit",(0,3.45,0),4.3,.16,6.02)
    for i in range(18):
        x = -1.91 + i*.225
        for j in range(12):
            a,b = -3+j*.5,-2.5+j*.5
            h = lambda z: 3.04+.27*math.sin(x*1.58+z*math.tau/6)
            m.beam("azure" if i%5==0 else "white",(x,h(a),a),(x,h(b),b),.046,5)
        if i%7==0:
            m.box("lamp",(x,2.71,0),.057,.055,5.98)
    return m

def build(output, source_output=None):
    output = Path(output)
    output.mkdir(parents=True, exist_ok=True)
    parts = {}
    for key, accent, theme in [("lujiazui2","green","l2"),("lujiazui14","olive","l14"),
        ("nanjing2","green","nanjing"),("nanjing10","plum","nanjing"),("yuyuan14","olive","yuyuan"),
        ("yuyuan10","plum","yuyuan"),("pudong2","green","pudong"),("pudong1414","olive","pudong14"),
        ("tiantong10","plum","tiantong")]:
        street_access = key in {"lujiazui2", "lujiazui14", "nanjing2", "yuyuan14", "pudong2", "pudong1414", "tiantong10"}
        parts[key] = (station, (accent,theme,32 if key.endswith("10") else 82,street_access))
    for line, accent in [("2","green"),("14","olive"),("10","plum")]:
        parts.update({f"car{line}": (rolling_stock,(accent,)),f"nose{line}":(nose,(accent,)),
                      f"door{line}":(door,(accent,)),f"screen{line}":(door,(accent, True))})
    parts["transfer"] = (corridor, ())
    stats = {}
    source_dir = Path(source_output) if source_output else output
    source_dir.mkdir(parents=True, exist_ok=True)
    source = source_dir / "metro_public_spaces.blend"
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    staging = bpy.data.collections.new("Metro asset catalog")
    bpy.context.scene.collection.children.link(staging)
    for name,(factory,args) in parts.items():
        bpy.ops.object.select_all(action="DESELECT")
        old = set(bpy.data.objects)
        commit(name, factory(*args))
        objects = set(bpy.data.objects) - old
        for obj in objects:
            obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(output / f"{name}.glb"), use_selection=True,
                                  export_format="GLB", export_animations=False, export_cameras=False)
        stats[name] = sum(len(p.vertices)-2 for o in objects for p in o.data.polygons)
        # Retain named editable collections in the Blender file.
        group=bpy.data.collections.new(name)
        staging.children.link(group)
        group.instance_offset=Vector((0,0,0))
        for obj in objects:
            for collection in list(obj.users_collection):
                collection.objects.unlink(obj)
            group.objects.link(obj)
        group.hide_viewport = name != "lujiazui14"
        group.hide_render = name != "lujiazui14"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(source), compress=True)
    (output / "geometry.json").write_text(json.dumps(stats, indent=2)+"\n")
    print("METRO_ASSETS_WRITTEN", sum(stats.values()))

if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    if "--" in sys.argv:
        build(Path(sys.argv[sys.argv.index("--")+1]))
    else:
        build(root / "assets/models/metro", root / "assets/models/source_blend/metro")
