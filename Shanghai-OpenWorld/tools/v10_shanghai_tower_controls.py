#!/usr/bin/env python3
"""Extract projected section control traces from the project's ODbL snapshot."""
import json
import math
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
ORIGIN = (121.498, 31.236)
ANCHOR = (312.62, 49.97)
LONGITUDE_SCALE = 111319 * math.cos(math.radians(ORIGIN[1]))
LATITUDE_SCALE = 111312
SECTIONS = ("165792123", "1573412415", "1573412414", "1573438273",
            "1573412413", "1573437671", "1573412412", "1573432465", "1573412411")
ROOF = ("1573423824", "1573423825", "1573423826")
PODIUM = ("967281057", "967281058")


def main():
    root = ElementTree.parse(ROOT/"maps/source/shanghai.osm").getroot()
    nodes = {n.get("id"): (float(n.get("lon")), float(n.get("lat"))) for n in root.iter("node")}
    ways = {way.get("id"): way for way in root.iter("way")}
    def record(identifier):
        way = ways[identifier]
        tags = {tag.get("k"): tag.get("v") for tag in way.iter("tag")}
        rings = [nodes[node.get("ref")] for node in way.iter("nd")]
        assert rings[-1] == rings[0], identifier
        metres = [[round((lon-ORIGIN[0])*LONGITUDE_SCALE-ANCHOR[0], 3),
                   round((ORIGIN[1]-lat)*LATITUDE_SCALE-ANCHOR[1], 3)]
                  for lon, lat in rings[:-1]]
        return {"osm_way":identifier, "mapped_top_m":float(tags["height"]) if "height" in tags else None,
                "mapped_base_m":float(tags.get("min_height", 0)), "local_xz_m":metres}
    data = {"source":"maps/source/shanghai.osm","license":"ODbL 1.0","tower_game_xz_m":ANCHOR,
            "sections":[record(w) for w in SECTIONS], "roof":[record(w) for w in ROOF],
            "podium":[record(w) for w in PODIUM],
            "reference":{"height_m":632,"total_twist_deg":120,"outer_panels_per_typical_floor":144}}
    destination = ROOT/"assets/source_dossiers/A003-shanghai-tower/controls.json"
    destination.write_text(json.dumps(data, ensure_ascii=False, indent=2)+"\n")


if __name__ == "__main__":
    main()
