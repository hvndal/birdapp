#!/usr/bin/env python3
"""Build App/Resources/world.json from Natural Earth 1:50m admin-0 countries.

Natural Earth is public domain (https://www.naturalearthdata.com/about/terms-of-use/).
Standard library only. Coordinates are lon/lat degrees for an equirectangular map.

    python3 tools/build_map.py                       # download and write world.json
    python3 tools/build_map.py --source ne.geojson   # use a local copy
    python3 tools/build_map.py --preview map.png     # also draw a check image (needs Pillow)

Reading world.json: only outer rings are kept, so an enclave (Lesotho, San Marino)
lies inside its neighbour's ring. Countries are sorted largest first, so draw them in
file order and hit-test from the end of the list. Countries too small to tap are
enlarged, so their shapes are not to scale.
"""
import argparse
import collections
import json
import math
import re
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "App" / "Resources" / "world.json"
SOURCE_URL = ("https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/"
              "geojson/ne_50m_admin_0_countries.geojson")
USER_AGENT = "WildEar/0.2 (+https://github.com/hvndal/birdapp)"

EPSILON = 0.055          # Douglas-Peucker tolerance in degrees
MIN_ISLAND_AREA = 0.02   # square degrees; smaller extra islands are dropped ...
ISOLATED = 4.0           # ... unless they are this far (degrees) from the rest of the country
MIN_SIZE = 0.6           # a country narrower than this is enlarged so it can be tapped
DOT_SPACING = 1.2        # tiny archipelagos keep one enlarged island per this many degrees
MAX_DOTS = 6

NE_CONTINENTS = {
    "Africa": "africa", "Asia": "asia", "Europe": "europe", "North America": "north-america",
    "Oceania": "oceania", "South America": "south-america",
}
# Natural Earth files these under "Seven seas (open ocean)" or Asia; UN M49 regions are used.
CONTINENT_BY_CODE = {
    "IO": "africa", "MU": "africa", "SC": "africa", "SH": "africa", "TF": "africa",
    "MV": "asia", "GS": "south-america", "HM": "oceania", "CX": "oceania", "CC": "oceania",
}
# Features without a usable ISO code of their own, keyed by ADM0_A3, folded into a neighbour.
MERGE_INTO = {
    "SOL": "SO",  # Somaliland
    "CYN": "CY",  # Northern Cyprus
    "KAS": "IN",  # Siachen Glacier (India administers it)
    "ATC": "AU",  # Ashmore and Cartier Islands
}
# Parts of a feature that have their own ISO code:
# (ADM0_A3, code, name, continent, (west, south, east, north)).
SPLITS = [
    ("FRA", "GF", "French Guiana", "south-america", (-55, 2, -51, 6)),
    ("FRA", "GP", "Guadeloupe", "north-america", (-62, 15.8, -60.9, 16.6)),
    ("FRA", "MQ", "Martinique", "north-america", (-61.3, 14.3, -60.7, 14.95)),
    ("FRA", "RE", "Réunion", "africa", (55, -21.5, 56, -20.8)),
    ("FRA", "YT", "Mayotte", "africa", (44.9, -13.1, 45.4, -12.6)),
    ("NLD", "BQ", "Caribbean Netherlands", "north-america", (-69, 11.9, -62.5, 17.8)),
    ("NOR", "SJ", "Svalbard and Jan Mayen", "europe", (-10, 70.5, -5, 72)),
    ("NOR", "SJ", "Svalbard and Jan Mayen", "europe", (8, 74, 36, 82)),
    ("NZL", "TK", "Tokelau", "oceania", (-173, -10, -171, -8)),
    ("IOA", "CC", "Cocos (Keeling) Islands", "oceania", (96, -13, 98, -11)),
    ("IOA", "CX", "Christmas Island", "oceania", (105, -11, 106, -10)),
]
# Shorter or current names where Natural Earth's NAME_EN is long or dated.
NAMES = {
    "BS": "Bahamas", "CI": "Côte d'Ivoire", "CN": "China", "CV": "Cabo Verde", "CZ": "Czechia",
    "FM": "Micronesia", "GM": "Gambia", "MO": "Macao", "TL": "Timor-Leste", "US": "United States",
}


# ---------------------------------------------------------------- geometry
# A ring is a list of (lon, lat) tuples without the repeated closing point.

def signed_area(ring):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:] + ring[:1])) / 2


def extent(points):
    xs, ys = zip(*points)
    return max(max(xs) - min(xs), max(ys) - min(ys))


