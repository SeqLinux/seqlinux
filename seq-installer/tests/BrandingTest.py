"""Verify branding does not alter boot parameters or follow live-root symlinks."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine"))
from branding import apply_identity, brand_boot, write_file

RELEASE = {"name": "SeqLinux", "id": "seqlinux", "version": "0.1.0",
           "build": "test", "channel": "development"}


class BrandingTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="seq-branding-")
        self.root = Path(self.temporary.name) / "target"
        self.root.mkdir()

    def tearDown(self):
        self.temporary.cleanup()

    def test_absolute_release_symlink_does_not_modify_external_file(self):
        outside = Path(self.temporary.name) / "live-release"
        outside.write_text("LIVE SENTINEL")
        (self.root / "etc").mkdir()
        (self.root / "etc/os-release").symlink_to(outside)
        apply_identity(self.root, RELEASE)
        self.assertEqual(outside.read_text(), "LIVE SENTINEL")
        self.assertFalse((self.root / "etc/os-release").is_symlink())
        self.assertEqual((self.root / "etc/os-release").read_text(),
                         (self.root / "usr/lib/os-release").read_text())
        self.assertIn("ID_LIKE=arch", (self.root / "etc/os-release").read_text())
        self.assertNotIn("VM Test", (self.root / "etc/os-release").read_text())

    def test_kernel_args_and_other_operating_systems_are_preserved(self):
        body = "title Arch Linux\nlinux /vmlinuz-linux\ninitrd /initramfs-linux.img\noptions root=UUID=fixture rw quiet\n"
        write_file(self.root, "boot/loader/entries/linux.conf", body)
        write_file(self.root, "boot/loader/entries/fallback.conf", body.replace("linux.img", "linux-fallback.img"))
        windows = "title Windows\nefi /EFI/Microsoft/Boot/bootmgfw.efi\n"
        write_file(self.root, "boot/loader/entries/windows.conf", windows)
        write_file(self.root, "boot/loader/loader.conf", "default linux.conf\ntimeout 10\nauto-firmware yes\n")
        self.assertTrue(brand_boot(self.root))
        entry = self.root / "boot/loader/entries/linux.conf"
        self.assertIn("title SeqLinux\n", entry.read_text())
        for line in body.splitlines()[1:]:
            self.assertIn(line + "\n", entry.read_text())
        self.assertIn("title SeqLinux (fallback)", (entry.parent / "fallback.conf").read_text())
        self.assertEqual((entry.parent / "windows.conf").read_text(), windows)
        first = entry.read_text()
        brand_boot(self.root)
        self.assertEqual(entry.read_text(), first)
        self.assertIn("default linux.conf", (self.root / "boot/loader/loader.conf").read_text())
        self.assertIn("auto-firmware no", (self.root / "boot/loader/loader.conf").read_text())

    def test_absent_efi_mount_is_not_fabricated(self):
        self.assertFalse(brand_boot(self.root))
        self.assertFalse((self.root / "boot").exists())

    def test_grub_branding_preserves_kernel_arguments_and_selects_installed_loader(self):
        write_file(self.root, "boot/grub/grub.cfg", "menuentry 'Arch Linux' {}\n")
        write_file(self.root, "usr/share/seqlinux/branding/bootloader", "grub\n")
        write_file(self.root, "etc/default/grub", 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"\nGRUB_DISTRIBUTOR="Arch"\n')
        (self.root / "boot/loader/entries").mkdir(parents=True)
        self.assertTrue(brand_boot(self.root))
        config = (self.root / "etc/default/grub").read_text()
        self.assertIn('GRUB_DISTRIBUTOR="SeqLinux"', config)
        self.assertIn('GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"', config)
        self.assertFalse((self.root / "boot/loader/loader.conf").exists())
        brand_boot(self.root)
        self.assertEqual((self.root / "etc/default/grub").read_text(), config)

    def test_parent_symlink_escape_is_rejected(self):
        (self.root / "etc").symlink_to(self.root.parent)
        with self.assertRaises(ValueError):
            apply_identity(self.root, RELEASE)


if __name__ == "__main__":
    unittest.main()
