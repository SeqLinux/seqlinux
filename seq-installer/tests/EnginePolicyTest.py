"""No target disk or account is modified by these tests."""
import copy
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import unittest
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "engine"))
from policy import Disk, GIB, MIB, Refused, archinstall_config, eligible_disk, environment_errors, packages_for, validate_choices
from runner import checked, install, memory_json, stop_target_keyring


def choices(disk):
    return {"diskId": disk.id, "timezone": "Europe/Tallinn", "primaryKeyboard": "us",
            "secondaryKeyboard": "ru", "desktop": "both", "username": "Alex", "hostname": "seq-pc",
            "automaticLogin": False, "confirmed": True, "bootloader": "systemd-boot",
            "installationMode": "erase", "partitions": [], "eraseDevice": disk.path}


class EnginePolicyTest(unittest.TestCase):
    def setUp(self):
        self.disk = Disk("/dev/vda", 64 * GIB, 512, "254:0:/sys/devices/pci/virtio1/block/vda", "Virtio disk", "test")
        self.node = {"path": "/dev/vda", "size": 64 * GIB, "log-sec": 512, "type": "disk",
                     "ro": False, "rm": False, "maj:min": "254:0", "mountpoints": [None],
                     "tran": None, "model": None, "fstype": None, "pttype": None}
        self.sys_path = "/sys/devices/pci/virtio1/block/vda"

    def test_combined_desktops_and_console_only_have_their_own_packages_and_services(self):
        value = choices(self.disk)
        for profile in ("seq", "hyprland"):
            value["desktop"] = ["gnome", profile, "plasma"]
            checked = validate_choices(value, {"Europe/Tallinn"}, {"us", "ru"})
            config = archinstall_config(checked, self.disk)
            self.assertTrue({"gnome-session", "hyprland", "plasma-desktop", "sddm"} <= set(config["packages"]))
            self.assertIn("malcontent", config["packages"])
            self.assertEqual("qt6-imageformats" in config["packages"], profile == "seq")
            self.assertEqual("quickshell" in config["packages"], profile == "seq")
            self.assertIn("sddm", config["services"])
        value["desktop"] = []
        config = archinstall_config(validate_choices(value, {"Europe/Tallinn"}, {"us", "ru"}), self.disk)
        self.assertEqual(config["services"], ["NetworkManager"])
        self.assertFalse({"gnome-session", "plasma-desktop", "hyprland", "sddm", "kitty"} & set(config["packages"]))
        value["automaticLogin"] = True
        with self.assertRaisesRegex(Refused, "sign-in requires"):
            validate_choices(value, {"Europe/Tallinn"}, {"us", "ru"})

    def test_graphical_software_defaults_can_be_omitted(self):
        value = choices(self.disk)
        for selected in (["firefox", "dolphin"], ["filelight"]):
            value["software"] = selected
            checked = validate_choices(value, {"Europe/Tallinn"}, {"us", "ru"})
            packages = archinstall_config(checked, self.disk)["packages"]
            self.assertIn("kitty", packages)
            for package in ("firefox", "dolphin", "filelight"):
                self.assertEqual(package in packages, package in selected)

    def test_invalid_desktop_lists_are_rejected(self):
        for desktop in (["seq", "hyprland"], ["plasma", "plasma"], ["invalid"], [[]], None):
            with self.subTest(desktop=desktop), self.assertRaisesRegex(Refused, "desktop environments"):
                validate_choices({**choices(self.disk), "desktop": desktop}, {"Europe/Tallinn"}, {"us", "ru"})

    def test_only_whole_unused_disks_with_supported_geometry(self):
        self.assertTrue(eligible_disk(self.node, self.sys_path))
        for key, value in [("path", "/dev/vda1"), ("type", "part"), ("ro", True), ("rm", None),
                           ("children", [{}]), ("mountpoints", ["/"]), ("mountpoints", ["[SWAP]"]),
                           ("fstype", "LVM2_member"), ("size", 16 * GIB),
                           ("log-sec", 2048), ("maj:min", "")]:
            with self.subTest(key=key, value=value):
                node = copy.deepcopy(self.node)
                node[key] = value
                self.assertFalse(eligible_disk(node, self.sys_path))
        self.assertTrue(eligible_disk(self.node, "/sys/devices/pci/ata1/block/sda"))

    def test_no_non_live_legacy_or_unreviewed_installation(self):
        facts = {"virtualization": "none", "uefi": True, "live": True, "archinstall": "4.5",
                 "architecture": "x86_64", "secureBoot": False}
        self.assertEqual(environment_errors(facts), [])
        for key, value in [("architecture", "aarch64"), ("secureBoot", True), ("secureBoot", None), ("uefi", False),
                           ("live", False), ("archinstall", "4.4"), ("archinstall", "4.6")]:
            with self.subTest(key=key, value=value):
                self.assertTrue(environment_errors({**facts, key: value}))

    def test_request_fields_are_allowlisted_and_password_free(self):
        value = choices(self.disk)
        validated = validate_choices(value, {"Europe/Tallinn"}, {"us", "ru"})
        self.assertEqual(validated, value)
        for key, invalid in [("confirmed", False), ("desktop", "custom"), ("timezone", "../../etc"),
                             ("primaryKeyboard", "us\";os.execute('bad')"), ("secondaryKeyboard", "us"),
                             ("username", "bad:name"), ("hostname", "bad\n[Autologin]")]:
            with self.subTest(key=key):
                with self.assertRaises(Refused):
                    validate_choices({**value, key: invalid}, {"Europe/Tallinn"}, {"us", "ru"})
        with self.assertRaises(Refused):
            validate_choices({**value, "custom_commands": ["bad"]}, {"Europe/Tallinn"}, {"us", "ru"})

    def test_no_arbitrary_username_character_or_length_policy(self):
        for name in ["Alex", "some name", "Алексей", "a" * 200]:
            value = {**choices(self.disk), "username": name}
            self.assertEqual(validate_choices(value, {"Europe/Tallinn"}, {"us", "ru"})["username"], name)

    def test_partition_alignment_and_gpt_backup_space(self):
        config = archinstall_config(choices(self.disk), self.disk)
        partitions = config["disk_config"]["device_modifications"][0]["partitions"]
        boot, root = partitions
        self.assertEqual(boot["size"]["value"], 1024)
        self.assertEqual(boot["mountpoint"], "/boot")
        self.assertIn("esp", boot["flags"])
        self.assertEqual(root["start"]["value"], boot["start"]["value"] + boot["size"]["value"])
        self.assertLess((root["start"]["value"] + root["size"]["value"]) * MIB, self.disk.size)
        self.assertEqual(root["fs_type"], "ext4")
        self.assertIsNone(root["dev_path"])
        self.assertEqual(root["size"]["sector_size"], {"value": 512, "unit": "B"})

    def test_disk_identity_change_aborts(self):
        changed = Disk(self.disk.path, 32 * GIB, 512, self.disk.identity, self.disk.model, self.disk.serial)
        with self.assertRaises(Refused):
            archinstall_config(choices(self.disk), changed)

    def test_installed_system_is_english_independent_of_keyboard(self):
        config = archinstall_config(choices(self.disk), self.disk)
        self.assertEqual(config["locale_config"]["sys_lang"], "en_US")
        self.assertEqual(config["locale_config"]["sys_enc"], "UTF-8")
        self.assertEqual(config["locale_config"]["kb_layout"], "")
        self.assertEqual(config["network_config"], {"type": "nm"})
        self.assertEqual(config["custom_commands"], [])
        self.assertNotIn("users", config)
        self.assertNotIn("password", json.dumps(config))

    def test_desktop_package_boundaries(self):
        self.assertIn("quickshell", packages_for("seq"))
        self.assertIn("ttf-nerd-fonts-symbols-mono", packages_for("seq"))
        self.assertNotIn("plasma-desktop", packages_for("seq"))
        self.assertIn("plasma-desktop", packages_for("plasma"))
        self.assertNotIn("quickshell", packages_for("plasma"))
        self.assertIn("hyprland", packages_for("hyprland"))
        self.assertIn("waybar", packages_for("hyprland"))
        self.assertNotIn("quickshell", packages_for("hyprland"))
        self.assertIn("plasma-desktop", packages_for("hyprland-plasma"))
        self.assertNotIn("quickshell", packages_for("hyprland-plasma"))
        self.assertEqual(len(packages_for("both")), len(set(packages_for("both"))))

    def test_bootloader_selection_is_fixed_and_grub_has_fallback(self):
        value = {**choices(self.disk), "bootloader": "grub"}
        config = archinstall_config(value, self.disk)
        self.assertEqual(config["bootloader_config"], {"bootloader": "Grub", "uki": False, "removable": True})
        self.assertIn("grub", config["packages"])
        with self.assertRaises(Refused):
            validate_choices({**value, "bootloader": "custom-command"}, {"Europe/Tallinn"}, {"us", "ru"})

    def test_credentials_use_a_sealed_memory_descriptor(self):
        descriptor = memory_json("seq-test-fixture", {"enc_password": "test-hash-only"})
        try:
            self.assertEqual(json.loads(os.read(descriptor, 1024)), {"enc_password": "test-hash-only"})
            self.assertTrue(fcntl.fcntl(descriptor, fcntl.F_GET_SEALS) & fcntl.F_SEAL_WRITE)
            with self.assertRaises(PermissionError):
                os.write(descriptor, b"replace")
        finally:
            os.close(descriptor)

    def test_guards_stop_before_every_modifying_helper(self):
        with patch("runner.os.geteuid", return_value=0), patch("runner.inspect", return_value=({}, ["Not a VM"], [])), \
             patch("runner.checked") as commands, patch("runner.validate_account") as accounts, \
             patch("runner.verify_target_block") as devices, patch("runner.apply_defaults") as defaults:
            with self.assertRaisesRegex(Refused, "Not a VM"):
                install({}, lambda _: None)
            for helper in (commands, accounts, devices, defaults):
                helper.assert_not_called()

    def test_installation_children_have_standard_system_file_permissions(self):
        previous = os.umask(0o077)
        try:
            with tempfile.TemporaryFile() as log:
                checked([sys.executable, "-c", "import os; print(oct(os.umask(0)))"], log)
                log.seek(0)
                self.assertEqual(log.read().strip(), b"0o22")
        finally:
            os.umask(previous)

    def test_keyring_shutdown_is_scoped_to_the_target_not_the_live_system(self):
        with tempfile.TemporaryDirectory(prefix="seq-gpg-scope-test-") as temporary:
            target = Path(temporary) / "target"
            directory = target / "etc/pacman.d/gnupg"
            directory.mkdir(parents=True)
            with patch("runner.checked") as commands:
                stop_target_keyring(target, None)
                commands.assert_called_once_with(["/usr/bin/gpgconf", "--homedir", str(directory), "--kill", "all"], None)

    def test_native_worker_inspection_is_blocked_on_this_non_iso_host(self):
        reply = subprocess.run([sys.executable, "-I", str(ROOT / "engine/main.py"), "inspect"],
                               capture_output=True, text=True, check=True)
        data = json.loads(reply.stdout)
        self.assertEqual(data["event"], "inspection")
        self.assertFalse(data["ready"])
        self.assertEqual(data["disks"], [])


if __name__ == "__main__":
    unittest.main()
