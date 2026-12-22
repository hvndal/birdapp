"""Offline tests: no network, no Pillow. Run: python3 -m unittest discover -s tools"""
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_map as bm  # noqa: E402

CONTINENTS = {"africa", "asia", "europe", "north-america", "oceania", "south-america"}


def box(west, south, east, north):
    return [(west, south), (east, south), (east, north), (west, north)]


def feature(adm, code, continent, *rings, **extra):
    props = {"ADM0_A3": adm, "ISO_A2": code, "ISO_A2_EH": code, "CONTINENT": continent,
             "NAME": adm, "NAME_EN": adm, "LABEL_X": None, "LABEL_Y": None}
    props.update(extra)
    polygons = [[[list(p) for p in ring + ring[:1]]] for ring in rings]
    return {"properties": props, "geometry": {"type": "MultiPolygon", "coordinates": polygons}}


def by_code(world):
    return {c["code"]: c for c in world["countries"]}


class CodeTests(unittest.TestCase):
    def test_iso_fallbacks(self):
        self.assertEqual(bm.iso_code({"ISO_A2": "-99", "ISO_A2_EH": "FR"}), "FR")
        self.assertEqual(bm.iso_code({"ISO_A2": "CN-TW", "ISO_A2_EH": "TW"}), "TW")
        self.assertEqual(bm.iso_code({"ISO_A2": "BR"}), "BR")
        self.assertIsNone(bm.iso_code({"ISO_A2": "-99", "ISO_A2_EH": "-99"}))

    def test_continents(self):
        self.assertEqual(bm.continent_for("BR", "South America"), "south-america")
        self.assertEqual(bm.continent_for("SC", "Seven seas (open ocean)"), "africa")
        self.assertEqual(bm.continent_for("MV", "Seven seas (open ocean)"), "asia")
        with self.assertRaises(ValueError):
            bm.continent_for("ZZ", "Seven seas (open ocean)")


class GeometryTests(unittest.TestCase):
    def test_area_centroid_and_point_in_ring(self):
        ring = box(0, 0, 4, 2)
        self.assertEqual(bm.signed_area(ring), 8)
        self.assertEqual(bm.signed_area(ring[::-1]), -8)
        self.assertEqual(bm.centroid(ring), (2, 1))
        self.assertTrue(bm.point_in_ring((1, 1), ring))
        self.assertFalse(bm.point_in_ring((5, 1), ring))

    def test_representative_point_of_concave_ring(self):
        ring = [(0, 0), (10, 0), (10, 10), (9, 10), (9, 1), (1, 1), (1, 10), (0, 10)]
        self.assertFalse(bm.point_in_ring(bm.centroid(ring), ring))
        self.assertTrue(bm.point_in_ring(bm.representative_point(ring), ring))

    def test_simplify_line(self):
        line = [(0, 0), (1, 0.01), (2, 0), (3, 2), (4, 0)]
        self.assertEqual(bm.simplify_line(line, 0.1), [(0, 0), (2, 0), (3, 2), (4, 0)])
        closed = [(0, 0), (1, 0), (1, 1), (0, 0)]
        self.assertEqual(bm.simplify_line(closed, 0.1), closed)

    def test_antimeridian_ring_is_cut_in_two(self):
        pieces = bm.split_antimeridian([(179, 0), (-179, 0), (-179, 2), (179, 2)])
        self.assertEqual(len(pieces), 2)
        for ring in pieces:
            self.assertEqual(bm.extent(ring), 2)  # 1 degree wide, 2 tall, no streak
            self.assertEqual(abs(bm.signed_area(ring)), 2)
            self.assertTrue(all(-180 <= x <= 180 for x, _ in ring))

    def test_ordinary_ring_is_untouched(self):
        ring = box(0, 0, 4, 2)
        self.assertEqual(bm.split_antimeridian(ring), [ring])

    def test_clean_ring(self):
        ring = [(0.001, -0.001), (1.234, 0), (1.233, 0.0001), (1, 1), (0, 0)]
        self.assertEqual(bm.clean_ring(ring), [(0.0, 0.0), (1.23, 0.0), (1.0, 1.0), (0.0, 0.0)])
        self.assertNotIn("-0.0", json.dumps(bm.clean_ring(ring)))
        self.assertIsNone(bm.clean_ring([(0, 0), (0.001, 0), (0.001, 0.001)]))

    def test_dissolve_removes_the_shared_border(self):
        out = bm.dissolve([box(0, 0, 1, 1), box(1, 0, 2, 1)])
        self.assertEqual(len(out), 1)
        self.assertEqual(bm.signed_area(out[0]), 2)

    def test_shared_border_simplifies_identically(self):
        border = [(10, 0), (10.31, 2.5), (10.6, 5), (10.31, 7.5), (10, 10)]
        left = [(0, 0)] + border + [(0, 10)]
        right = [(20, 0), (20, 10)] + border[::-1]
        fixed = bm.junctions([left, right])
        self.assertEqual(fixed, {(10, 0), (10, 10)})
        a = bm.simplify_ring(left, fixed, 0.1)
        b = bm.simplify_ring(right, fixed, 0.1)
        self.assertEqual(set(a) & set(border), set(b) & set(border))
        self.assertEqual(set(a) & set(border), {(10, 0), (10.6, 5), (10, 10)})

    def test_enlarge(self):
        for ring in (box(0, 0, 0.02, 0.02), [(0, 0), (0.3, 0.001), (0.6, 0)]):
            out = bm.enlarge(ring, 0.6)
            self.assertGreaterEqual(bm.extent(out), 0.59)
            self.assertGreaterEqual(abs(bm.signed_area(out)), 0.12)

    def test_spread_separates_only_different_countries(self):
        dot = box(0, 0, 1, 1)
        (_, a), (_, b) = bm.spread([("AA", dot), ("BB", dot)], 0.5)
        self.assertAlmostEqual(abs(bm.centroid(a)[0] - bm.centroid(b)[0]), 0.5)
        self.assertEqual(bm.spread([("AA", dot), ("AA", dot)], 0.5),
                         [("AA", dot), ("AA", dot)])


