"""Verify ISO repository trust and target commands without touching an OS root."""
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "seq-installer/engine"))
import repository


class RepositoryTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="seq-iso-repository-")
        self.addCleanup(self.temporary.cleanup)
        self.path = Path(self.temporary.name)
        self.source = ROOT / "distribution/repository"
        self.config = json.loads((self.source / "config.json").read_text())
        self.snapshot = Path(os.environ.get("SEQLINUX_RELEASE_FIXTURE", ROOT / "outputs" / self.config["snapshot"]))
        if not self.snapshot.is_dir():
            message = "Signed-release tests require the separately supplied signed release snapshot"
            if os.environ.get("SEQLINUX_REQUIRE_RELEASE_FIXTURE") == "1":
                raise RuntimeError(message)
            self.skipTest(message)

    def verify(self, snapshot=None, fingerprint=None):
        return repository.verify(snapshot or self.snapshot, self.source / "seqlinux-release.asc",
                                 fingerprint or self.config["fingerprint"])

    def test_real_release_contains_exactly_four_signed_components(self):
        self.assertEqual(set(self.verify()), set(repository.COMPONENTS))

    def test_wrong_pinned_identity_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "pinned"):
            self.verify(fingerprint="A" * 40)

    def test_tampered_archive_is_rejected(self):
        target = self.path / "release"
        shutil.copytree(self.snapshot, target)
        next(target.glob("seqshell-*.pkg.tar.zst")).write_bytes(b"tampered")
        with self.assertRaisesRegex(ValueError, "checksum"):
            self.verify(target)

    def test_symlinked_package_is_rejected(self):
        target = self.path / "release"
        shutil.copytree(self.snapshot, target)
        archive = next(target.glob("seqshell-*.pkg.tar.zst"))
        archive.unlink()
        archive.symlink_to(self.snapshot / archive.name)
        with self.assertRaisesRegex(ValueError, "regular"):
            self.verify(target)

    def test_target_installs_owned_packages_then_enables_required_signatures(self):
        desktops = ("seq", "both", "hyprland", "plasma", "hyprland-plasma", ["seq", "gnome"], ["gnome"], [])
        for index, desktop in enumerate(desktops):
            with self.subTest(desktop=desktop):
                target = self.path / str(index)
                (target / "etc").mkdir(parents=True)
                (target / "etc/pacman.conf").write_text("[options]\nArchitecture = auto\n[core]\nServer = https://example.invalid\n")
                payload = self.path / f"{index}-payload"
                shutil.copytree(self.source, payload / "repository")
                shutil.copytree(self.snapshot, payload / "repository/release")
                calls = []
                repository.install(target, payload, desktop, lambda args, log: calls.append(args), io.StringIO())
                transaction = calls[0]
                self.assertIn("--gpgdir", transaction)
                self.assertNotIn("--overwrite", transaction)
                self.assertEqual(any("/seqshell-" in arg for arg in transaction), desktop in ("seq", "both", ["seq", "gnome"]))
                self.assertEqual(any("/seqlinux-terminal-" in arg for arg in transaction), bool(desktop))
                channel = (target / "etc/pacman.d/seqlinux.conf").read_text()
                self.assertIn("SigLevel = Required TrustedOnly", channel)
                self.assertIn(self.config["server"], channel)
                self.assertIn("Include = /etc/pacman.d/seqlinux.conf", (target / "etc/pacman.conf").read_text())


if __name__ == "__main__":
    unittest.main()
