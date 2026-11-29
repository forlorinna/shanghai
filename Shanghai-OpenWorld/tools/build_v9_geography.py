#!/usr/bin/env python3
"""Generate V9's station graph and bridge control points from the archived OSM snapshot."""
import hashlib
import json
from pathlib import Path
from xml.etree import ElementTree as ET

from generate_map import metre, xy, ORIGIN, LON_M, LAT_M

ROOT = Path(__file__).resolve().parents[1]
OSM = ROOT / "maps/source/shanghai.osm"
STATIONS = {
    "nanjing": ("南京东路", "East Nanjing Road", "638736464"),
    "lujiazui": ("陆家嘴", "Lujiazui", "2703743735"),
    "pudong": ("浦东南路 · 2号线", "South Pudong Road · Line 2", "3080482634"),
    "pudong14": ("浦东南路 · 14号线", "South Pudong Road · Line 14", None),
    "tiantong": ("天潼路", "Tiantong Road", None),
    "yuyuan": ("豫园", "Yuyuan Garden", "882614353"),
}
ROUTES = {
    "2": ("5611326", ["3800385619", "3800385651", "3800385615"], ["nanjing", "lujiazui", "pudong"]),
    "10": ("7452116", ["5019791738", "5019791727", "5019791723"], ["tiantong", "nanjing", "yuyuan"]),
    "14": ("10557251", ["9381941588", "6898405748", "7116961652"], ["yuyuan", "lujiazui", "pudong14"]),
}


def tags(element):
    return {tag.attrib["k"]: tag.attrib["v"] for tag in element.findall("tag")}


def main():
    raw = OSM.read_bytes()
    osm = ET.fromstring(raw)
    nodes = {n.attrib["id"]: n for n in osm.findall("node")}
    ways = {w.attrib["id"]: w for w in osm.findall("way")}
    relations = {r.attrib["id"]: r for r in osm.findall("relation")}
    city = json.loads((ROOT / "maps/city.json").read_text())

    def lonlat(node_id):
        node = nodes[node_id]
        return [float(node.attrib[key]) for key in ("lon", "lat")]

    def coordinates(node_id):
        return xy(metre(*lonlat(node_id)))

    stations = {}
    for key, (zh, en, node_id) in STATIONS.items():
        station = {"id": f"metro:{key}", "zh": zh, "en": en, "exit": None, "lines": [],
                   "surface_boundary": node_id is None}
        if node_id:
            node_tags = tags(nodes[node_id])
            assert node_tags.get("railway") == "subway_entrance"
            point = coordinates(node_id)
            west, north, east, south = city["bounds"]
            assert west < point[0] < east and north < point[1] < south
            station["exit"] = {"id": f"osm:node:{node_id}", "ref": node_tags["ref"],
                               "local_xz": point, "wgs84": lonlat(node_id)}
        stations[key] = station

    routes = {}
    for number, (relation_id, stops, keys) in ROUTES.items():
        relation = relations[relation_id]
        stop_ids = [m.attrib["ref"] for m in relation.findall("member")
                    if m.attrib["type"] == "node" and m.attrib["role"].startswith("stop")]
        index = stop_ids.index(stops[0])
        assert stop_ids[index:index + len(stops)] == stops, (number, stops)
        routes[number] = keys
        for key, node_id in zip(keys, stops):
            stations[key]["lines"].append(number)
            stations[key].setdefault("line_stops", {})[number] = {
                "id": f"osm:node:{node_id}", "local_xz": coordinates(node_id)}
    bridge_ids = ("27498117", "144960887", "144968539")
    bridge_ways = []
    for way_id in bridge_ids:
        way = ways[way_id]
        ids = [nd.attrib["ref"] for nd in way.findall("nd")]
        bridge_ways.append({"id": f"osm:way:{way_id}", "node_ids": ids, "name": tags(way)["name"],
                            "wgs84": [lonlat(i) for i in ids], "local_xz": [coordinates(i) for i in ids]})
    assert bridge_ways[0]["local_xz"] == city["bridge"]
    for end, way in zip(bridge_ways[0]["node_ids"], bridge_ways[1:]):
        assert end in way["node_ids"], (end, way)
    result = {
        "schema": 1, "osm_sha256": hashlib.sha256(raw).hexdigest(),
        "attribution": "© OpenStreetMap contributors, ODbL 1.0",
        "crs": {"datum": "WGS84", "projection": "existing local equirectangular approximation",
                "origin_lonlat": ORIGIN, "x_m_per_degree": LON_M, "negative_z_m_per_degree": LAT_M,
                "survey_residual_m": None, "height_datum": "game ground plane; no independent survey"},
        "routes": routes, "stations": stations, "bridge_ways": bridge_ways,
        "extra_exits": {"lujiazui14": {"id": "osm:node:13463724558", "ref": "7",
                                       "local_xz": coordinates("13463724558"),
                                       "wgs84": lonlat("13463724558")}},
        "line_scope": {"12": "passenger reference only; outside playable network at Tiantong Road",
                       "pudong": "Former Dongchang Road on Line 2; separate Line 14 station carries the same name. No in-station transfer in V9."},
    }
    (ROOT / "maps/transport_v9.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    print(f"{len(stations)} stations, {sum(s['exit'] is not None for s in stations.values())} exit points, {len(routes)} lines")


if __name__ == "__main__":
    main()
