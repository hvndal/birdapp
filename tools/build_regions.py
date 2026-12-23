#!/usr/bin/env python3
"""Build App/Resources/regions.json: history regions drawn from state outlines.

Outlines come from Natural Earth admin-1 (public domain); the text is ours, in
tools/region_history.json. Download the GeoJSON first and pass its path:
https://github.com/nvkelso/natural-earth-vector/blob/v5.1.2/geojson/ne_10m_admin_1_states_provinces.geojson
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEXT = ROOT / "tools" / "region_history.json"
OUT = ROOT / "App" / "Resources" / "regions.json"
TOLERANCE = 0.06  # degrees
# A region may reach across a border: region id -> [(country, state name)].
ACROSS = {"punjab": [("PK", "Punjab")]}


def simplify(points, tolerance=TOLERANCE):
    """Douglas-Peucker on [lon, lat] pairs."""
    if len(points) < 3:
        return points
    (ax, ay), (bx, by) = points[0], points[-1]
    dx, dy = bx - ax, by - ay
    length = (dx * dx + dy * dy) ** 0.5
    best, index = -1.0, 0
    for i, (x, y) in enumerate(points[1:-1], 1):
        d = abs(dy * (x - ax) - dx * (y - ay)) / length if length else ((x - ax) ** 2 + (y - ay) ** 2) ** 0.5
        if d > best:
            best, index = d, i
    if best <= tolerance:
        return [points[0], points[-1]]
    return simplify(points[:index + 1], tolerance)[:-1] + simplify(points[index:], tolerance)


def outer_rings(geometry):
    polygons = geometry["coordinates"] if geometry["type"] == "MultiPolygon" else [geometry["coordinates"]]
    for polygon in polygons:
        ring = [[round(x, 2), round(y, 2)] for x, y in simplify(polygon[0])]
        if len(ring) > 3 and area(ring) > 0.02:
            yield ring


def area(ring):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:] + ring[:1]))) / 2


def build(features, text):
    shapes = {(f["properties"]["iso_a2"], f["properties"]["name"]): f["geometry"] for f in features}
    regions = []
    for entry in text:
        country = entry.get("country", "IN")
        wanted = [(country, s) for s in entry["states"]] + ACROSS.get(entry["id"], [])
        missing = [w for w in wanted if w not in shapes]
        if missing:
            raise ValueError("no outline for %s" % missing)
        rings = [r for w in wanted for r in outer_rings(shapes[w])]
        rings.sort(key=area, reverse=True)
        main = rings[0]
        xs, ys = [p[0] for p in main], [p[1] for p in main]
        regions.append({
            "id": entry["id"], "country": country, "name": entry["name"], "tagline": entry["tagline"],
            "center": [round((min(xs) + max(xs)) / 2, 2), round((min(ys) + max(ys)) / 2, 2)],
            "history": entry["history"], "wildlife": entry["wildlife"], "sources": entry["sources"],
            "rings": rings,
        })
    return regions


def main(path):
    regions = build(json.loads(pathlib.Path(path).read_text())["features"], json.loads(TEXT.read_text()))
    OUT.write_text(json.dumps({"regions": regions}, ensure_ascii=False, separators=(",", ":")) + "\n")
    print("wrote %d regions, %d KB" % (len(regions), OUT.stat().st_size // 1024))


if __name__ == "__main__":
    main(sys.argv[1])
