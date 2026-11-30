#!/usr/bin/env python3
"""Inventory ground-level carriageway overlaps in the existing Godot map inputs."""

import argparse
import csv
import json
from pathlib import Path

from shapely import STRtree, make_valid
from shapely.geometry import Point, Polygon
from shapely.ops import unary_union


def road_triangles(tiles):
    for data in tiles.values():
        for rank, height, coordinates in data.get("road", []):
            if rank not in (1, 2, 3) or abs(height) > .08:
                continue
            for index in range(0, len(coordinates), 6):
                values = coordinates[index:index + 6]
                triangle = Polygon(zip(values[::2], values[1::2]))
                if triangle.area > 0:
                    yield triangle


def overlap_candidates(tiles, roads, minimum_building_area):
    index = STRtree(roads)
    for tile, data in tiles.items():
        for x, z, scale in data.get("trees", []):
            trunk = Point(x, z).buffer(.32 * scale)
            overlaps = index.query(trunk, predicate="intersects")
            if len(overlaps):
                yield tile, "tree", "", x, z, "", "source_overlap"
        for feature_id, _, _, rings, _ in data.get("buildings", []):
            footprint = make_valid(Polygon(rings[0], rings[1:]))
            overlaps = index.query(footprint, predicate="intersects")
            if not len(overlaps):
                continue
            overlap = footprint.intersection(unary_union([roads[i] for i in overlaps]))
            if overlap.area >= minimum_building_area:
                pos = overlap.representative_point()
                yield tile, "building", feature_id, round(pos.x, 2), round(pos.y, 2), round(overlap.area, 2), "source_overlap"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tiles", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--minimum-building-area", type=float, default=1.0)
    args = parser.parse_args()
    tiles = {path.stem: json.loads(path.read_text()) for path in sorted(args.tiles.glob("*.json"))}
    roads = list(road_triangles(tiles))
    if not roads:
        parser.error("no ground-level carriageway triangles found")
    candidates = list(overlap_candidates(tiles, roads, args.minimum_building_area))
    with args.out.open("w", newline="") as output:
        writer = csv.writer(output, lineterminator="\n")
        writer.writerow(("tile", "kind", "osm_id", "x_m", "z_m", "overlap_m2", "status"))
        writer.writerows(candidates)
    trees = sum(row[1] == "tree" for row in candidates)
    print(f"{len(tiles)} tiles, {len(roads)} road triangles, {trees} trees, "
          f"{len(candidates) - trees} building footprints. Runtime collision is unverified.")


if __name__ == "__main__":
    main()
