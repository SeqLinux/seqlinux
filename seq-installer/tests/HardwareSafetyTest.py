"""Read-only fixtures for hardware eligibility, boot-source and stale-plan guards."""
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine"))
from policy import Disk, GIB, Refused, eligible_disk, environment_errors, confirm_erasure, partition_path, archinstall_config
import graphics
import legacy_driver
from host import disk_layout, protected_devices, inspect
from partitioning import plan
from EnginePolicyTest import choices


class HardwareSafetyTest(unittest.TestCase):
    def setUp(self):
        self.node = {"path": "/dev/nvme0n1", "kname": "nvme0n1", "size": 64 * GIB,
                     "log-sec": 4096, "type": "disk", "ro": False, "rm": False,
                     "maj:min": "259:0", "mountpoints": [None], "tran": "nvme",
                     "model": "Fixture SSD", "serial": "FIXTURE-ONLY", "pttype": "gpt",
                     "children": [{"path": "/dev/nvme0n1p1", "type": "part", "maj:min": "259:1",
                                   "size": 63 * GIB, "fstype": "ntfs", "mountpoints": [None]}]}
        self.sys_path = "/sys/devices/pci0000:00/nvme/nvme0/nvme0n1"
        self.facts = {"architecture": "x86_64", "secureBoot": False, "uefi": True,
                      "live": True, "archinstall": "4.5", "virtualization": "none"}

    def test_physical_and_virtual_environments_share_the_same_guards(self):
        for virtualization in ("none", "kvm", "qemu", "vmware", "microsoft", "oracle"):
            self.assertEqual(environment_errors({**self.facts, "virtualization": virtualization}), [])
        for key, value in (("uefi", False), ("live", False), ("secureBoot", True), ("architecture", "aarch64")):
            self.assertTrue(environment_errors({**self.facts, key: value}))

    def test_940mx_requires_the_legacy_image(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            gpu = root / "pci" / "0000:02:00.0"
            gpu.mkdir(parents=True)
            for name, value in {"class": "0x030200", "vendor": "0x10de", "device": "0x134d"}.items():
                (gpu / name).write_text(value)
            with patch.object(legacy_driver, "LIVE", root / "legacy"):
                with self.assertRaises(Refused):
                    graphics.detect(gpu.parent)
                legacy_driver.LIVE.mkdir()
                result = graphics.detect(gpu.parent)
                self.assertEqual(result["driver"], "nvidia-580xx")
                self.assertIn("nvidia-580xx-dkms=580.196.07-1", graphics.packages(result))

    def test_existing_unmounted_windows_partitions_are_eligible_for_explicit_erasure(self):
        self.assertTrue(eligible_disk(self.node, self.sys_path))

    def test_sata_nvme_emmc_and_virtio_names(self):
        for name in ("/dev/sda", "/dev/vda", "/dev/nvme12n3", "/dev/mmcblk0"):
            self.assertTrue(eligible_disk({**self.node, "path": name}, self.sys_path))
        for name in ("/dev/sda1", "/dev/nvme0n1p1", "/dev/mmcblk0boot0", "/dev/dm-0", "/dev/loop0", "/dev/md0"):
            self.assertFalse(eligible_disk({**self.node, "path": name}, self.sys_path))

    def test_installer_source_protects_whole_disk_even_if_no_mount_is_reported(self):
        self.assertFalse(eligible_disk(self.node, self.sys_path, {"259:1"}))
        self.assertFalse(eligible_disk(self.node, self.sys_path, {"259:0"}))

    def test_mounted_children_and_swap_protect_the_entire_disk(self):
        for mount in ("/", "/boot", "/run/archiso/bootmnt", "/media/windows", "[SWAP]"):
            node = copy.deepcopy(self.node)
            node["children"][0]["mountpoints"] = [mount]
            self.assertFalse(eligible_disk(node, self.sys_path))

    def test_mapper_raid_and_inactive_multidisk_members_are_protected(self):
        for filesystem in ("LVM2_member", "linux_raid_member", "isw_raid_member", "ddf_raid_member", "zfs_member", "btrfs", "bcache"):
            node = copy.deepcopy(self.node)
            node["children"][0]["fstype"] = filesystem
            self.assertFalse(eligible_disk(node, self.sys_path))
        node = copy.deepcopy(self.node)
        node["children"][0]["children"] = [{"type": "crypt", "mountpoints": [None]}]
        self.assertFalse(eligible_disk(node, self.sys_path))

    def test_readonly_and_virtual_pseudo_devices_are_protected_but_other_usb_disks_are_allowed(self):
        self.assertFalse(eligible_disk({**self.node, "ro": True}, self.sys_path))
        self.assertTrue(eligible_disk({**self.node, "rm": True, "tran": "usb"}, self.sys_path))
        self.assertFalse(eligible_disk({**self.node, "rm": True}, self.sys_path, {"259:1"}))
        self.assertFalse(eligible_disk(self.node, "/sys/devices/virtual/block/nvme0n1"))

    def test_partition_metadata_changes_invalidate_disk_identity(self):
        before = disk_layout(self.node)
        self.node["children"][0]["uuid"] = "changed-filesystem-uuid"
        after = disk_layout(self.node)
        self.assertNotEqual(before, after)
        first = Disk("/dev/nvme0n1", 64 * GIB, 4096, "fixture", "SSD", "SERIAL", before)
        second = Disk(first.path, first.size, first.sector, first.identity, first.model, first.serial, after)
        self.assertNotEqual(first.id, second.id)
        with self.assertRaises(Refused):
            confirm_erasure(choices(first), second)

    def test_checkbox_and_selected_device_identity_are_required_without_typing(self):
        disk = Disk("/dev/nvme0n1", 64 * GIB, 4096, "fixture", "SSD", "SERIAL")
        confirm_erasure(choices(disk), disk)
        with self.assertRaises(Refused):
            confirm_erasure({**choices(disk), "confirmed": False}, disk)
        for value in ("", "/dev/sda", "/dev/nvme0n1p1", " /dev/nvme0n1", "yes"):
            with self.assertRaises(Refused):
                archinstall_config({**choices(disk), "eraseDevice": value}, disk)

    def test_partition_names_and_4kn_geometry(self):
        for path, expected in (("/dev/vda", "/dev/vda2"), ("/dev/sda", "/dev/sda2"),
                               ("/dev/nvme0n1", "/dev/nvme0n1p2"), ("/dev/mmcblk0", "/dev/mmcblk0p2")):
            disk = Disk(path, 64 * GIB, 4096, "fixture", "SSD", "SERIAL")
            self.assertEqual(partition_path(disk, 2), expected)
            rows = plan("erase", [], disk)
            self.assertEqual(rows[0]["startMiB"], 1)
            config = archinstall_config(choices(disk), disk)
            partition = config["disk_config"]["device_modifications"][0]["partitions"][1]
            self.assertEqual(partition["start"]["sector_size"]["value"], 4096)

    def test_physical_boot_does_not_enable_a_qemu_only_service(self):
        disk = Disk("/dev/sda", 64 * GIB, 512, "fixture", "SSD", "SERIAL")
        self.assertNotIn("qemu-guest-agent", archinstall_config(choices(disk), disk)["services"])
        self.assertIn("qemu-guest-agent", archinstall_config(choices(disk), disk, "kvm")["services"])

    def test_boot_source_must_resolve_to_a_known_block_device(self):
        for response in ({}, {"filesystems": []}, {"filesystems": [{"maj:min": "0:999"}]}):
            with patch("host.command", return_value=subprocess.CompletedProcess([], 0, json.dumps(response))):
                with self.assertRaises(Refused):
                    protected_devices([self.node])

    def test_known_boot_partition_is_protected(self):
        replies = [subprocess.CompletedProcess([], 0, json.dumps({"filesystems": [{"maj:min": "259:1"}]})),
                   subprocess.CompletedProcess([], 0, "")]
        with patch("host.command", side_effect=replies):
            self.assertEqual(protected_devices([self.node]), {"259:1"})

    def test_failed_source_check_never_offers_any_target(self):
        reply = subprocess.CompletedProcess([], 0, json.dumps({"blockdevices": [self.node]}))
        with patch("host.facts", return_value=self.facts), patch("host.command", return_value=reply), \
             patch("host.protected_devices", side_effect=Refused("source unavailable")):
            _, errors, disks = inspect()
            self.assertEqual(errors, ["source unavailable"])
            self.assertEqual(disks, [])

    def test_lsblk_explicitly_requests_a_dependency_tree_without_name_column(self):
        reply = subprocess.CompletedProcess([], 0, '{"blockdevices": []}')
        with patch("host.facts", return_value=self.facts), patch("host.command", return_value=reply) as commands, \
             patch("host.protected_devices", return_value=set()):
            inspect()
            arguments = commands.call_args.args[0]
            self.assertIn("--tree", arguments)

    def test_ram_copy_refusal_explains_the_required_boot_option(self):
        errors = environment_errors({**self.facts, "live": False, "copyToRam": True})
        self.assertTrue(any("copytoram=n" in error for error in errors))


if __name__ == "__main__":
    unittest.main()