class BuildTests(unittest.TestCase):
    def test_split_merge_skip_and_enlarge(self):
        world = bm.build([
            feature("FRA", "FR", "Europe", box(-4, 43, 7, 50), box(-54, 2, -52, 5),
                    ISO_A2="-99"),
            feature("SOM", "SO", "Africa", box(42, 0, 50, 5)),
            feature("SOL", "-99", "Africa", box(42, 5, 50, 10)),
            feature("VAT", "VA", "Europe", box(12.45, 41.9, 12.46, 41.91)),
            feature("ATA", "AQ", "Antarctica", box(0, -80, 10, -70)),
        ])
        countries = by_code(world)
        self.assertEqual(sorted(countries), ["FR", "GF", "SO", "VA"])
        self.assertEqual(countries["GF"]["continent"], "south-america")
        self.assertTrue(-4 < countries["FR"]["center"][0] < 7)
        self.assertEqual(len(countries["SO"]["rings"]), 1)
        self.assertGreaterEqual(bm.extent([tuple(p) for p in countries["VA"]["rings"][0]]), 0.59)
        self.assertEqual(world["countries"][-1]["code"], "VA")  # smallest last
        self.assertEqual(json.loads(bm.encode(world)), world)

    def test_duplicate_code_fails(self):
        with self.assertRaises(ValueError):
            bm.build([feature("AUS", "AU", "Oceania", box(0, 0, 5, 5)),
                      feature("XXX", "AU", "Oceania", box(10, 0, 15, 5))])

    def test_unknown_feature_without_code_fails(self):
        with self.assertRaises(ValueError):
            bm.build([feature("XXX", "-99", "Asia", box(0, 0, 5, 5))])


@unittest.skipUnless(bm.OUT.exists(), "world.json not built")
class BuiltFileTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.world = json.loads(bm.OUT.read_text(encoding="utf-8"))
        cls.countries = by_code(cls.world)

    def test_shape(self):
        self.assertEqual(self.world["version"], 1)
        self.assertEqual(len(self.countries), len(self.world["countries"]), "codes repeat")
        self.assertGreater(len(self.countries), 190)
        self.assertTrue(250_000 <= bm.OUT.stat().st_size <= 600_000)
        for code, c in self.countries.items():
            self.assertRegex(code, "^[A-Z]{2}$")
            self.assertEqual(set(c), {"code", "name", "continent", "center", "rings"})
            self.assertIn(c["continent"], CONTINENTS)
            for ring in c["rings"]:
                self.assertGreaterEqual(len(ring), 4, code)
                self.assertEqual(ring[0], ring[-1], code)
                for (x, y), (nx, _) in zip(ring, ring[1:]):
                    self.assertTrue(-180 <= x <= 180 and -90 <= y <= 90, code)
                    self.assertEqual((x, y), (round(x, 2), round(y, 2)), code)
                    self.assertLess(abs(nx - x), 180, code)
            self.assertTrue(any(bm.point_in_ring(c["center"], [tuple(p) for p in r[:-1]])
                                for r in c["rings"]), f"{code}: center outside")

    def test_known_places(self):
        expected = {"FR": "europe", "NO": "europe", "RU": "europe", "GF": "south-america",
                    "US": "north-america", "BR": "south-america", "SC": "africa",
                    "MV": "asia", "TW": "asia", "FJ": "oceania"}
        for code, continent in expected.items():
            self.assertEqual(self.countries[code]["continent"], continent, code)
        lon, lat = self.countries["FR"]["center"]
        self.assertTrue(-5 < lon < 9 and 42 < lat < 51)
        self.assertNotIn("AQ", self.countries)


if __name__ == "__main__":
    unittest.main()
