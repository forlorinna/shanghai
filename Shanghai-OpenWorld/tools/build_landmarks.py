"""Blender CLI: blender -b -t 4 --python tools/build_landmarks.py [-- pearl swfc]."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from blender_landmarks import LANDMARKS, save_landmark

selected = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
assets = ROOT / "assets/models"
for name, model in LANDMARKS:
    if not selected or name in selected:
        for detail in ("near", "far"):
            save_landmark(name, detail, model, assets / "landmarks", assets / "source_blend")
