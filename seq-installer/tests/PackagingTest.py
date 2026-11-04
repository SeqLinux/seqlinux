"""Check generated ISO content without privileges, package installation or boot."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import subprocess
import json
import os

REPO = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("seq_prepare_iso", REPO / "distribution/prepare_iso.py")
BUILDER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(BUILDER)


class PackagingTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        config = json.loads((REPO / "distribution/repository/config.json").read_text())
        snapshot = Path(os.environ.get("SEQLINUX_RELEASE_FIXTURE", REPO / "outputs" / config["snapshot"]))
        if not snapshot.is_dir():
            message = "ISO staging tests require the separately supplied signed release snapshot"
            if os.environ.get("SEQLINUX_REQUIRE_RELEASE_FIXTURE") == "1":
                raise RuntimeError(message)
            raise unittest.SkipTest(message)
        (REPO / "work").mkdir(exist_ok=True)
        cls.temporary = tempfile.TemporaryDirectory(prefix="iso-package-test-", dir=REPO / "work")
        cls.container = Path(cls.temporary.name)
        binary = cls.container / "fake-binary"
        binary.write_bytes(b"TEST FIXTURE ONLY: never executed")
        cls.destination = cls.container / "output"
        with mock.patch.object(BUILDER, "validate_binary") as check:
            cls.profile = BUILDER.prepare(cls.destination, binary, repository_release=snapshot)
            check.assert_called_once_with(binary)
        cls.root = cls.profile / "airootfs"

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    def test_no_overwrite_of_existing_build_tree(self):
        with self.assertRaises(ValueError):
            BUILDER.prepare(self.destination, self.container / "fake-binary")

    def test_terminal_defaults_are_staged_without_changing_live_recovery_shell(self):
        payload = self.root / "usr/share/seqlinux/installer-defaults"
        self.assertIn("/usr/share/seqlinux/terminal/bashrc", (payload / "common-skel/.bashrc").read_text())
        self.assertFalse((payload / "branding/system/usr/bin/seq-terminal").exists())
        self.assertTrue(list((payload / "repository/release").glob("seqlinux-terminal-*.pkg.tar.zst")))
        self.assertNotIn("seq-terminal", (self.root / "etc/seq-installer/terminal.bashrc").read_text())

    def test_branding_payload_has_no_terminal_commands_or_symlinks(self):
        system = self.root / "usr/share/seqlinux/installer-defaults/branding/system"
        self.assertEqual([str(path) for path in system.rglob("*") if path.is_symlink()], [])
        for name in ("Update", "update", "SeqUpdate", "sequpdate", "seq-terminal"):
            self.assertFalse((system / "usr/bin" / name).exists(), name)
        self.assertFalse((system / "usr/share/seqlinux/terminal").exists())

    def test_reject_host_cpu_requirement_and_build_machine_rpath(self):
        fixture = self.container / "fake-binary"
        with mock.patch.object(BUILDER.subprocess, "run", return_value=
                               subprocess.CompletedProcess([], 0, "x86 ISA needed: x86-64-baseline, x86-64-v3")):
            with self.assertRaisesRegex(ValueError, "newer CPU"):
                BUILDER.validate_binary(fixture)
        with mock.patch.object(BUILDER.subprocess, "run", side_effect=[
                subprocess.CompletedProcess([], 0, "x86 ISA needed: x86-64-baseline"),
                subprocess.CompletedProcess([], 0, "RUNPATH /build/machine/usr/lib")]):
            with self.assertRaisesRegex(ValueError, "build-machine"):
                BUILDER.validate_binary(fixture)

    def test_clean_kiosk_not_a_clone_of_the_laptop(self):
        self.assertFalse((self.root / "etc/sudoers.d/10-seqlinux-live").exists())
        self.assertFalse((self.root / "etc/systemd/system/seq-live-setup.service").exists())
        self.assertFalse((self.root / "root/.ssh").exists())
        self.assertFalse((self.root / "etc/skel/.config/quickshell").exists())
        self.assertIn("seq-installer:!*:", (self.root / "etc/shadow").read_text())
        self.assertFalse((self.root / "etc/greetd/config.toml").exists())
        for tty in ("tty1", "tty2"):
            getty = self.root / f"etc/systemd/system/getty@{tty}.service.d/autologin.conf"
            self.assertIn("--autologin seq-installer", getty.read_text())
        self.assertIn("seq-installer-session", (self.root / "etc/skel/.bash_profile").read_text())
        self.assertEqual((self.root / "etc/systemd/system/systemd-firstboot.service").readlink(), Path("/dev/null"))

    def test_runtime_has_portable_mirrors_and_required_signatures(self):
        runtime = (self.root / "etc/pacman.conf").read_text()
        self.assertIn("SigLevel = Required DatabaseOptional", runtime)
        self.assertIn("Include = /etc/pacman.d/mirrorlist", runtime)
        self.assertNotIn(str(REPO), runtime)
        mirrors = (self.root / "etc/pacman.d/mirrorlist").read_text()
        self.assertEqual(mirrors.count("Server = https://"), 2)
        self.assertNotIn("cachyos-extra", runtime)
        self.assertNotIn("CacheDir = /var/cache/pacman", (self.profile / "pacman.conf").read_text())

    def test_limited_iso_authorization_not_generic_python_root(self):
        policy = (self.root / "usr/share/polkit-1/actions/org.seqlinux.installer.policy").read_text()
        rule = (self.root / "etc/polkit-1/rules.d/49-seq-installer.rules").read_text()
        self.assertIn("/usr/libexec/seq-installer-worker", policy)
        self.assertIn("/usr/libexec/seq-installer-inspect", policy)
        self.assertIn("org.seqlinux.installer.inspect", rule)
        inspector = self.root / "usr/libexec/seq-installer-inspect"
        self.assertTrue(inspector.stat().st_mode & 0o111)
        self.assertIn('[[ "$#" -eq 0 ]]', inspector.read_text())
        self.assertIn("/usr/share/seq-installer/engine/main.py inspect", inspector.read_text())
        self.assertNotIn("/usr/bin/python", policy)
        self.assertIn("subject.local && subject.active", rule)
        self.assertIn('subject.user === "seq-installer"', rule)
        self.assertFalse((self.root / "etc/sudoers.d").exists())

    def test_fixed_read_only_log_helper_is_packaged_and_authorized(self):
        helper = (self.root / "usr/libexec/seq-installer-log-reader").read_text()
        self.assertIn('[[ "$#" -eq 0 ]]', helper)
        self.assertIn("engine/main.py logs", helper)
        self.assertIn("python3 -I", helper)
        self.assertTrue((self.root / "usr/bin/seq-installer-logs").stat().st_mode & 0o111)
        policy = (self.root / "usr/share/polkit-1/actions/org.seqlinux.installer.policy").read_text()
        rules = (self.root / "etc/polkit-1/rules.d/49-seq-installer.rules").read_text()
        self.assertIn("org.seqlinux.installer.logs", policy)
        self.assertIn("/usr/libexec/seq-installer-log-reader", rules)
        self.assertNotIn("/usr/bin/tail", policy)
        self.assertNotIn("/usr/bin/bash", policy)

    def test_recovery_is_unprivileged_and_separate_from_worker(self):
        launch = (self.root / "usr/bin/seq-installer").read_text()
        self.assertIn("XDG_STATE_HOME", launch)
        self.assertNotIn("mkdir -p /run/seq-installer", launch)
        self.assertIn("QT_QUICK_BACKEND=software", launch)
        self.assertTrue((self.root / "usr/libexec/seq-installer-ui").is_file())
        for helper in ("seq-installer-terminal", "seq-installer-diagnostics", "seq-installer-recover"):
            self.assertTrue((self.root / "usr/bin" / helper).stat().st_mode & 0o111)
            self.assertIn(f'["/usr/bin/{helper}"]="0:0:755"',
                          (self.profile / "profiledef.sh").read_text())
        kiosk = (self.root / "etc/seq-installer/hyprland.lua").read_text()
        self.assertIn("SUPER + Q", kiosk)
        self.assertIn("SUPER + I", kiosk)
        self.assertIn("SUPER + D", kiosk)
        self.assertFalse((self.root / "usr/share/seqlinux/installer-defaults/skel/.bash_profile").exists())

    def test_defaults_are_separate_and_have_executable_helpers(self):
        skel = self.root / "usr/share/seqlinux/installer-defaults/skel"
        self.assertFalse((skel / ".config/quickshell").exists())
        self.assertFalse((skel / ".config/systemd/user/seqshell.service").exists())
        self.assertTrue((skel / ".config/hypr/hyprland.lua").is_file())
        self.assertTrue((skel / ".config/swaync/style.css").is_file())
        self.assertFalse((skel / ".local/bin/seq-lock").exists())
        self.assertTrue((skel / ".local/bin/seq-screenshot-area").stat().st_mode & 0o111)
        self.assertFalse(list(skel.rglob("__pycache__")))
        startup = (skel / ".config/hypr/seqlinux/startup.lua").read_text()
        self.assertIn("seqshell-session start", startup)
        self.assertNotIn("waybar", startup)
        self.assertNotIn("/home/SeqLinux", startup)

    def test_live_source_stays_mounted_on_high_memory_machines(self):
        entry = (self.profile / "efiboot/loader/entries/01-seqlinux.conf").read_text()
        self.assertIn("copytoram=n", entry)
        self.assertIn("seq.installer=install", entry)

    def test_network_backend_is_live_only_and_has_its_runtime(self):
        packages = (self.profile / "packages.x86_64").read_text().splitlines()
        self.assertIn("python-gobject", packages)
        self.assertIn("wpa_supplicant", packages)
        self.assertTrue((self.root / "usr/share/seq-installer/network/main.py").is_file())
        self.assertFalse((self.root / "usr/share/seqlinux/installer-defaults/network").exists())

    def test_branding_assets_and_update_hook_are_portable(self):
        payload = self.root / "usr/share/seqlinux/installer-defaults"
        system = payload / "branding/system"
        for relative in ("usr/lib/seqlinux/branding.py",
                         "usr/share/libalpm/hooks/99-seqlinux-branding.hook",
                         "etc/sddm.conf.d/10-seqlinux-theme.conf"):
            self.assertTrue((system / relative).is_file(), relative)
        self.assertFalse((system / "usr/share/backgrounds/seqlinux/default.png").exists())
        self.assertTrue((self.root / "usr/share/backgrounds/seqlinux/default.png").is_file())
        for relative in ("usr/bin/neofetch", "usr/libexec/seq-brand-system"):
            self.assertTrue((system / relative).stat().st_mode & 0o111)
        self.assertIn("Current=seqlinux", (system / "etc/sddm.conf.d/10-seqlinux-theme.conf").read_text())
        self.assertIn("breeze_cursors", (payload / "common-skel/.config/kcminputrc").read_text())
        self.assertIn("breeze-cursors", (self.profile / "packages.x86_64").read_text())
        self.assertTrue((self.root / "root/customize_airootfs.sh").stat().st_mode & 0o111)

    def test_renderer_probe_and_recovery_assets_are_shipped_only_for_seq_desktop(self):
        payload = self.root / "usr/share/seqlinux/installer-defaults"
        skel = payload / "skel"
        helper = skel / ".local/bin/seq-render"
        self.assertFalse(helper.exists())
        for relative in (".local/share/seqlinux/render-probe/shell.qml",
                         ".local/share/seqlinux/fallback-waybar/config.jsonc",
                         ".config/quickshell/seqlinux/settings/RenderingSettings.qml"):
            self.assertFalse((skel / relative).exists())
        self.assertTrue(list((payload / "repository/release").glob("seqshell-*.pkg.tar.zst")))
        self.assertNotIn("LIBGL_ALWAYS_SOFTWARE", (skel / ".config/hypr/seqlinux/startup.lua").read_text())
        self.assertFalse((payload / "common-skel/.local/bin/seq-render").exists())

    def test_nvidia_live_modules_and_udev_are_bundled_without_global_renderer_overrides(self):
        packages = (self.profile / "packages.x86_64").read_text().splitlines()
        for package in ("nvidia-open", "nvidia-utils", "egl-wayland", "mtools"):
            self.assertIn(package, packages)
        hook = self.root / "usr/lib/initcpio/install/seq-nvidia"
        self.assertTrue(hook.stat().st_mode & 0o111)
        self.assertIn("add_module nvidia_drm", hook.read_text())
        rule = (self.root / "etc/udev/rules.d/61-seq-nvidia.rules").read_text()
        self.assertIn('ATTR{vendor}=="0x10de"', rule)
        self.assertIn("kmod load nvidia_drm", rule)
        self.assertNotIn("LIBGL_ALWAYS_SOFTWARE", (self.root / "etc/seq-installer/hyprland.lua").read_text())
        ids = self.root / "usr/share/seq-installer/engine/nvidia-open-ids.json"
        self.assertIn('"2882"', ids.read_text())

    def test_fastfetch_preserves_laptop_layout_and_copies_a_portable_user_logo(self):
        import json
        payload = self.root / "usr/share/seqlinux/installer-defaults"
        common = payload / "common-skel/.config/fastfetch"
        config = json.loads((common / "config.jsonc").read_text())
        self.assertEqual(config["logo"]["source"], "~/.config/fastfetch/logo.txt")
        self.assertEqual(config["logo"]["padding"], {"right": 4})
        self.assertEqual(config["display"]["separator"], "  ")
        self.assertEqual(config["modules"][4], {"type": "os", "key": "Base"})
        self.assertIn({"type": "battery", "key": "Battery"}, config["modules"])
        self.assertEqual((common / "logo.txt").read_bytes(), (REPO / "distribution/branding/assets/logo.txt").read_bytes())
        self.assertNotIn("@VERSION@", config["modules"][0]["format"])
        system = payload / "branding/system/etc/xdg/fastfetch/config.jsonc"
        self.assertFalse(system.exists())
        self.assertTrue(list((payload / "repository/release").glob("seqlinux-branding-*.pkg.tar.zst")))


if __name__ == "__main__":
    unittest.main()
