#!/usr/bin/env python3
"""Draw the non-surveyed V9 geographic control overlay in project metres."""
import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
city = json.loads((ROOT / "maps/city.json").read_text())
transport = json.loads((ROOT / "maps/transport_v9.json").read_text())
west, north, east, south = -1720, -1240, 1375, 1020
scale = .32
width, height = (east-west)*scale, (south-north)*scale

def project(p):
    return (p[0]-west)*scale, (p[1]-north)*scale

def points(samples):
    return " ".join(f"{x:.2f},{y:.2f}" for x,y in map(project,samples))

svg = [
    f'<svg xmlns="http://www.w3.org/2000/svg" width="{width:.0f}" height="{height:.0f}" viewBox="0 0 {width:.1f} {height:.1f}">',
    '<rect width="100%" height="100%" fill="#14212a"/>',
]
for polygon in city["water"]:
    svg.append(f'<polygon points="{points(polygon[0])}" fill="#263f61"/>')
for road in city["roads"]:
    svg.append(f'<polyline points="{points(road[3])}" fill="none" stroke="#667682" stroke-width="{max(.35,float(road[1])*.12):.2f}" opacity=".65"/>')
for index, way in enumerate(transport["bridge_ways"]):
    stroke = "#ff9e51" if index == 0 else "#ffe0b0"
    svg.append(f'<polyline points="{points(way["local_xz"])}" fill="none" stroke="{stroke}" stroke-width="4"/>')
for x,z in transport["bridge_ways"][0]["local_xz"]:
    a,b = project((x,z))
    svg.append(f'<circle cx="{a:.3f}" cy="{b:.3f}" r="3" fill="white"/>')
for line, stops in transport["routes"].items():
    color = {"2":"#b1cf5e", "10":"#d9a8e9", "14":"#e0c864"}[line]
    anchors = [transport["stations"][stop]["line_stops"][line]["local_xz"] for stop in stops]
    svg.append(f'<polyline points="{points(anchors)}" fill="none" stroke="{color}" stroke-width="2" stroke-dasharray="5 5"/>')
for key, station in transport["stations"].items():
    if station["exit"] is None:
        continue
    x,y = project(station["exit"]["local_xz"])
    quote = html.escape(f'{station["en"]} · exit {station["exit"]["ref"]}')
    svg.append(f'<circle cx="{x:.3f}" cy="{y:.3f}" r="5" stroke="#ffffff" fill="#cc627e"/>')
    svg.append(f'<text x="{x+10:.3f}" y="{y-10:.3f}" fill="#f5f1ec" font-size="14">{quote}</text>')
x,y=project((-1195,-1025))
svg.append(f'<text x="{x:.3f}" y="{y-15:.3f}" fill="#f8dfad" font-size="14">Waibaidu Bridge</text>')
svg.extend([
    '<g font-family="sans-serif" fill="#f5f1ec"><text x="20" y="535" font-size="20">Shanghai V9 transport control points</text>',
    '<text x="20" y="563" font-size="12">Orange: bridge and approach centre lines. Dashes: adjacent stops only. Pink: mapped entrances.</text>',
    '<text x="20" y="582" font-size="12">WGS84 local projection. Source agreement is not a surveyed error measurement.</text>',
    '<text x="20" y="604" font-size="12">OpenStreetMap contributors · ODbL 1.0</text></g></svg>',
])
(ROOT / "builds/reality-v9/transport-control-points.svg").write_text("\n".join(svg)+"\n")
