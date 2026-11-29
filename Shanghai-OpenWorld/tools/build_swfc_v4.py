"""Export the rebuilt World Financial Center and the editable near mesh."""
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "tools"))
from blender_landmarks import save_landmark, wfc

for detail in ("near", "far"):
    save_landmark("swfc", detail, wfc, root / "assets/models/landmarks", root / "assets/models/source_blend")
