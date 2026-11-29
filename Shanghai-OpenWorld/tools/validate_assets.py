#!/usr/bin/env python3
"""Validate the GLB export and summarize editable models and visible LOD geometry."""
import argparse
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[1]

def inspect(path):
    payload = path.read_bytes()
    magic, version, length, json_size, chunk_type = struct.unpack_from("<4sIIII", payload)
    if (magic, version, length, chunk_type) != (b"glTF", 2, len(payload), 0x4E4F534A):
        raise ValueError(f"{path}: invalid GLB container")
    doc = json.loads(payload[20:20 + json_size])
    tris = verts = 0
    bounds_min = [float("inf")] * 3
    bounds_max = [float("-inf")] * 3
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            assert primitive.get("mode", 4) == 4, path
            attributes = primitive["attributes"]
            assert {"POSITION","NORMAL","TEXCOORD_0"} <= attributes.keys(), path
            position = doc["accessors"][attributes["POSITION"]]
            count = doc["accessors"][primitive["indices"]]["count"] if "indices" in primitive else position["count"]
            assert count % 3 == 0 and count > 0, path
            tris += count // 3
            verts += position["count"]
            for axis in range(3):
                bounds_min[axis] = min(bounds_min[axis], position["min"][axis])
                bounds_max[axis] = max(bounds_max[axis], position["max"][axis])
    name, lod = ("reality_tree","near") if path.stem == "reality_tree" else path.stem.rsplit("_",1)
    return {"object": name, "lod": lod,
            "path":str(path.relative_to(ROOT)), "triangles":tris, "vertices":verts,
            "bounds_min":bounds_min, "bounds_max":bounds_max, "bytes":len(payload)}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    data = [inspect(path) for path in sorted((ROOT / "assets/models").glob("*/*.glb"))]
    by_name = {}
    for row in data:
        key = row["object"]
        by_name.setdefault(key, {})[row["lod"]] = row
        assert (ROOT / "assets/models/source_blend" / f"{key}.blend").stat().st_size > 1000
    for name, models in by_name.items():
        assert {"near","far"} == models.keys(), name
        assert models["near"]["triangles"] >= models["far"]["triangles"], name
    for name, height in {"pearl":468.0,"shanghai":632.0,"jinmao":420.5,"swfc":492.165}.items():
        bounds = by_name[name]["near"]["bounds_max"]
        assert abs(bounds[1] - height) < 5.0, (name,bounds)
    if args.report:
        args.report.parent.mkdir(parents=True,exist_ok=True)
        args.report.write_text(json.dumps(data,indent=2)+"\n")
    for name, models in by_name.items():
        print(f"{name}: {models['near']['triangles']:,} / {models['far']['triangles']:,} triangles")
    print(f"Validated {len(data)} GLBs and {len(by_name)} editable Blender files")

if __name__ == "__main__":
    main()
