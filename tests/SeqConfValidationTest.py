"""Pure backend regression checks: no compositor or account/disk writes."""
import sys
from pathlib import Path
import unittest
from unittest.mock import patch
from contextlib import nullcontext
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "seqlinux/backend"))
import displays
import shortcuts
import storage
import users
import illumination


class SeqConfValidationTest(unittest.TestCase):
    def setUp(self):
        self.monitor = {"name": "eDP-1", "width": 1920, "height": 1080, "scale": 1,
                        "x": 0, "y": 0, "transform": 0, "disabled": False,
                        "availableModes": ["1920x1080@60.00Hz"]}

    def test_valid_display(self):
        result = displays.validate({"output": "eDP-1", "scale": 1.5}, [self.monitor])
        self.assertEqual(result["scale"], 1.5)

    def test_last_display_protected(self):
        with self.assertRaisesRegex(ValueError, "last active"):
            displays.validate({"output": "eDP-1", "disabled": True}, [self.monitor])

    def test_secondary_disable_allowed(self):
        other = {**self.monitor, "name": "DP-1", "x": 1920}
        self.assertTrue(displays.validate({"output": "DP-1", "disabled": True}, [self.monitor, other])["disabled"])

    def test_overlap_rejected(self):
        other = {**self.monitor, "name": "DP-1", "x": 1920}
        with self.assertRaisesRegex(ValueError, "overlap"):
            displays.validate({"output": "DP-1", "x": 100}, [self.monitor, other])

    def test_invalid_scale(self):
        for scale in [float("nan"), float("inf"), 0, 4, 1.4]:
            with self.subTest(scale=scale), self.assertRaises(ValueError):
                displays.validate({"output": "eDP-1", "scale": scale}, [self.monitor])

    def test_unknown_output_and_mode(self):
        for payload in [{"output": "bad"}, {"output": "eDP-1", "mode": "9999x9999"}]:
            with self.assertRaises(ValueError):
                displays.validate(payload, [self.monitor])

    def test_layout_swaps_outputs_without_validating_old_positions(self):
        other = {**self.monitor, "name": "DP-1", "x": 1920}
        proposal = {"layout": [{"output": "eDP-1", "x": 1920}, {"output": "DP-1", "x": 0}]}
        checked = displays.validate_layout(proposal, [self.monitor, other])
        self.assertEqual([item["x"] for item in checked], [1920, 0])

    def test_layout_rejects_all_disabled_and_overlapping(self):
        other = {**self.monitor, "name": "DP-1", "x": 1920}
        for proposal in [
            {"layout": [{"output": "eDP-1", "disabled": True}, {"output": "DP-1", "disabled": True}]},
            {"layout": [{"output": "eDP-1", "x": 0}, {"output": "DP-1", "x": 100}]},
            {"layout": [{"output": "eDP-1"}, {"output": "eDP-1"}]},
            {"layout": []},
        ]:
            with self.subTest(proposal=proposal), self.assertRaises(ValueError):
                displays.validate_layout(proposal, [self.monitor, other])

    def test_preferred_scale_uses_preferred_resolution(self):
        monitor = {**self.monitor, "availableModes": ["2560x1440@60.00Hz"]}
        with self.assertRaises(ValueError):
            displays.validate({"output": "eDP-1", "mode": "preferred", "scale": 1.5}, [monitor])

    def test_current_custom_mode_is_preserved_without_accepting_arbitrary_modes(self):
        monitor = {**self.monitor, "width": 1280, "height": 720, "refreshRate": 60}
        current = displays.validate({"output": "eDP-1", "mode": "1280x720@60"}, [monitor])
        self.assertEqual(current["mode"], "1280x720@60")
        for mode in ["1280x720@75", "1280x720@60;os.execute('false')"]:
            with self.assertRaises(ValueError):
                displays.validate({"output": "eDP-1", "mode": mode}, [monitor])

    def test_shortcut_normalization(self):
        self.assertEqual(shortcuts.normalize("ctrl + super + F12"), "SUPER + CTRL + F12")
        for key in ["SUPER + SUPER + Q", "SUPER + Q; reboot", "SUPER + ", "META + Q"]:
            with self.assertRaises(ValueError):
                shortcuts.normalize(key)

    def test_shortcut_preserves_lua_and_line_endings(self):
        source = 'local mainMod = "SUPER"\r\nhl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("kitty")) -- Terminal\r\nfor i=1,10 do hl.bind(mainMod .. key, hl.dsp.focus({workspace=i})) end\r\n'
        entry = shortcuts.parse(source)[0]
        changed = shortcuts.replace_key(source, entry["id"], "SUPER + CTRL + F12")
        self.assertIn('hl.dsp.exec_cmd("kitty")) -- Terminal\r\n', changed)
        self.assertEqual(changed.count("\r\n"), source.count("\r\n"))
        restored = shortcuts.replace_key(changed, entry["id"], entry["key"], entry["expression"])
        self.assertEqual(restored, source)

    def test_shortcut_reload_failure_restores_original(self):
        original = b'local mainMod = "SUPER"\r\nhl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("kitty")) -- Terminal\r\n'
        identifier = shortcuts.parse(original.decode())[0]["id"]
        reloads = []
        def fake_run(args):
            if args[:2] == ["hyprctl", "binds"]:
                return "[]"
            if args[:2] == ["hyprctl", "reload"]:
                reloads.append(True)
                if len(reloads) == 1:
                    raise TimeoutError("reload timed out")
            return ""
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "keybinds.lua"
            source.write_bytes(original)
            with patch.object(shortcuts, "SOURCE", source), patch.object(shortcuts, "STATE_HOME", Path(directory)), \
                    patch.object(shortcuts, "lock", return_value=nullcontext()), \
                    patch.object(shortcuts, "state", return_value={}), patch.object(shortcuts, "run", side_effect=fake_run):
                with self.assertRaisesRegex(RuntimeError, "Original binding restored"):
                    shortcuts.apply({"id": identifier, "key": "SUPER + CTRL + F12"})
            self.assertEqual(source.read_bytes(), original)
            self.assertEqual(len(reloads), 2)

    def test_system_unmount_rejected_before_authorization(self):
        device = {"path": "/dev/test", "canUnmount": False, "canMount": False, "mountpoints": ["/"]}
        with patch.object(storage, "get", return_value={"devices": [device]}), patch.object(storage, "ensure_auth_agent") as auth:
            with self.assertRaises(ValueError):
                storage.action({"path": "/dev/test"}, "unmount")
            auth.assert_not_called()

    def test_bad_user_name_rejected_before_authorization(self):
        with patch.object(users, "get", return_value={"users": [{"uid": 1000}]}), patch.object(users, "ensure_auth_agent") as auth:
            with self.assertRaises(ValueError):
                users.rename({"uid": 1000, "fullName": "A\nB"})
            auth.assert_not_called()

    def test_thinkpad_detection(self):
        cases = [
            ("LENOVO", "20FXS06700", "ThinkPad T460p", "ThinkPad T460p", True),
            ("IBM", "ThinkPad T42", "", "", True),
            ("lenovo", "20XX", "thinkpad x1", "", True),
            ("LENOVO", "IdeaPad", "Yoga", "", False),
            ("ASUSTeK", "ThinkPad", "", "", False),
            ("", "", "", "", False),
        ]
        for vendor, name, version, family, expected in cases:
            data = dict(zip(("sys_vendor", "product_name", "product_version", "product_family"), (vendor, name, version, family)))
            with self.subTest(data=data), patch.object(illumination, "read", side_effect=lambda path, default="": data.get(path.name, default)):
                self.assertEqual(illumination.is_thinkpad(), expected)

    def test_non_thinkpad_has_no_lighting_controls_or_writes(self):
        with patch.object(illumination, "is_thinkpad", return_value=False), patch.object(illumination, "run") as command:
            self.assertEqual(illumination.get(), {"isThinkPad": False, "devices": []})
            with self.assertRaisesRegex(ValueError, "unavailable"):
                illumination.apply({"id": "tpacpi::kbd_backlight", "value": 1})
            command.assert_not_called()

    def test_thinkpad_without_lighting_has_no_devices(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(illumination, "is_thinkpad", return_value=True), \
                patch.object(illumination, "Path", return_value=Path(directory)):
            self.assertEqual(illumination.get(), {"isThinkPad": True, "devices": []})


if __name__ == "__main__":
    unittest.main()
