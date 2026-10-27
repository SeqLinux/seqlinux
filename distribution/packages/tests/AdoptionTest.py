"""Legacy adoption accepts exact known files, never arbitrary overwrites."""
import importlib.util
import io
from pathlib import Path
import tarfile
import tempfile
import unittest

HERE = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("legacy_adoption", HERE / "adopt_legacy.py")
adoption = importlib.util.module_from_spec(spec)
spec.loader.exec_module(adoption)


class AdoptionTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="seq-adoption-test-")
        self.addCleanup(self.temporary.cleanup)
        self.path = Path(self.temporary.name)
        self.root = self.path / "root"
        self.root.mkdir()
        self.archive = self.path / "seqshell-fixture.pkg.tar.zst"

    def package(self, rows, name="seqshell"):
        with tarfile.open(self.archive, "w:gz") as output:
            for path, value in {".PKGINFO": "pkgname = " + name + "\n", **rows}.items():
                info = tarfile.TarInfo(path)
                if isinstance(value, tuple):
                    info.type = tarfile.SYMTYPE
                    info.linkname = value[0]
                    output.addfile(info)
                else:
                    content = value.encode()
                    info.size = len(content)
                    output.addfile(info, io.BytesIO(content))

    def existing(self, path, content):
        result = self.root / path
        result.parent.mkdir(parents=True, exist_ok=True)
        result.write_text(content)
        return result

    def test_exact_file_is_backed_up_and_not_deleted(self):
        self.package({"usr/bin/seq-render": "same"})
        existing = self.existing("usr/bin/seq-render", "same")
        backup = Path(adoption.adopt(self.root, [self.archive], True, lambda _: ""))
        self.assertFalse(existing.exists())
        self.assertEqual((backup / "usr/bin/seq-render").read_text(), "same")
        self.assertEqual(backup.stat().st_mode & 0o777, 0o700)

    def test_modified_file_refused_without_changes(self):
        self.package({"usr/bin/seq-render": "new"})
        existing = self.existing("usr/bin/seq-render", "personal")
        with self.assertRaisesRegex(ValueError, "Modified"):
            adoption.adopt(self.root, [self.archive], True, lambda _: "")
        self.assertEqual(existing.read_text(), "personal")

    def test_file_owned_by_another_package_is_never_moved(self):
        self.package({"usr/bin/seq-render": "same"})
        existing = self.existing("usr/bin/seq-render", "same")
        with self.assertRaisesRegex(ValueError, "another package"):
            adoption.adopt(self.root, [self.archive], True, lambda _: "another-package")
        self.assertTrue(existing.exists())

    def test_old_skel_script_can_become_reviewed_compatibility_link(self):
        self.package({"usr/bin/seq-render": "same", "etc/skel/.local/bin/seq-render": ("/usr/bin/seq-render",)})
        existing = self.existing("etc/skel/.local/bin/seq-render", "same")
        self.assertEqual(adoption.adopt(self.root, [self.archive], owner=lambda _: ""), ["etc/skel/.local/bin/seq-render"])
        self.assertEqual(existing.read_text(), "same")

    def test_different_skel_script_is_preserved(self):
        self.package({"usr/bin/seq-render": "new", "etc/skel/.local/bin/seq-render": ("/usr/bin/seq-render",)})
        existing = self.existing("etc/skel/.local/bin/seq-render", "personal")
        with self.assertRaises(ValueError):
            adoption.adopt(self.root, [self.archive], True, lambda _: "")
        self.assertEqual(existing.read_text(), "personal")

    def test_unrelated_package_and_path_escape_are_refused(self):
        self.package({}, name="other")
        with self.assertRaises(ValueError):
            adoption.adopt(self.root, [self.archive], owner=lambda _: "")
        self.package({"../escape": "bad"})
        with self.assertRaises(ValueError):
            adoption.adopt(self.root, [self.archive], owner=lambda _: "")

    def test_old_skel_qml_is_backed_up_for_future_users(self):
        self.package({"usr/share/quickshell/seqlinux/shell.qml": "same"})
        existing = self.existing("etc/skel/.config/quickshell/seqlinux/shell.qml", "same")
        backup = Path(adoption.adopt(self.root, [self.archive], True, lambda _: ""))
        self.assertFalse(existing.exists())
        self.assertEqual((backup / "etc/skel/.config/quickshell/seqlinux/shell.qml").read_text(), "same")

    def test_modified_skel_qml_is_never_moved(self):
        self.package({"usr/share/quickshell/seqlinux/shell.qml": "same"})
        existing = self.existing("etc/skel/.config/quickshell/seqlinux/shell.qml", "personal")
        with self.assertRaisesRegex(ValueError, "Modified legacy"):
            adoption.adopt(self.root, [self.archive], True, lambda _: "")
        self.assertEqual(existing.read_text(), "personal")


if __name__ == "__main__":
    unittest.main()
