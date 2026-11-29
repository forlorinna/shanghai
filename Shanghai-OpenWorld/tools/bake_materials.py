"""Blender CLI: blender -b authoring.blend -P tools/bake_materials.py -- Output.png [1024]."""
import sys
from pathlib import Path
import bpy

args = sys.argv[sys.argv.index("--")+1:]
path = Path(args[0]).resolve()
size = int(args[1]) if len(args) == 2 else 1024
active = bpy.context.view_layer.objects.active
if not active or active.type != "MESH" or not active.data.uv_layers.active:
    raise ValueError("Select an active mesh with an unwrapped UV map")
image = bpy.data.images.new("Baked albedo",width=size,height=size)
for material in active.data.materials:
    material.use_nodes=True
    nodes=material.node_tree.nodes
    target=nodes.new("ShaderNodeTexImage")
    target.image=image
    nodes.active=target
bpy.context.scene.render.engine="CYCLES"
bpy.ops.object.select_all(action="DESELECT")
active.select_set(True)
bpy.ops.object.bake(type="DIFFUSE",pass_filter={"COLOR"},margin=8)
image.filepath_raw=str(path)
image.file_format="PNG"
image.save()