def centroid(ring):
    x0, y0 = ring[0]
    area = cx = cy = 0.0
    for a, b in zip(ring, ring[1:] + ring[:1]):
        ax, ay, bx, by = a[0] - x0, a[1] - y0, b[0] - x0, b[1] - y0
        cross = ax * by - bx * ay
        area += cross
        cx += (ax + bx) * cross
        cy += (ay + by) * cross
    if abs(area) < 1e-12:
        return (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
    return (x0 + cx / (3 * area), y0 + cy / (3 * area))


def point_in_ring(point, ring):
    x, y = point
    inside = False
    for a, b in zip(ring, ring[1:] + ring[:1]):
        if (a[1] > y) != (b[1] > y) and x < a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
            inside = not inside
    return inside


def representative_point(ring):
    """The centroid if it is inside, else the middle of the widest span at its latitude."""
    cx, cy = centroid(ring)
    if point_in_ring((cx, cy), ring):
        return (cx, cy)
    xs = sorted(a[0] + (cy - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
                for a, b in zip(ring, ring[1:] + ring[:1]) if (a[1] > cy) != (b[1] > cy))
    spans = list(zip(xs[::2], xs[1::2]))
    if not spans:
        return ring[0]
    west, east = max(spans, key=lambda s: s[1] - s[0])
    return ((west + east) / 2, cy)


def _clip(ring, edge, keep_below):
    """Sutherland-Hodgman against the vertical line x = edge."""
    def inside(p):
        return p[0] <= edge if keep_below else p[0] >= edge

    out = []
    for a, b in zip(ring[-1:] + ring[:-1], ring):
        if inside(a) != inside(b):
            out.append((edge, a[1] + (edge - a[0]) * (b[1] - a[1]) / (b[0] - a[0])))
        if inside(b):
            out.append(b)
    return out


def split_antimeridian(ring):
    """Cut a ring that crosses +/-180 so that no edge streaks across the map."""
    unwrapped, previous = [], ring[0][0]
    for x, y in ring:
        x += 360 * round((previous - x) / 360)
        unwrapped.append((x, y))
        previous = x
    pieces = []
    for shift in (-360, 0, 360):
        moved = [(x + shift, y) for x, y in unwrapped]
        xs = [p[0] for p in moved]
        if max(xs) <= -180 or min(xs) >= 180:
            continue
        if min(xs) < -180 or max(xs) > 180:
            moved = _clip(_clip(moved, -180, False), 180, True)
        if len(moved) >= 3:
            pieces.append(moved)
    return pieces


def _distance(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = dx * dx + dy * dy
    t = 0 if not length else max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / length))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)


def simplify_line(points, epsilon):
    """Douglas-Peucker. The two endpoints are always kept."""
    keep = {0, len(points) - 1}
    stack = [(0, len(points) - 1)]
    while stack:
        first, last = stack.pop()
        worst, index = epsilon, None
        for i in range(first + 1, last):
            d = _distance(points[i], points[first], points[last])
            if d > worst:
                worst, index = d, i
        if index is not None:
            keep.add(index)
            stack += [(first, index), (index, last)]
    return [points[i] for i in sorted(keep)]


def junctions(rings):
    """Points where borders meet or part. Simplification must not move them."""
    neighbours = collections.defaultdict(set)
    for ring in rings:
        for i, point in enumerate(ring):
            neighbours[point].update((ring[i - 1], ring[(i + 1) % len(ring)]))
    return {point for point, near in neighbours.items() if len(near) > 2}


def _simplify_arc(arc, epsilon):
    # Work in one canonical direction so both countries on a border get the same result.
    backwards = arc[::-1] < arc
    points = arc[::-1] if backwards else arc
    result = simplify_line(points, max(0.005, min(epsilon, extent(points) / 25)))
    return result[::-1] if backwards else result


def simplify_ring(ring, fixed, epsilon):
    n = len(ring)
    cuts = [i for i, point in enumerate(ring) if point in fixed]
    if len(cuts) < 2:  # an island: cut at two opposite points
        start = cuts[0] if cuts else 0
        far = max(range(n), key=lambda i: math.dist(ring[i], ring[start]))
        cuts = sorted({start, far})
    out = []
    for a, b in zip(cuts, cuts[1:] + [cuts[0] + n]):
        out += _simplify_arc([ring[i % n] for i in range(a, b + 1)], epsilon)[:-1]
    return out


def clean_ring(ring):
    """Round to 2 decimals and close. None if nothing with an area is left."""
    out = []
    for x, y in ring:
        point = (round(x, 2) + 0.0, round(y, 2) + 0.0)  # + 0.0 turns -0.0 into 0.0
        if not out or point != out[-1]:
            out.append(point)
    while len(out) > 1 and out[-1] == out[0]:
        out.pop()
    if len(set(out)) < 3 or abs(signed_area(out)) < 1e-6:
        return None
    return out + out[:1]


