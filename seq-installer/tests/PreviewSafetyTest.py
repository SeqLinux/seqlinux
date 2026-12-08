"""Static guardrails for a preview-only artifact; not an OS security sandbox."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


class PreviewSafetyTest(unittest.TestCase):
    def test_production_qml_imports_are_local_or_qt_ui_only(self):
        allowed = {"QtQml", "QtQml.Models", "QtQuick", "QtQuick.Controls", "QtQuick.Layouts", "QtQuick.Window"}
        for path in ROOT.rglob("*.qml"):
            if "tests" in path.parts:
                continue
            for imported in re.findall(r"^import\s+(\S+)", path.read_text(), re.MULTILINE):
                with self.subTest(path=path, imported=imported):
                    self.assertTrue(imported.startswith('"') or imported in allowed)

    def test_no_settings_process_network_or_external_action_api(self):
        for path in sorted(ROOT.rglob("*.qml")) + sorted(ROOT.rglob("*.js")):
            if "tests" in path.parts:
                continue
            source = re.sub(r"//[^\n]*", "", path.read_text())
            with self.subTest(path=path):
                self.assertNotRegex(source, r"\b(?:Process|Settings|WebSocket|FileView)\s*\{")
                self.assertNotRegex(source, r"\b(?:Qt\.openUrlExternally|XMLHttpRequest|execDetached)\s*\(")

    def test_launcher_refuses_root_and_accepts_no_mode_flags(self):
        launcher = (ROOT / "preview").read_text()
        self.assertIn('"$EUID" -eq 0', launcher)
        self.assertIn('"$#" -ne 0', launcher)
        self.assertIn('exec /usr/lib/qt6/bin/qml "$installer_dir/Main.qml"', launcher)
        self.assertNotRegex(launcher, r"(?m)^\s*(?:sudo|pkexec|pacstrap|mkfs|parted|sfdisk)\b")

    def test_assets_are_local(self):
        assets = ROOT / "assets"
        for asset in assets.iterdir():
            self.assertTrue(asset.is_file())
            self.assertFalse(asset.is_symlink())
            if asset.name == "misty-valleys.png":
                self.assertEqual(asset.read_bytes()[:8], bytes.fromhex("89504e470d0a1a0a"))
            else:
                self.assertEqual(asset.suffix, ".svg")
                self.assertNotRegex(asset.read_text(), r"""(?:href|xlink:href)=['"]https?://""")
        self.assertTrue((assets / "misty-valleys.png").is_file())


if __name__ == "__main__":
    unittest.main()
