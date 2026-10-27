"""Network validation and ISO-only guards. No host network client is created."""
import copy
from pathlib import Path
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "network"))
from validation import validate_request, valid_password, deduplicate


class NetworkTest(unittest.TestCase):
    def setUp(self):
        self.identifier = "/org/freedesktop/NetworkManager/Devices/3|/org/freedesktop/NetworkManager/AccessPoint/4"

    def test_actions_fields_and_types_are_strict(self):
        for value in [{"action": "refresh"}, {"action": "scan"}, {"action": "wifi", "enabled": True},
                      {"action": "connect", "id": self.identifier, "password": "fixture-only"},
                      {"action": "disconnect", "id": self.identifier}]:
            self.assertEqual(validate_request(value), value)
        for value in [None, [], {"action": "shell", "command": "bad"}, {"action": "wifi", "enabled": "yes"},
                      {"action": "scan", "extra": True}, {"action": "disconnect", "id": "/dev/sda"},
                      {"action": "connect", "id": self.identifier, "password": "bad\x00secret"},
                      {"action": "connect", "id": self.identifier, "password": "a" * 257}]:
            with self.assertRaises(ValueError):
                validate_request(value)

    def test_personal_wifi_password_rules_and_open_networks(self):
        self.assertTrue(valid_password("fixture42", "wpa-psk"))
        self.assertTrue(valid_password("a" * 64, "wpa-psk"))
        for value in ["", "short", "x" * 64, "x" * 65]:
            self.assertFalse(valid_password(value, "wpa-psk"))
        self.assertTrue(valid_password("", "open"))
        self.assertTrue(valid_password("", "owe"))
        self.assertFalse(valid_password("unneeded-secret", "open"))
        self.assertTrue(valid_password("short", "sae"))
        self.assertFalse(valid_password("fixture42", "enterprise"))

    def test_byte_length_not_python_character_count(self):
        self.assertFalse(valid_password("я" * 32, "wpa-psk"))
        self.assertTrue(valid_password("я" * 4, "wpa-psk"))

    def test_dedup_prefers_active_bssid_and_keeps_adapters_separate(self):
        row = {"id": "one", "name": "<b>Fixture</b>", "ssidKey": "aa", "security": "wpa-psk",
               "device": "wlan0", "connected": False, "strength": 90}
        active = {**row, "id": "two", "connected": True, "strength": 20}
        other = {**row, "id": "three", "device": "wlan1"}
        result = deduplicate([row, active, other])
        self.assertEqual([item["id"] for item in result], ["two", "three"])

    def test_helper_refuses_installed_host_before_importing_nm(self):
        result = subprocess.run([sys.executable, "-I", str(ROOT / "network/main.py")],
                                text=True, capture_output=True)
        self.assertEqual(result.returncode, 1)
        self.assertIn("only in the supported SeqLinux installer", result.stdout)

    def test_secret_transport_and_volatile_profiles_are_explicit(self):
        source = (ROOT / "network/main.py").read_text()
        self.assertIn('"persist": GLib.Variant("s", "volatile")', source)
        self.assertIn('value.pop("password")', source)
        self.assertNotIn("nmcli", source)
        self.assertNotIn("subprocess", source)
        self.assertIn("GObject.signal_handler_disconnect", source)
        self.assertNotIn("obj.disconnect(signal)", source)
        self.assertIn('NM.Object.get_path(device) + "|" + NM.Object.get_path(ap)', source)
        self.assertNotIn('device.get_path() +', source)


if __name__ == "__main__":
    unittest.main()
