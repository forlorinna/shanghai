"""Export locally projected OSM controls for the Huangpu memorial landscape."""
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/source_dossiers/BH01-huangpu-memorial/site-controls.json"


def centroid(closed):
    pairs = list(zip(closed, closed[1:]))
    terms = [a[0] * b[1] - b[0] * a[1] for a, b in pairs]
    area2 = sum(terms)
    return [sum((a[axis] + b[axis]) * cross for (a, b), cross in zip(pairs, terms)) / (3 * area2)
            for axis in range(2)]


def main():
    scale = json.loads((ROOT / "maps/transport_v9.json").read_text())["crs"]
    lon, lat = scale["origin_lonlat"]
    source = ET.parse(ROOT / "maps/source/shanghai.osm").getroot()
    nodes = {node.attrib["id"]: ((float(node.attrib["lon"]) - lon) * scale["x_m_per_degree"],
                                 (lat - float(node.attrib["lat"])) * scale["negative_z_m_per_degree"])
             for node in source.findall("node")}
    ways = {way.attrib["id"]: [nodes[ref.attrib["ref"]] for ref in way.findall("nd")]
            for way in source.findall("way")}
    center = centroid(ways["47007059"])
    local = lambda points: [[round(x-center[0], 3), round(z-center[1], 3)] for x,z in points]
    controls = dict(osm_anchor_way="47007059", park_way="178411796",
                    anchor_xz_m=[round(v, 3) for v in center], park_ring=local(ways["178411796"]),
                    monument_ring=local(ways["47007059"]), public_walk_west=local(ways["178411801"]),
                    public_walk_south=local(ways["177931018"]),
                    bridge_centerline=local(ways["27498117"]), land_contact_margin_m=.65,
                    public_roof_diameter_m=56., pylon_height_m=60., historical_relief_height_m=3.8,
                    historical_relief_length_m=120., relief_geometry="original decorative interpretation only",
                    elevation_datum="walkable city ground. Rim raised over fixed terrain; actual plaza grade not surveyed.")
    OUTPUT.write_text(json.dumps(controls, ensure_ascii=False, indent=2)+"\n")


if __name__ == "__main__":
    main()