def dissolve(rings):
    """Join rings that share edges (identical vertices) and keep the outer outlines."""
    edges = collections.Counter()
    for ring in rings:
        points = ring if signed_area(ring) > 0 else ring[::-1]
        for a, b in zip(points, points[1:] + points[:1]):
            if edges[(b, a)]:
                edges[(b, a)] -= 1
            else:
                edges[(a, b)] += 1
    following = collections.defaultdict(list)
    for (a, b), count in edges.items():
        following[a] += [b] * count
    out = []
    for start in list(following):
        while following[start]:
            ring, current = [start], following[start].pop()
            while current != start:
                ring.append(current)
                current = following[current].pop()
            if signed_area(ring) > 0:  # clockwise loops are holes
                out.append(ring)
    return out


def enlarge(ring, size=MIN_SIZE):
    """Scale a ring about its centre to `size` degrees; use an octagon if it is too thin."""
    cx, cy = centroid(ring)
    scale = size / extent(ring) if extent(ring) else 0
    out = [(cx + (x - cx) * scale, cy + (y - cy) * scale) for x, y in ring]
    if abs(signed_area(out)) < 0.35 * size * size:
        return [(cx + size / 2 * math.cos(i * math.pi / 4),
                 cy + size / 2 * math.sin(i * math.pi / 4)) for i in range(8)]
    return simplify_ring(out, set(), size / 30)


def spread(dots, gap):
    """Push apart enlarged shapes of different countries. `dots` is [(code, ring)]."""
    centres = [list(centroid(ring)) for _, ring in dots]
    offsets = [[0.0, 0.0] for _ in dots]
    for _ in range(100):
        moved = False
        for i in range(len(dots)):
            for j in range(i + 1, len(dots)):
                dx, dy = centres[j][0] - centres[i][0], centres[j][1] - centres[i][1]
                distance = math.hypot(dx, dy)
                if dots[i][0] == dots[j][0] or distance >= gap - 1e-6:
                    continue
                ux, uy = (dx / distance, dy / distance) if distance else (1.0, 0.0)
                push = (gap - distance) / 2
                for k, sign in ((i, -1), (j, 1)):
                    for axis, unit in enumerate((ux, uy)):
                        centres[k][axis] += sign * push * unit
                        offsets[k][axis] += sign * push * unit
                moved = True
        if not moved:
            break
    return [(code, [(x + ox, y + oy) for x, y in ring])
            for (code, ring), (ox, oy) in zip(dots, offsets)]


# ---------------------------------------------------------------- features

def iso_code(properties):
    # ISO_A2 is -99 for France and Norway and "CN-TW" for Taiwan; ISO_A2_EH is filled in.
    for key in ("ISO_A2_EH", "ISO_A2"):
        value = str(properties.get(key) or "")
        if re.fullmatch("[A-Z]{2}", value):
            return value
    return None


def continent_for(code, natural_earth_continent):
    if code in CONTINENT_BY_CODE:
        return CONTINENT_BY_CODE[code]
    if natural_earth_continent not in NE_CONTINENTS:
        raise ValueError(f"{code}: no continent for {natural_earth_continent!r}")
    return NE_CONTINENTS[natural_earth_continent]


def split_for(adm, ring):
    x, y = centroid(ring)
    for source, code, name, continent, (west, south, east, north) in SPLITS:
        if source == adm and west <= x <= east and south <= y <= north:
            return code, name, continent
    return None


def outer_rings(geometry):
    polygons = geometry["coordinates"]
    if geometry["type"] == "Polygon":
        polygons = [polygons]
    for polygon in polygons:
        ring = [(x, y) for x, y, *_ in polygon[0]]
        if ring[0] == ring[-1]:
            ring.pop()
        yield from split_antimeridian(ring)


def collect(features):
    """GeoJSON features -> {code: {name, continent, label, rings}} at full detail."""
    countries = collections.defaultdict(lambda: {"name": None, "rings": [], "label": None})
    merged = set()
    for feature in features:
        properties = feature["properties"]
        adm = properties["ADM0_A3"]
        if properties["CONTINENT"] == "Antarctica":
            continue
        own = None
        if adm not in MERGE_INTO and adm != "IOA":
            own = iso_code(properties)
            if not own:
                raise ValueError(f"{adm}: no ISO code; add it to MERGE_INTO")
            country = countries[own]
            if country["name"]:
                raise ValueError(f"{adm}: code {own} is used twice")
            country["name"] = NAMES.get(own) or properties.get("NAME_EN") or properties["NAME"]
            country["continent"] = continent_for(own, properties["CONTINENT"])
            if properties.get("LABEL_X") is not None:
                country["label"] = (properties["LABEL_X"], properties["LABEL_Y"])
        for ring in outer_rings(feature["geometry"]):
            part = split_for(adm, ring)
            if part:
                code, name, continent = part
                countries[code].update(name=name, continent=continent)
            elif adm in MERGE_INTO:
                code = MERGE_INTO[adm]
                merged.add(code)
            elif own:
                code = own
            else:
                raise ValueError(f"{adm}: a part matches no entry in SPLITS")
            countries[code]["rings"].append(ring)
    for code, country in countries.items():
        if not country["name"] or not country["rings"]:
            raise ValueError(f"{code}: incomplete entry")
        if code in merged:
            country["rings"] = dissolve(country["rings"])
    return dict(countries)


