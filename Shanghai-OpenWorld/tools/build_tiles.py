#!/usr/bin/env python3
"""Build the Reality overlay tiles; Performance World assets stay as supplied."""
import argparse
import os
from pathlib import Path
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[1]
cli=argparse.ArgumentParser(description=__doc__)
cli.add_argument("--generate-models",action="store_true")
args=cli.parse_args()

def run(*command):
    subprocess.run(command,cwd=ROOT,check=True)

run(sys.executable,"tools/process_geodata.py")
if args.generate_models:
    run("blender","-b","-t","3","--python-exit-code","1","--python","tools/build_reality_architecture.py")
    gltf=ROOT/"scratch/reality/downloads/jacaranda_tree/jacaranda_tree.gltf"
    packer=ROOT/"tools/local/meshoptimizer/gltfpack"
    for filename,ratio in (("reality_tree.glb","0.0052"),("reality_tree_far.glb","0.0011")):
        run(str(packer),"-i",str(gltf),"-o",str(ROOT/"assets/models/vegetation"/filename),"-noq","-si",ratio,"-sa","-km")
run("tools/godot.sh","--headless","--editor","--import","--quit")
display=() if os.environ.get("DISPLAY") else ("xvfb-run","-a")
run(*display,"tools/godot.sh","--rendering-method","gl_compatibility","--audio-driver","Dummy",
    "--resolution","640x360","--script","tools/bake_map.gd","--","--reality")
