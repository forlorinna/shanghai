"""Export the V5 CLR-scale skyscraper meshes and editable Blender source."""
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "tools"))
from blender_landmarks import PALETTE, save_landmark
from skyline_v5_geometry import jin_mao, shanghai_tower

PALETTE.update({"TowerSkin": ("728994", 0.0, .24), "TowerBelt": ("89969a", .44, .48),
                "JinMaoTrim": ("a4a8a0", .48, .53)})

for key, model in (("jinmao", jin_mao), ("shanghai", shanghai_tower)):
    for lod in ("near", "far"):
        save_landmark(key, lod, model, root/"assets/models/landmarks", root/"assets/models/source_blend")
