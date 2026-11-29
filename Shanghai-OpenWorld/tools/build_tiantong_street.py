#!/usr/bin/env python3
"""Bake the OSM block joining the Tiantong Road station to the existing city edge."""
from collections import defaultdict
import gzip
import hashlib
import json
from pathlib import Path
from xml.etree import ElementTree as ET

from shapely import make_valid
from shapely.geometry import LineString, Polygon, box
from shapely.ops import unary_union

from generate_map import DRIVE, WALK, metre, parts, stable_height, tags, triangles, xy

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "maps/source/tiantong.osm.gz"
CHUNK = ROOT / "maps/source/chunks/-8_-5.json"


def main():
    raw_osm = gzip.decompress(SOURCE.read_bytes())
    osm = ET.fromstring(raw_osm)
    old_bounds = json.loads((ROOT / "maps/city.json").read_text())["bounds"]
    section = box(-1944.0, old_bounds[1], old_bounds[0], -1024.0)
    nodes = {item.get("id"): metre(item.get("lon"), item.get("lat")) for item in osm.findall("node")}
    roads = defaultdict(list)
    data = {"buildings": [], "road": [], "trees": [], "lamps": []}
    for way in osm.findall("way"):
        ids = [ref.get("ref") for ref in way.findall("nd")]
        if len(ids) < 2 or any(node not in nodes for node in ids):
            continue
        points = [nodes[node] for node in ids]
        meta = tags(way)
        ident = way.get("id")
        if len(ids) > 3 and ids[0] == ids[-1] and meta.get("building", "no") != "no":
            if meta.get("location") == "underground":
                continue
            footprint = make_valid(Polygon(points)).intersection(section)
            historic = meta.get("heritage", "no") != "no"
            height, _ = stable_height(meta, ident, historic)
            style = int(ident) % 5 + (5 if historic else 0)
            for polygon in parts(footprint):
                if polygon.area < 7:
                    continue
                rings = [[xy(p) for p in list(ring.coords)[:-1]]
                         for ring in (polygon.exterior, *polygon.interiors)]
                data["buildings"].append([ident, round(height, 2), style, rings, triangles(polygon)])
        highway = meta.get("highway")
        if highway not in DRIVE and highway not in WALK:
            continue
        if meta.get("bridge", "no") != "no" or meta.get("tunnel", "no") != "no":
            continue
        if meta.get("covered") == "yes" or meta.get("location") == "underground":
            continue
        road = LineString(points)
        width = DRIVE.get(highway, WALK.get(highway))
        surface = road.buffer(width * .5).intersection(section).simplify(.14)
        if highway in DRIVE:
            rank = 3 if highway in ("primary", "trunk", "motorway") else (2 if width >= 6 else 1)
            roads[rank].append(surface)
            roads[0].append(road.buffer(width * .5 + 1.1).intersection(section).simplify(.22))
        else:
            roads[4].append(surface)
    used = Polygon()
    for rank in (3, 2, 1, 4, 0):
        union = unary_union(roads[rank])
        exposed = union.difference(used)
        if not exposed.is_empty:
            data["road"].append([rank, .044 if rank in (1, 2, 3) else .022, triangles(exposed)])
        used = used.union(union)
    data["land"] = triangles(section)
    data["ground"] = triangles(section.difference(used))
    data["osm_sha256"] = hashlib.sha256(raw_osm).hexdigest()
    CHUNK.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(f"{CHUNK.name}: {len(data['buildings'])} mapped footprints")


if __name__ == "__main__":
    main()
