"""Exercise target checks using temporary directory fixtures, never an OS root."""
from pathlib import Path
import sys
import tempfile
import unittest
import json
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "engine"))
from policy import Refused
from provision import account, apply_defaults, verify_boot, verify_permissions, within, write


class ProvisionTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="seq-provision-test-")
        self.root = Path(self.temporary.name) / "target"
        self.root.mkdir()

    def tearDown(self):
        self.temporary.cleanup()

    def seed_account(self, password="$y$fixture-only"):
        write(self.root, "etc/passwd", "root:x:0:0:root:/root:/bin/bash\nalex:x:1000:1000::/home/alex:/bin/bash\n")
        write(self.root, "etc/shadow", "root:!*:::::::\nalex:" + password + ":12345::::::\n", 0o600)

    def test_never_follow_a_symlink_outside_target(self):
        (self.root / "escape").symlink_to(self.root.parent)
        with self.assertRaises(Refused):
            within(self.root, "escape/should-not-exist")
        with self.assertRaises(Refused):
            write(self.root, "../should-not-exist", "bad")

    def test_account_and_password_must_really_exist(self):
        self.seed_account()
        self.assertEqual(account(self.root, "alex"), (1000, 1000, "home/alex"))
        with self.assertRaises(Refused):
            account(self.root, "root")
        with self.assertRaises(Refused):
            account(self.root, "unknown")
        self.seed_account(password="!")
        with self.assertRaises(Refused):
            account(self.root, "alex")

    def test_missing_boot_files_cannot_be_reported_as_success(self):
        with self.assertRaises(Refused):
            verify_boot(self.root)
        for relative in ("boot/vmlinuz-linux", "boot/initramfs-linux.img", "boot/EFI/BOOT/BOOTX64.EFI",
                         "boot/loader/entries/linux.conf"):
            write(self.root, relative, "TEST FIXTURE ONLY\n")
        write(self.root, "etc/locale.conf", "LANG=en_US.UTF-8\n")
        write(self.root, "etc/fstab", "UUID=test / ext4 defaults 0 1\n")
        with self.assertRaises(Refused):
            verify_boot(self.root)
        write(self.root, "etc/fstab", "UUID=test / ext4 defaults 0 1\nUUID=efi /boot vfat defaults 0 2\n")
        verify_boot(self.root)

    def test_plasma_only_has_no_seqshell_and_no_live_privileges(self):
        self.seed_account()
        payload = Path(self.temporary.name) / "payload"
        (payload / "skel").mkdir(parents=True)
        (payload / "common-skel").mkdir()
        (payload / "branding/system").mkdir(parents=True)
        (payload / "branding/release.json").write_text(json.dumps({
            "name": "SeqLinux", "id": "seqlinux", "version": "0.1.0",
            "build": "test", "channel": "development"}))
        write(self.root, "boot/loader/entries/linux.conf", "title Arch Linux\nlinux /vmlinuz-linux\n")
        write(self.root, "usr/share/wayland-sessions/plasma.desktop", "[Desktop Entry]\nName=Plasma\n")
        choices = {"username":"alex", "desktop":"plasma", "primaryKeyboard":"us",
                   "secondaryKeyboard":"ru", "automaticLogin":False}
        with patch("provision.os.chown"):
            apply_defaults(self.root, payload, choices)
        self.assertFalse((self.root / "home/alex/.config/quickshell").exists())
        self.assertEqual((self.root / "etc/locale.conf").read_text(), "LANG=en_US.UTF-8\n")
        self.assertIn("KEYMAP=us", (self.root / "etc/vconsole.conf").read_text())
        self.assertIn("LayoutList=us,ru", (self.root / "home/alex/.config/kxkbrc").read_text())
        self.assertIn("LayoutList=us,ru", (self.root / "etc/skel/.config/kxkbrc").read_text())
        self.assertNotIn("NOPASSWD", (self.root / "etc/sudoers.d/10-seqlinux-wheel").read_text())
        self.assertFalse((self.root / "etc/sddm.conf.d/30-seqlinux-autologin.conf").exists())
        self.assertEqual((self.root / "usr/local/share/seqlinux/wayland-sessions/plasma.desktop").readlink(),
                         Path("/usr/share/wayland-sessions/plasma.desktop"))

    def test_gnome_and_plasma_sessions_and_console_only_defaults(self):
        self.seed_account()
        payload = Path(self.temporary.name) / "payload"
        (payload / "common-skel").mkdir(parents=True)
        (payload / "branding/system").mkdir(parents=True)
        (payload / "branding/release.json").write_text(json.dumps({
            "name": "SeqLinux", "id": "seqlinux", "version": "0.1.0",
            "build": "test", "channel": "development"}))
        write(self.root, "boot/loader/entries/linux.conf", "title Arch Linux\nlinux /vmlinuz-linux\n")
        choices = {"username": "alex", "desktop": [], "primaryKeyboard": "us",
                   "secondaryKeyboard": "ru", "automaticLogin": False}
        with patch("provision.os.chown"):
            apply_defaults(self.root, payload, choices)
        self.assertFalse((self.root / "etc/sddm.conf.d").exists())
        self.assertTrue((self.root / "etc/sudoers.d/10-seqlinux-wheel").is_file())
        (self.root / "etc/sudoers.d/10-seqlinux-wheel").unlink()
        for session in ("gnome", "plasma"):
            write(self.root, f"usr/share/wayland-sessions/{session}.desktop", "[Desktop Entry]\n")
        with patch("provision.os.chown"):
            apply_defaults(self.root, payload, {**choices, "desktop": ["gnome", "plasma"], "automaticLogin": True})
        catalog = self.root / "usr/local/share/seqlinux/wayland-sessions"
        self.assertEqual({entry.name for entry in catalog.iterdir()}, {"gnome.desktop", "plasma.desktop"})
        self.assertIn("Session=plasma.desktop", (self.root / "etc/sddm.conf.d/30-seqlinux-autologin.conf").read_text())
        self.assertIn("[('xkb', 'us'), ('xkb', 'ru')]",
                      (self.root / "usr/share/glib-2.0/schemas/99-seqlinux-input.gschema.override").read_text())
        background = (self.root / "usr/share/glib-2.0/schemas/99-seqlinux-background.gschema.override").read_text()
        for key in ("picture-uri", "picture-uri-dark"):
            self.assertIn(f"{key}='file:///usr/share/backgrounds/seqlinux/default.png'", background)

    def test_private_worker_umask_cannot_leave_system_directories_inaccessible(self):
        for relative in ("etc", "usr", "var", "home", "tmp"):
            (self.root / relative).mkdir(mode=0o755)
        (self.root / "tmp").chmod(0o1777)
        verify_permissions(self.root)
        (self.root / "etc").chmod(0o700)
        with self.assertRaisesRegex(Refused, "permissions"):
            verify_permissions(self.root)
        (self.root / "etc").chmod(0o755)
        (self.root / "tmp").chmod(0o777)
        with self.assertRaisesRegex(Refused, "sticky"):
            verify_permissions(self.root)

    def test_fastfetch_header_uses_real_release_and_selected_desktop(self):
        self.seed_account()
        payload = Path(self.temporary.name) / "payload"
        (payload / "common-skel/.config/fastfetch").mkdir(parents=True)
        (payload / "branding/system").mkdir(parents=True)
        (payload / "branding/release.json").write_text(json.dumps({
            "name": "SeqLinux", "id": "seqlinux", "version": "0.1.0", "build": "test", "channel": "development"}))
        (payload / "common-skel/.config/fastfetch/config.jsonc").write_text(json.dumps({
            "modules": [{"type": "custom", "format": "old banner"}]}))
        write(self.root, "boot/loader/entries/linux.conf", "title Arch Linux\nlinux /vmlinuz-linux\n")
        write(self.root, "usr/share/wayland-sessions/plasma.desktop", "[Desktop Entry]\nName=Plasma\n")
        choices = {"username": "alex", "desktop": "plasma", "primaryKeyboard": "us",
                   "secondaryKeyboard": "", "automaticLogin": False}
        with patch("provision.os.chown"):
            apply_defaults(self.root, payload, choices)
        user_config = json.loads((self.root / "home/alex/.config/fastfetch/config.jsonc").read_text())
        self.assertEqual(user_config["modules"][0]["format"], "SeqLinux 0.1.0 · KDE Plasma")

    def test_only_reviewed_packaged_helper_links_are_allowed_in_fresh_homes(self):
        self.seed_account()
        payload = Path(self.temporary.name) / "payload"
        (payload / "common-skel").mkdir(parents=True)
        (payload / "branding/system").mkdir(parents=True)
        (payload / "skel").mkdir()
        (payload / "branding/release.json").write_text(json.dumps({
            "name": "SeqLinux", "id": "seqlinux", "version": "0.1.0", "build": "test", "channel": "development"}))
        write(self.root, "boot/loader/entries/linux.conf", "title Arch Linux\nlinux /vmlinuz-linux\n")
        write(self.root, "usr/share/wayland-sessions/plasma.desktop", "[Desktop Entry]\nName=Plasma\n")
        helper = self.root / "etc/skel/.local/bin/seq-lock"
        helper.parent.mkdir(parents=True)
        helper.symlink_to("/usr/bin/seq-lock")
        choices = {"username": "alex", "desktop": "plasma", "primaryKeyboard": "us",
                   "secondaryKeyboard": "", "automaticLogin": False}
        with patch("provision.os.chown"), patch("provision.os.lchown") as ownership:
            apply_defaults(self.root, payload, choices)
            ownership.assert_called_once()
        self.assertEqual((self.root / "home/alex/.local/bin/seq-lock").readlink(), Path("/usr/bin/seq-lock"))
        # A second target uses the same fresh fixture, with an unreviewed link.
        (self.root / "home/alex/.local/bin/seq-lock").unlink()
        (self.root / "etc/skel/.local/bin/bad-link").symlink_to("/etc/shadow")
        for entry in (self.root / "usr/local/share/seqlinux/wayland-sessions").iterdir():
            entry.unlink()
        with patch("provision.os.chown"), patch("provision.os.lchown"):
            with self.assertRaisesRegex(Refused, "Unexpected symlink"):
                apply_defaults(self.root, payload, choices)

    def test_systemd_read_only_root_mode_is_valid_but_unsafe_modes_are_not(self):
        for relative in ("etc", "usr", "var", "home", "tmp"):
            (self.root / relative).mkdir(mode=0o755)
        (self.root / "tmp").chmod(0o1777)
        self.root.chmod(0o555)
        verify_permissions(self.root)
        for mode in (0o777, 0o700, 0o550):
            self.root.chmod(mode)
            with self.assertRaisesRegex(Refused, "permissions"):
                verify_permissions(self.root)
        self.root.chmod(0o755)


if __name__ == "__main__":
    unittest.main()
