"""Read the four mapped Jin Mao low structures and the adjacent podium outline."""
import hashlib
import json
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OSM = ROOT/"maps/source/shanghai.osm"
ANCHOR = (323.18, -139.35)
IDS = ("167061956", "167061957", "167061961", "524263611", "167061959")


def main():
    raw = OSM.read_bytes()
    root = ET.fromstring(raw)
    nodes = {node.get("id"): (float(node.get("lon")),float(node.get("lat"))) for node in root.findall("node")}
    features = {}
    for way in root.iterfind("way"):
        key = way.get("id")
        if key not in IDS:
            continue
        tags = {tag.get("k"):tag.get("v") for tag in way.findall("tag")}
        local = []
        for node in way.findall("nd")[:-1]:
            lon,lat = nodes[node.get("ref")]
            local.append([round((lon-121.498)*95182.04251122638-ANCHOR[0],3),
                          round((31.236-lat)*111312-ANCHOR[1],3)])
        features[key] = {"outline_m":local, "min_height_m":float(tags.get("min_height","0")),
                         "height_tag_m":float(tags["height"]) if "height" in tags else None,
                         "levels":tags.get("building:levels")}
    assert set(features) == set(IDS)
    reference = {"source":"OpenStreetMap contributors, ODbL 1.0","snapshot_sha256":hashlib.sha256(raw).hexdigest(),
                 "anchor_world_xz":ANCHOR,"features":features,
                 "notes":"Four mapped raised volumes have 8 m and 10 m tags. Their finishes and supports are inferred. The western 5 mapped levels do not establish a metre height; SOM describes a 6-storey podium across the project. The western outline is reference only pending separate visual replacement."}
    target = ROOT/"assets/source_dossiers/A001-jinmao/lower-site-controls.json"
    target.write_text(json.dumps(reference,ensure_ascii=False,indent=2)+"\n")


if __name__ == "__main__":
    main()
