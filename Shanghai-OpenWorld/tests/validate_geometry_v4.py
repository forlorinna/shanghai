"""Compare the serialized V3 and V4 road triangles in the two benchmark districts."""

from argparse import ArgumentParser
import json
from pathlib import Path
from zipfile import ZipFile

from shapely.geometry import Polygon
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parents[1]
AUDIT_TILES = ("1_-1", "1_0", "2_-1", "-5_-2", "-5_-3")

def faces(data):
    return [Polygon([tuple(data[j:j+2]) for j in (index,index+2,index+4)])
            for index in range(0,len(data),6)]

def ground_roads(chunk):
    return [triangle for rank, y, path in chunk["road"] if y < 1
            for triangle in faces(path)]

def excess_area(triangles):
    return sum(face.area for face in triangles)-unary_union(triangles).area

def main():
    args = ArgumentParser()
    args.add_argument("--baseline",type=Path,default=ROOT/"builds/reality-v3/Shanghai-Reality-V3.0-source.zip")
    baseline = args.parse_args().baseline
    with ZipFile(baseline) as old:
        for tile in AUDIT_TILES:
            rel = f"maps/source/chunks/{tile}.json"
            before = json.loads(old.read("Shanghai-Reality-V3.0/"+rel))
            after = json.loads((ROOT/rel).read_text())
            old_faces, new_faces = ground_roads(before), ground_roads(after)
            old_overlap, new_overlap = map(excess_area,(old_faces,new_faces))
            terrain_overlap = unary_union(new_faces).intersection(unary_union(faces(after["ground"]))).area
            # Metre-coordinate rounding can leave slim edge fragments.
            assert new_overlap < 2.5 and new_overlap < old_overlap * .001 and terrain_overlap < 2.5, (tile,new_overlap,terrain_overlap)
            print(f"PASS {tile}: duplicate road coverage {old_overlap:.3f} -> {new_overlap:.3f} m²;"
                  f" road/land overlap {terrain_overlap:.3f} m²")

if __name__ == "__main__":
    main()
