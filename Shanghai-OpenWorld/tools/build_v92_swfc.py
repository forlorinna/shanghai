#!/usr/bin/env python3
"""Export the refit SWFC using Blender MCP or the headless editor."""
from pathlib import Path
import sys

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
from blender_landmarks import save_landmark, wfc

ROOT = TOOLS.parent

def build(destination=ROOT / "assets/models", reset_scene=True):
    for lod in ("near","far"):
        save_landmark("swfc",lod,wfc,destination/"landmarks",destination/"source_blend",reset_scene=reset_scene)

if __name__ == "__main__":
    build()
