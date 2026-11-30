#!/usr/bin/env python3
"""Extract the public, directed Yan'an Road connections from the city OSM snapshot."""

import argparse
import json
from pathlib import Path
from xml.etree import ElementTree as ET

from generate_map import metre, xy


EASTBOUND = (
    "178583153", "479210212", "484295023", "484295022", "479210211", "484295019",
    "484295016", "484295017", "1123874576", "51296826",
)
WESTBOUND = (
    "1123874564", "1123874565", "436828153", "1123874559", "484295015", "484295014",
    "484295021", "484295020", "484295025", "484295024", "479208647", "479205310",
    "479205309", "178583150",
)
PORTALS = {
    "puxi_entry": ("1889249299", "178583153", "entry", "延安东路隧道 · 浦西入口", "Yan’an Tunnel · Puxi entrance"),
    "puxi_exit": ("1889249219", "178583150", "exit", "延安东路隧道 · 浦西出口", "Yan’an Tunnel · Puxi exit"),
    "pudong_exit": ("468712616", "51296826", "exit", "浦东出口 · 银城中路", "Pudong exit · Yincheng Middle Rd"),
    "pudong_entry": ("10277943037", "1123874564", "entry", "浦东入口 · 浦东大道荣成路匝道", "Pudong entrance · Pudong Ave via Rongcheng Rd"),
    "pudong_old_entry": ("476802674", "51296825", "closed", "银城中路旧入口 · 已关闭", "Former Yincheng Middle Rd entrance · Closed"),
}
REFERENCES = (
    "https://www.suog.cn/site/service_business_load/2",
    "https://sghexport.shobserver.com/html/baijiahao/2022/12/26/929785.html",
    "https://m.kankanews.com/detail/Z5wgj7bllQD",
)


def extract(source: Path) -> dict:
    root = ET.parse(source).getroot()
    nodes = {}
    ways = {}
    for node in root.findall("node"):
        nodes[node.attrib["id"]] = (float(node.attrib["lon"]), float(node.attrib["lat"]))
    for way in root.findall("way"):
        refs = [item.attrib["ref"] for item in way.findall("nd")]
        metadata = {item.attrib["k"]: item.attrib["v"] for item in way.findall("tag")}
        ways[way.attrib["id"]] = refs, metadata

    def record(node_id):
        wgs84 = nodes[node_id]
        return {"osm_node": node_id, "wgs84_lon_lat": list(wgs84), "local_xz": xy(metre(*wgs84))}

    def segments(way_ids):
        records = []
        last = None
        for way_id in way_ids:
            refs, metadata = ways[way_id]
            if metadata.get("oneway") != "yes" or (last is not None and refs[0] != last):
                raise ValueError(f"{way_id} does not continue in the legal direction")
            last = refs[-1]
            records.append({
                "osm_way": way_id,
                "name": metadata.get("name", ""),
                "covered": metadata.get("tunnel") == "yes" or metadata.get("covered") == "yes",
                "lanes": int(metadata["lanes"]),
                "points": [record(ref) for ref in refs],
            })
        return records

    anchors = []
    for key, (node_id, way_id, role, zh, en) in PORTALS.items():
        if node_id not in ways[way_id][0]:
            raise ValueError(f"{node_id} is not on {way_id}")
        anchors.append({"id": key, "osm_way": way_id, "role": role, "zh": zh, "en": en, **record(node_id)})
    return {"schema": 1, "license": "ODbL-1.0", "source": "maps/source/shanghai.osm",
            "coordinate_system": "WGS84 lon/lat and build_map local east/south metres",
            "routing_authorization": "reference_only", "references": list(REFERENCES),
            "route_points": anchors, "routes": {"eastbound": segments(EASTBOUND), "westbound": segments(WESTBOUND)}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("osm_snapshot", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    result = extract(args.osm_snapshot)
    args.output.write_text(json.dumps(result, ensure_ascii=False, separators=(",", ":"))+"\n", encoding="utf-8")
    print(f"Yan'an Road: {len(result['route_points'])} reference map points; "
          f"{len(EASTBOUND)} eastbound, {len(WESTBOUND)} westbound directed OSM ways")


if __name__ == "__main__":
    main()
