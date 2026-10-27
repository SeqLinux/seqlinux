"""Validate shipped read-only catalogues and installer translation coverage."""
import importlib.util
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("catalog_builder", ROOT / "tools/build_catalogs.py")
BUILDER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(BUILDER)


def entries(name):
    return json.loads((ROOT / "data" / name).read_text().split("var entries = ", 1)[1])


class CatalogDataTest(unittest.TestCase):
    def test_timezone_snapshot(self):
        zones = entries("TimezoneCatalog.js")
        self.assertGreater(len(zones), 400)
        self.assertEqual(len(zones), len({zone["id"] for zone in zones}))
        for zone in zones:
            self.assertTrue(zone["country"])
            self.assertTrue(-90 <= zone["lat"] <= 90)
            self.assertTrue(-180 <= zone["lon"] <= 180)
        tallinn = next(zone for zone in zones if zone["id"] == "Europe/Tallinn")
        self.assertEqual(tallinn["countryCode"], "EE")
        self.assertAlmostEqual(tallinn["lat"], 59.416667)

    def test_keyboard_snapshot(self):
        layouts = entries("KeyboardCatalog.js")
        self.assertGreater(len(layouts), 90)
        self.assertEqual(len(layouts), len({layout["id"] for layout in layouts}))
        for layout in layouts:
            self.assertRegex(layout["id"], r"^[a-z][a-z0-9_-]*$")
            self.assertTrue(layout["name"])

    def test_coordinate_parser(self):
        self.assertEqual(BUILDER.coordinates("+5925+02445"), (59.416667, 24.75))
        self.assertEqual(BUILDER.coordinates("-3133-06831"), (-31.55, -68.516667))
        self.assertEqual(BUILDER.coordinates("+512830-0001845"), (51.475, -0.3125))
        with self.assertRaises(ValueError):
            BUILDER.coordinates("not-a-coordinate")

    def test_every_ui_translation_key_has_all_four_additional_locales(self):
        keys = set()
        for path in ROOT.rglob("*.qml"):
            if "tests" not in path.parts:
                for match in re.finditer(r'\bt\(\s*("(?:\\.|[^"\\])*")\s*,', path.read_text()):
                    keys.add(json.loads(match.group(1)))
        source = (ROOT / "data/Translations.js").read_text()
        translations = {}
        for match in re.finditer(r'^\s*("(?:\\.|[^"\\])*"):\s*\{([^\n]+)\},?$', source, re.MULTILINE):
            translations[json.loads(match.group(1))] = match.group(2)
        self.assertGreater(len(keys), 100)
        self.assertFalse(keys - translations.keys(), f"Missing keys: {keys - translations.keys()}")
        for key in keys:
            for locale in ("de", "fr", "es", "et"):
                with self.subTest(key=key, locale=locale):
                    self.assertRegex(translations[key], rf'\b{locale}:\s*"[^"\n]+"')


if __name__ == "__main__":
    unittest.main()
