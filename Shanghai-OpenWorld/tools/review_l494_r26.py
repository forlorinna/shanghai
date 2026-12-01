"""Render surface continuity checks on the editable L494 Blender master."""
import argparse
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from review_l494_exterior import capture, setup
from review_l494_studio import render as render_studio


VIEW = {
    "front": ((8, 0, 1.04), (0, 0, 1.04), 3.26),
    "rear": ((-8, 0, 1.04), (0, 0, 1.04), 3.26),
    "side": ((0, 8, .88), (0, 0, .88), 5.55),
    "front45": ((6.7, 6.7, 2.35), (0, 0, .86), 5.62),
    "rear45": ((-6.7, 6.7, 2.35), (0, 0, .86), 5.62),
}


def reflection_checks(scene, camera, output):
    body = bpy.data.materials.get("Body")
    if body is None:
        raise RuntimeError("Open the L494 source blend")
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 14
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 850
    scene.render.resolution_y = 540
    scene.view_settings.view_transform = "AgX"
    mirror = body.node_tree.nodes.get("Principled BSDF")
    mirror.inputs["Base Color"].default_value = (.82, .82, .82, 1)
    mirror.inputs["Metallic"].default_value = 1
    mirror.inputs["Roughness"].default_value = .013
    mirror.inputs["Coat Weight"].default_value = 0

    world = bpy.data.worlds.new("Parallel reflection stripes")
    world.use_nodes = True
    scene.world = world
    nodes = world.node_tree.nodes
    links = world.node_tree.links
    incoming = nodes.new("ShaderNodeNewGeometry")
    stripe = nodes.new("ShaderNodeTexWave")
    stripe.wave_type = "BANDS"
    stripe.bands_direction = "Z"
    stripe.wave_profile = "TRI"
    stripe.inputs["Scale"].default_value = 1.15
    stripe.inputs["Distortion"].default_value = 0
    threshold = nodes.new("ShaderNodeMath")
    threshold.operation = "GREATER_THAN"
    threshold.inputs[1].default_value = .49
    light = nodes.get("Background")
    light.inputs["Strength"].default_value = 1.2
    links.new(incoming.outputs["Incoming"], stripe.inputs["Vector"])
    links.new(stripe.outputs["Fac"], threshold.inputs[0])
    links.new(threshold.outputs[0], light.inputs["Color"])
    for name in ("front45", "rear45", "side"):
        capture(scene, camera, output / f"zebra-{name}.png", *VIEW[name])


def inspection(output, hdri, reflections_only=False):
    output.mkdir(parents=True, exist_ok=True)
    source = bpy.data.filepath
    if reflections_only:
        scene, camera = setup()
        reflection_checks(scene,camera,output)
        bpy.ops.wm.open_mainfile(filepath=source)
        render_studio(hdri,output,["front-three-quarter", "rear-three-quarter"])
        return
    scene, camera = setup()
    scene.render.resolution_x = 870
    scene.render.resolution_y = 540
    for name, pose in VIEW.items():
        capture(scene, camera, output / f"model-{name}.png", *pose)
    scene.display.shading.light = "MATCAP"
    scene.display.shading.studio_light = "clay_brown.exr"
    for name in ("front45", "rear45"):
        capture(scene, camera, output / f"matcap-{name}.png", *VIEW[name])

    surfaces = ("roof", "bonnet", "wing", "door skin", "quarter", "stamping", "apron")
    for item in bpy.data.objects:
        if item.type == "MESH" and any(part in item.name.lower() for part in surfaces):
            for modifier in item.modifiers:
                if modifier.type == "SUBSURF":
                    modifier.render_levels = 0
            wire = item.modifiers.new("Overlay of control mesh edges", "WIREFRAME")
            wire.thickness = .0016
            wire.use_replace = False
        elif item.type in {"MESH", "CURVE"}:
            item.hide_render = True
    for name in ("front45", "rear45", "side"):
        capture(scene, camera, output / f"topology-{name}.png", *VIEW[name])

    bpy.ops.wm.open_mainfile(filepath=source)
    scene, camera = setup()
    reflection_checks(scene,camera,output)

    bpy.ops.wm.open_mainfile(filepath=source)
    render_studio(hdri, output, ["front-three-quarter", "rear-three-quarter"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("hdri", type=Path)
    parser.add_argument("--reflections-only", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    inspection(args.output, args.hdri, args.reflections_only)
