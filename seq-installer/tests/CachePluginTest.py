"""Archive-cache tests use invented bytes; no ALPM installation is invoked."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("seq_cache_plugin", ROOT / "engine/cache_plugin.py")
PLUGIN = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PLUGIN)


class CachePluginTest(unittest.TestCase):
    def test_copy_only_archives_without_overwriting_existing_cache(self):
        with tempfile.TemporaryDirectory(prefix="seq-cache-test-") as temporary:
            root = Path(temporary)
            source, target = root / "source", root / "target"
            source.mkdir()
            target.mkdir()
            (source / "fixture-1-1-any.pkg.tar.zst").write_bytes(b"NOT A REAL PACKAGE")
            (source / "fixture-1-1-any.pkg.tar.zst.sig").write_bytes(b"NOT A REAL SIGNATURE")
            (source / "private.txt").write_text("Do not copy arbitrary files")
            self.assertEqual(PLUGIN.seed(source, target, require_mount=False), 2)
            self.assertFalse((target / "var/cache/pacman/pkg/private.txt").exists())
            (source / "fixture-1-1-any.pkg.tar.zst").write_bytes(b"CHANGED")
            self.assertEqual(PLUGIN.seed(source, target, require_mount=False), 0)
            self.assertEqual((target / "var/cache/pacman/pkg/fixture-1-1-any.pkg.tar.zst").read_bytes(), b"NOT A REAL PACKAGE")

    def test_refuse_unmounted_target(self):
        with tempfile.TemporaryDirectory(prefix="seq-cache-test-") as temporary:
            source = Path(temporary) / "source"
            source.mkdir()
            with self.assertRaisesRegex(RuntimeError, "mounted"):
                PLUGIN.seed(source, Path(temporary) / "target")

    def test_refuse_source_and_target_symlinks(self):
        with tempfile.TemporaryDirectory(prefix="seq-cache-test-") as temporary:
            root = Path(temporary)
            source, target = root / "source", root / "target"
            source.mkdir()
            target.mkdir()
            outside = root / "outside"
            outside.write_text("OUTSIDE FIXTURE")
            (source / "bad-1-1.pkg.tar.zst").symlink_to(outside)
            with self.assertRaisesRegex(RuntimeError, "file type"):
                PLUGIN.seed(source, target, require_mount=False)
            (source / "bad-1-1.pkg.tar.zst").unlink()
            (source / "fixture-1-1.pkg.tar.zst").write_bytes(b"FIXTURE")
            (target / "var/cache/pacman/pkg/fixture-1-1.pkg.tar.zst").symlink_to(outside)
            with self.assertRaisesRegex(RuntimeError, "symlink"):
                PLUGIN.seed(source, target, require_mount=False)
