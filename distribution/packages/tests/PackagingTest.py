"""Unprivileged tests: source packaging, migration, terminal defaults and uploads."""
import importlib.machinery
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parents[1]
ROOT = HERE.parents[1]


def module(name, path):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    spec = importlib.util.spec_from_loader(name, loader)
    result = importlib.util.module_from_spec(spec)
    loader.exec_module(result)
    return result


prepare = module("package_prepare", HERE / "prepare.py")
migration = module("shell_migrate", HERE / "seqshell-migrate")
publish = module("repo_publish", HERE / "publish.py")
activation = module("repo_activate", HERE / "server/activate.py")
keyring = module("prepare_keyring", HERE / "prepare_keyring.py")


class PackagingTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="seq-packaging-test-")
        self.addCleanup(self.temporary.cleanup)
        self.path = Path(self.temporary.name)

    def test_snapshot_has_no_user_paths_and_no_compiled_binaries(self):
        output = prepare.prepare(self.path / "build")
        for item in (output / "payload").rglob("*"):
            if item.is_file() and not item.is_symlink():
                content = item.read_bytes()
                self.assertFalse(content.startswith(b"\x7fELF"), item)
                self.assertNotIn(b"/home/SeqLinux", content, item)
        self.assertIn("sha256sums=('", (output / "PKGBUILD").read_text())

    def test_never_overwrite_build(self):
        with self.assertRaises(ValueError):
            prepare.prepare(self.path)

    def test_license_and_scope_are_shipped_without_relicensing_artwork(self):
        output = prepare.prepare(self.path / "licensed-build")
        for name in ("seqshell", "seqlinux-branding", "seqlinux-terminal"):
            directory = output / "payload" / name / "usr/share/licenses" / name
            self.assertEqual((directory / "LICENSE").read_bytes(), (ROOT / "LICENSE").read_bytes())
            self.assertEqual((directory / "LICENSE-STATUS.md").read_bytes(),
                             (ROOT / "LICENSE-STATUS.md").read_bytes())
            self.assertIn("GPL-3.0-only", (directory / "NOTICE").read_text())
            self.assertNotIn("no top-level", (directory / "NOTICE").read_text())
        self.assertIn("license=('GPL-3.0-only' 'custom:SeqLinux-artwork')", (output / "PKGBUILD").read_text())
        manifest = json.loads((output / "source-manifest.json").read_text())
        self.assertTrue(manifest["licenseReviewRequired"])

    def test_system_qml_and_services_are_updatable_not_home_copies(self):
        output = prepare.prepare(self.path / "build") / "payload/seqshell"
        self.assertEqual((output / "etc/xdg/quickshell/seqlinux").readlink(), Path("/usr/share/quickshell/seqlinux"))
        service = (output / "usr/lib/systemd/user/seqshell.service").read_text()
        self.assertNotIn("%h", service)
        self.assertNotIn("[Install]", service)
        self.assertIn("ExecCondition=/usr/bin/seqshell-session check", service)
        self.assertFalse((output / "etc/skel/.config/quickshell").exists())

    def test_branding_does_not_change_sddm_boot_or_os_identity(self):
        output = prepare.prepare(self.path / "build") / "payload/seqlinux-branding"
        for name in ("etc/os-release", "usr/lib/os-release", "etc/sddm.conf.d", "boot", "usr/share/libalpm/hooks"):
            self.assertFalse((output / name).exists())
        config = output / "etc/xdg/fastfetch/config.jsonc"
        self.assertEqual(config.read_text(), json.dumps(json.loads(config.read_text()), indent=4) + "\n")

    def test_terminal_has_no_automatic_system_upgrade_or_remote_scripts(self):
        text = (ROOT / "distribution/terminal/bashrc").read_text()
        self.assertNotIn("sudo", text)
        self.assertNotIn("curl", text)
        self.assertIn("terminal-no-fetch", text)
        self.assertIn("STARSHIP_SHELL", text)
        subprocess.run(["bash", "-n", str(ROOT / "distribution/terminal/bashrc")], check=True)

    def fixture(self):
        home, system = self.path / "home", self.path / "system"
        config = home / ".config"
        for path in ("usr/share/quickshell/seqlinux/shell.qml", "usr/share/quickshell/seq-lock/shell.qml",
                     "usr/lib/systemd/user/seqshell.service", *("usr/bin/" + name for name in migration.HELPERS)):
            item = system / path
            item.parent.mkdir(parents=True, exist_ok=True)
            item.write_text("fixture")
        old = config / "quickshell/seqlinux/shell.qml"
        old.parent.mkdir(parents=True)
        old.write_text("old custom code")
        settings = config / "seqlinux/seqshell.ini"
        settings.parent.mkdir(parents=True)
        settings.write_text("personal settings")
        return home, config, system, old, settings

    def test_migration_dry_run_changes_nothing(self):
        home, config, system, old, _ = self.fixture()
        rows = migration.migrate(home, config, system=system)
        self.assertEqual(len(rows), 8)
        self.assertEqual(old.read_text(), "old custom code")
        self.assertFalse((home / ".local/state").exists())

    def test_migration_backs_up_code_but_preserves_settings(self):
        home, config, system, old, settings = self.fixture()
        with patch.object(migration.subprocess, "run", return_value=subprocess.CompletedProcess([], 1)):
            backup = Path(migration.migrate(home, config, True, system))
        self.assertEqual((backup / ".config/quickshell/seqlinux/shell.qml").read_text(), "old custom code")
        self.assertFalse(old.exists())
        self.assertEqual(settings.read_text(), "personal settings")
        self.assertEqual(backup.stat().st_mode & 0o777, 0o700)
        self.assertEqual((home / ".local/bin/seq-lock").readlink(), Path("/usr/bin/seq-lock"))

    def test_migration_refuses_any_running_quickshell(self):
        home, config, system, old, _ = self.fixture()
        with patch.object(migration.subprocess, "run", return_value=subprocess.CompletedProcess([], 0)):
            with self.assertRaisesRegex(ValueError, "Close all"):
                migration.migrate(home, config, True, system)
        self.assertTrue(old.exists())

    def test_migration_refuses_config_outside_home(self):
        home, _, system, _, _ = self.fixture()
        with self.assertRaises(ValueError):
            migration.plan(home, self.path / "external", system)

    def test_publish_requires_full_key_and_new_directory(self):
        with self.assertRaises(ValueError):
            publish.publish(self.path / "output", [], "DEADBEEF")
        with self.assertRaises(ValueError):
            publish.publish(self.path, [], "A" * 40)

    def test_upload_names_cannot_escape_release_directory(self):
        for name in ("../escape", "/tmp/escape", ".", "..", "a/b"):
            with self.assertRaises(ValueError):
                activation.activate(self.path, self.path, name, self.path / "key")

    def test_private_key_and_mismatched_fingerprint_are_refused(self):
        private = self.path / "private.asc"
        private.write_text("-----BEGIN PGP PRIVATE KEY BLOCK-----")
        with self.assertRaises(ValueError):
            keyring.prepare(self.path / "result", private, "A" * 40)


if __name__ == "__main__":
    unittest.main()
