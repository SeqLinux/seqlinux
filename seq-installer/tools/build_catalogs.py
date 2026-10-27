#!/usr/bin/env python3
"""Print build-time catalogues as JSON; never discover disks or change host state.

Timezone names/coordinates/countries come from installed public-domain IANA
tables. Layout IDs/descriptions come from the installed xkeyboard-config XML.
The application ships the generated snapshot and has no runtime file/process API.
"""
import argparse
import json
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET


def coordinates(value):
    match = re.fullmatch(r"([+-])(\d{4}|\d{6})([+-])(\d{5}|\d{7})", value)
    if not match:
        raise ValueError(f"Unsupported IANA coordinates: {value}")
    def component(sign, digits, degrees):
        result = int(digits[:degrees]) + int(digits[degrees:degrees + 2]) / 60
        if len(digits) > degrees + 2:
            result += int(digits[degrees + 2:]) / 3600
        return round(result * (-1 if sign == "-" else 1), 6)
    return component(match[1], match[2], 2), component(match[3], match[4], 3)


def timezones(root=Path("/usr/share/zoneinfo")):
    countries = {}
    for line in (root / "iso3166.tab").read_text().splitlines():
        if line and not line.startswith("#"):
            code, country = line.split("\t", 1)
            countries[code] = country
    result = []
    for line in (root / "zone.tab").read_text().splitlines():
        if not line or line.startswith("#"):
            continue
        country, position, name, *comment = line.split("\t")
        latitude, longitude = coordinates(position)
        result.append({"id": name, "city": name.split("/", 1)[-1].replace("_", " "),
                       "country": countries.get(country, country), "countryCode": country,
                       "region": name.split("/")[0], "lat": latitude, "lon": longitude})
    result.append({"id": "Etc/UTC", "city": "UTC", "country": "Coordinated Universal Time",
                   "countryCode": "", "region": "Etc", "lat": 0, "lon": 0})
    version = (root / "tzdata.zi").read_text().splitlines()[0].removeprefix("# version ")
    return version, sorted(result, key=lambda item: item["id"])


def keyboards(path=Path("/usr/share/X11/xkb/rules/evdev.xml")):
    tree = ET.parse(path)
    layouts = []
    for node in tree.findall("./layoutList/layout/configItem"):
        identifier, description = node.findtext("name"), node.findtext("description")
        if not identifier or not description:
            continue
        layouts.append({"id": identifier, "name": description,
                        "languages": [item.text for item in node.findall("languageList/iso639Id")]})
    return sorted(layouts, key=lambda item: item["name"].casefold())


def javascript_catalog(kind, version, items):
    """Return a QML JS library without writing into a checkout or user config."""
    if kind == "timezones":
        heading = "// Generated from installed public-domain IANA zone.tab and iso3166.tab."
        metadata = "var version = " + json.dumps(version)
    else:
        heading = "// Generated from installed xkeyboard-config evdev.xml layout descriptions."
        metadata = 'var source = "Installed xkeyboard-config evdev.xml snapshot"'
    records = ",\n".join("    " + json.dumps(item, ensure_ascii=False, separators=(",", ":"))
                          for item in items)
    return (heading + "\n// Regenerate with tools/build_catalogs.py; do not edit individual records.\n"
            + ".pragma library\n\n" + metadata + "\nvar entries = [\n" + records + "\n]\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalog", choices=("timezones", "keyboards"),
                        help="Print one QML JS library instead of the combined JSON document")
    args = parser.parse_args()
    version, zones = timezones()
    layouts = keyboards()
    if args.catalog:
        sys.stdout.write(javascript_catalog(args.catalog, version,
                                           zones if args.catalog == "timezones" else layouts))
    else:
        json.dump({"version": version, "timezones": zones, "keyboards": layouts}, sys.stdout,
                  ensure_ascii=False)
