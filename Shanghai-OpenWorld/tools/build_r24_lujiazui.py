#!/usr/bin/env python3
"""Derive the separated Lujiazui road and pedestrian layers from OSM."""
import argparse
import hashlib
import json
from pathlib import Path
from xml.etree import ElementTree as ET

from shapely.geometry import LineString, Point, Polygon, box, mapping

from generate_map import DRIVE, LAT_M, LON_M, ORIGIN, WALK, metre, tags, xy

ROOT = Path(__file__).resolve().parents[1]
RING_NAME = "陆家嘴环岛"
ELEVATED_RING = "48876367"
ROAD_NAMES = {"陆家嘴环岛", "陆家嘴环路", "世纪大道", "陆家嘴西路",
              "陆家嘴东路", "银城中路", "花园石桥路", "丰和路"}
DISTRICT = (121.4930, 31.2354, 121.5035, 31.24255)
PUBLIC_REFS = {
    "current_walkways": "https://www.shanghai.gov.cn/nw15343/20250106/5664fd06ca3d41f791e4dc09fb5644e8.html",
    "future_cloudway": "https://www.shanghai.gov.cn/nw4411/20260708/d46d05a90bc448639e745477e528d355.html",
    "named_ring_road_history": "https://gaj.sh.gov.cn/shga/wzXxfbGj/detail?pa=d1ffe296054c3558f89cd8d0bb43e938",
    "roundabout_northwest_2023": "https://commons.wikimedia.org/wiki/File:Lujiazui_Roundabout_eastward_view_20231209153318.jpg",
    "roundabout_southeast_2025": "https://commons.wikimedia.org/wiki/File:Lujiazui_Roundabout_and_Oriental_Pearl_Tower_20251126.jpg",
}


def read_osm(path):
    raw = path.read_bytes()
    osm = ET.fromstring(raw)
    nodes = {node.get("id"): (float(node.get("lon")), float(node.get("lat"))) for node in osm.findall("node")}
    ways = {}
    for way in osm.findall("way"):
        refs = [node.get("ref") for node in way.findall("nd")]
        if len(refs) > 1 and all(ref in nodes for ref in refs):
            ways[way.get("id")] = (refs, tags(way))
    return osm, nodes, ways, hashlib.sha256(raw).hexdigest()


def ring_cycle(ways):
    arcs = {way_id: (refs, attributes) for way_id, (refs, attributes) in ways.items()
            if attributes.get("name") == RING_NAME and attributes.get("junction") == "roundabout"}
    assert arcs
    assert all(a.get("oneway") == "yes" and a.get("lanes") == "3"
               and a.get("bridge", "no") == "no" for _, a in arcs.values())
    starts = {refs[0]: way_id for way_id, (refs, _) in arcs.items()}
    assert len(starts) == len(arcs)
    first = min(arcs)
    ordered = []
    way_id = first
    while way_id not in ordered:
        ordered.append(way_id)
        way_id = starts[arcs[way_id][0][-1]]
    assert way_id == first and len(ordered) == len(arcs)
    return ordered


def project(nodes, refs):
    return [xy(metre(*nodes[ref])) for ref in refs]


