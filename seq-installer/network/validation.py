"""Pure Wi-Fi request validation. No subprocesses, files or NetworkManager client."""
import re


def validate_request(value):
    if not isinstance(value, dict) or not isinstance(value.get("action"), str):
        raise ValueError("Invalid network request.")
    fields = {"refresh": {"action"}, "scan": {"action"}, "wifi": {"action", "enabled"},
              "connect": {"action", "id", "password"}, "disconnect": {"action", "id"}}
    if value["action"] not in fields or set(value) != fields[value["action"]]:
        raise ValueError("Unknown network action or fields.")
    if value["action"] == "wifi" and type(value["enabled"]) is not bool:
        raise ValueError("Invalid Wi-Fi switch.")
    if "id" in value and (not isinstance(value["id"], str) or not re.fullmatch(
            r"/org/freedesktop/NetworkManager/Devices/[0-9]+\|/org/freedesktop/NetworkManager/AccessPoint/[0-9]+", value["id"])):
        raise ValueError("Select a network from the current scan.")
    if "password" in value and (not isinstance(value["password"], str) or "\x00" in value["password"]
                                or len(value["password"].encode()) > 256):
        raise ValueError("Invalid Wi-Fi password.")
    return value


def valid_password(value, security):
    if security in ("open", "owe"):
        return value == ""
    if security == "sae":
        return 1 <= len(value.encode()) <= 63
    return security == "wpa-psk" and (8 <= len(value.encode()) <= 63 or
                                      bool(re.fullmatch(r"[0-9a-fA-F]{64}", value)))


def deduplicate(rows):
    """Keep separate adapters/security types, preferring the currently active BSSID."""
    selected = {}
    for row in rows:
        key = row["device"], row["ssidKey"], row["security"]
        if key not in selected or (row["connected"], row["strength"]) > (selected[key]["connected"], selected[key]["strength"]):
            selected[key] = row
    return sorted(selected.values(), key=lambda row: (-int(row["connected"]), -row["strength"], row["name"]))
