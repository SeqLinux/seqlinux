"""Check first-login wallpaper defaults without contacting a live compositor."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "seqlinux/backend"))
import wallpapers


class WallpaperDefaultsTest(unittest.TestCase):
    def test_packaged_default_is_temporary_and_does_not_replace_preferences(self):
        with patch.object(wallpapers, "state", return_value={}), \
                patch.object(Path, "is_file", return_value=True), \
                patch.object(wallpapers, "apply") as apply:
            wallpapers.restore()
            apply.assert_called_once_with({"path": "/usr/share/backgrounds/seqlinux/default.png"}, persist=False)

    def test_existing_wallpaper_wins(self):
        saved = {"all": {"path": "/test/custom.png"}}
        with patch.object(wallpapers, "state", return_value={"wallpapers": saved}), \
                patch.object(wallpapers, "run", return_value=""), \
                patch.object(wallpapers, "apply") as apply:
            wallpapers.restore()
            apply.assert_called_once_with(saved["all"], persist=False)

    def test_missing_packaged_default_is_not_an_error_on_other_distributions(self):
        with patch.object(wallpapers, "state", return_value={}), \
                patch.object(Path, "is_file", return_value=False), \
                patch.object(wallpapers, "apply") as apply:
            wallpapers.restore()
            apply.assert_not_called()


if __name__ == "__main__":
    unittest.main()