def main():
    arg = argparse.ArgumentParser(description=__doc__)
    arg.add_argument("--osm", type=Path, default=ROOT / "maps/source/shanghai.osm")
    arg.add_argument("--comparison", type=Path, required=True,
                     help="fresh district response from the OpenStreetMap map API")
    arg.add_argument("--city", type=Path, default=ROOT / "maps/city.json")
    arg.add_argument("--gis", type=Path, default=ROOT / "maps/lujiazui_r24.geojson")
    args = arg.parse_args()
    osm, nodes, ways, sha = read_osm(args.osm)
    _, latest_nodes, latest, latest_sha = read_osm(args.comparison)
    cycle = ring_cycle(ways)
    assert cycle == ring_cycle(latest)
    for ident in [*cycle, ELEVATED_RING]:
        assert ways[ident] == latest[ident]
        assert [nodes[node] for node in ways[ident][0]] == [latest_nodes[node] for node in latest[ident][0]]
    assert ways[ELEVATED_RING][1]["highway"] == "footway" and ways[ELEVATED_RING][1]["bridge"] == "yes"
    city = json.loads(args.city.read_text())
    assert city["osm_sha256"] == sha
    incoming = {row[0]: row for row in city["roads"] if row[0] in cycle}
    roads = [row for row in city["roads"] if row[0] not in cycle]
    for way_id in cycle:
        refs, attributes = ways[way_id]
        coords = project(nodes, refs)
        width = DRIVE[attributes["highway"]]
        if way_id in incoming:
            assert incoming[way_id][:5] == [way_id, width, 1, coords, attributes["highway"]]
        roads.append([way_id, width, 1, coords, attributes["highway"],
                      {"junction": "roundabout", "lanes": 3}])
    city["roads"] = roads
    city["stats"]["roads"] = len(roads)
    pois = [
        ["lz_roundabout", "陆家嘴环岛（地面车行）", "Lujiazui Roundabout · Road",
         project(nodes, ways[cycle[0]][0])[0]],
        ["lz_mingzhu_ring", "明珠环（步行天桥）", "Pearl Ring · Footbridge",
         project(nodes, ways["166125936"][0])[-1]],
    ]
    city["landmarks"] = [row for row in city["landmarks"] if row[0] not in {poi[0] for poi in pois}] + pois
    city["lujiazui_road_revision"] = {"id": "lujiazui-r24", "ground_ring": cycle, "footbridge_osm_way": ELEVATED_RING}
    args.city.write_text(json.dumps(city, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

    features = []
    bounds = box(*DISTRICT)
    for ident, (refs, attributes) in ways.items():
        line = LineString([nodes[ref] for ref in refs])
        if not line.intersects(bounds):
            continue
        road = attributes.get("highway", "")
        elevated = attributes.get("bridge", "no") != "no"
        below = attributes.get("tunnel", "no") != "no" or attributes.get("location") == "underground"
        props = {"id": f"osm:way:{ident}", "name": attributes.get("name"),
                 "osm_highway": road or None, "layer": attributes.get("layer", "0"),
                 "lanes": attributes.get("lanes"), "oneway": attributes.get("oneway"),
                 "surface": attributes.get("surface"),
                 "geometry_basis": "OSM WGS84; no independent survey"}
        if ident in cycle or props["name"] in ROAD_NAMES and road in DRIVE and not below:
            layer = "ramp" if elevated or road.endswith("_link") else "road_centerline"
            features.append(_feature(line, layer, props))
            if not elevated:
                width = DRIVE[road]
                polygon = LineString([metre(*p) for p in line.coords]).buffer(width * .5)
                features.append(_feature(_unproject_polygon(polygon), "lane_polygon",
                                         dict(props, width_m=width, width_basis="game estimate; OSM bare centerline")))
        elif road in WALK and not below:
            features.append(_feature(line, "overpass" if elevated else "sidewalk", props))
        elif attributes.get("building") not in (None, "no") and line.is_ring and not below:
            features.append(_feature(Polygon(line), "building_footprint", props))
    for node in osm.findall("node"):
        tag = tags(node)
        p = Point(nodes[node.get("id")])
        if tag.get("highway") == "crossing" and bounds.covers(p):
            features.append(_feature(p, "crossing", {"id": f'osm:node:{node.get("id")}',
                                                     "control": tag.get("crossing")}))
    for label, zh, en, (x, z) in pois:
        p = Point(ORIGIN[0] + x / LON_M, ORIGIN[1] - z / LAT_M)
        features.append(_feature(p, "poi", {"id": label, "name": zh, "name_en": en}))
    geo = {"type": "FeatureCollection", "attribution": "© OpenStreetMap contributors, ODbL 1.0",
           "metadata": {"game_crs": {"origin_lonlat": ORIGIN, "x_m_per_degree": LON_M,
                                     "negative_z_m_per_degree": LAT_M},
                        "comparison_sha256": latest_sha, "game_source_sha256": sha,
                        "latest_bbox": "121.4930,31.23830,121.50005,31.24255",
                        "sources": PUBLIC_REFS, "ring_cycle_osm_way_ids": cycle,
                        "geometry_quality": "OSM agreement is not an independent survey",
                        "future_cloudway_included": False}, "features": features}
    args.gis.write_text(json.dumps(geo, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(f"{len(cycle)} connected ground arcs; {ELEVATED_RING} elevated pedestrian way; {len(features)} GIS features")


def _unproject_polygon(poly):
    def coords(ring):
        return [(ORIGIN[0] + x / LON_M, ORIGIN[1] - z / LAT_M) for x, z in ring.coords]
    return Polygon(coords(poly.exterior), [coords(ring) for ring in poly.interiors])


def _feature(geom, layer, props):
    return {"type": "Feature", "geometry": mapping(geom), "properties": dict(props, map_layer=layer)}


if __name__ == "__main__":
    main()
