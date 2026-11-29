"""Assemble the CC0 Poly Haven rectangular airduct kit in metre scale."""
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parents[1]
asset = 'modular_airduct_rectangular_01'
source = ROOT / f'scratch/v07/{asset}/{asset}.gltf'
target = ROOT / 'assets/scenery/roof'
target.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
layout = {
    'tripple_01': (0, 0, .28),
    'single_01': (0, -1.8, .28),
    'vent_02': (0, -2.41, .28),
    'corner_02': (0, .79, .28),
    'brace_01': (0, -1.2, .06),
}
items = []
for ob in list(bpy.context.scene.objects):
    key = ob.name.removeprefix(asset+'_')
    if ob.type != 'MESH' or key not in layout:
        bpy.data.objects.remove(ob, do_unlink=True)
        continue
    ob.parent = None
    ob.location = layout[key]
    edit = ob.modifiers.new('Mobile geometry', 'DECIMATE')
    edit.ratio = .29
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=edit.name)
    items.append(ob)
assert len(items) == len(layout), [o.name for o in items]
bpy.ops.object.select_all(action='DESELECT')
for ob in items:
    ob.select_set(True)
bpy.context.view_layer.objects.active = items[0]
bpy.ops.object.join()
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.context.object.name = 'RectangularAirDuct'
bpy.ops.export_scene.gltf(filepath=str(target/'air_duct.glb'), export_format='GLB')