def _kept_rings(rings):
    kept = [rings[0]]
    for ring in rings[1:]:
        if (abs(signed_area(ring)) >= MIN_ISLAND_AREA
                or all(math.dist(centroid(ring), centroid(k)) > ISOLATED for k in kept)):
            kept.append(ring)
    return kept


def _dot_rings(rings):
    centres, out = [], []
    for ring in rings:
        centre = centroid(ring)
        if len(out) < MAX_DOTS and all(math.dist(centre, c) >= DOT_SPACING for c in centres):
            centres.append(centre)
            out.append(enlarge(ring))
    return out


def build(features, epsilon=EPSILON):
    countries = collect(features)
    for country in countries.values():
        country["rings"].sort(key=lambda r: abs(signed_area(r)), reverse=True)
    fixed = junctions([r for c in countries.values() for r in c["rings"]])

    tiny = {code for code, c in countries.items() if extent(c["rings"][0]) < MIN_SIZE}
    dots = spread([(code, ring) for code in sorted(tiny)
                   for ring in _dot_rings(countries[code]["rings"])], MIN_SIZE * 0.9)

    out = []
    for code, country in countries.items():
        if code in tiny:
            rings = [clean_ring(r) for owner, r in dots if owner == code]
        else:
            rings = [clean_ring(simplify_ring(r, fixed, epsilon)) or clean_ring(r)
                     for r in _kept_rings(country["rings"])]
        rings = [r for r in rings if r]
        if not rings:
            raise ValueError(f"{code}: no ring survived")
        label = None if code in tiny else country["label"]
        if not label or not any(point_in_ring(label, r[:-1]) for r in rings):
            label = representative_point(rings[0][:-1])
        out.append({
            "code": code, "name": country["name"], "continent": country["continent"],
            "center": [round(label[0], 2) + 0.0, round(label[1], 2) + 0.0],
            "rings": [[list(p) for p in r] for r in rings],
        })
    out.sort(key=lambda c: (-sum(abs(signed_area(r[:-1])) for r in c["rings"]), c["code"]))
    return {"version": 1, "countries": out}


def encode(world):
    return json.dumps(world, ensure_ascii=False, separators=(",", ":")) + "\n"


# ---------------------------------------------------------------- command line

def draw(world, path, box=(-180, -90, 180, 90), width=3600):
    """Check image, coloured by continent. Needs Pillow, which the build itself does not."""
    from PIL import Image, ImageDraw

    colours = {"africa": "#e0a43b", "asia": "#c8553d", "europe": "#5b7db1",
               "north-america": "#6a9a5b", "oceania": "#9b6fb0", "south-america": "#3d9e9a"}
    west, south, east, north = box
    scale = width / (east - west)
    image = Image.new("RGB", (width, round((north - south) * scale)), "#dbe9f0")
    pen = ImageDraw.Draw(image)

    def pixel(point):
        return ((point[0] - west) * scale, (north - point[1]) * scale)

    for country in world["countries"]:
        for ring in country["rings"]:
            pen.polygon([pixel(p) for p in ring], fill=colours[country["continent"]],
                        outline="#22303a")
    for country in world["countries"]:
        x, y = pixel(country["center"])
        pen.ellipse((x - 3, y - 3, x + 3, y + 3), fill="#000000")
        if scale >= 20:
            pen.text((x + 4, y - 5), country["code"], fill="#000000")
    image.save(path)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, help="local Natural Earth GeoJSON file")
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--preview", type=Path, help="write a PNG of the result (needs Pillow)")
    args = parser.parse_args(argv)

    if args.source:
        raw = args.source.read_bytes()
    else:
        request = urllib.request.Request(SOURCE_URL, headers={"User-Agent": USER_AGENT})
        with urllib.request.urlopen(request, timeout=120) as response:
            raw = response.read()
    world = build(json.loads(raw)["features"])
    args.out.write_text(encode(world), encoding="utf-8")

    rings = [r for c in world["countries"] for r in c["rings"]]
    counts = collections.Counter(c["continent"] for c in world["countries"])
    print(f"{len(world['countries'])} countries, {len(rings)} rings, "
          f"{sum(map(len, rings))} points, {args.out.stat().st_size / 1024:.0f} KB")
    print(", ".join(f"{k} {v}" for k, v in sorted(counts.items())))
    if args.preview:
        draw(world, args.preview)


if __name__ == "__main__":
    main()
