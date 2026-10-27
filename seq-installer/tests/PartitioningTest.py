"""Pure layout and mount checks; no actual disk is opened or modified."""
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine"))
from policy import Disk, GIB, MIB, Refused
from partitioning import plan, validate_request
from provision import verify_target_mounts


class PartitioningTest(unittest.TestCase):
    def setUp(self):
        self.disk = Disk("/dev/vda", 64 * GIB, 512, "fixture", "Virtio", "fixture")
        self.rows = [{"mountpoint": "/boot", "filesystem": "fat32", "sizeMiB": 1024},
                     {"mountpoint": "/", "filesystem": "ext4", "sizeMiB": 24576},
                     {"mountpoint": "/home", "filesystem": "ext4", "sizeMiB": 0}]

    def test_home_uses_remaining_space_and_gpt_headers_are_reserved(self):
        rows = plan("manual", self.rows, self.disk)
        self.assertEqual([r["number"] for r in rows], [1, 2, 3])
        self.assertEqual(rows[1]["startMiB"], 1025)
        self.assertEqual(rows[2]["startMiB"], 25601)
        self.assertEqual(rows[-1]["startMiB"] + rows[-1]["sizeMiB"], 65535)
        self.assertLess((rows[-1]["startMiB"] + rows[-1]["sizeMiB"]) * MIB, self.disk.size)

    def test_fixed_sizes_can_leave_unallocated_space(self):
        self.rows[-1]["sizeMiB"] = 10240
        self.assertLess(sum(r["sizeMiB"] for r in plan("manual", self.rows, self.disk)), 65534)

    def test_overflow_and_undersized_remaining_partition_are_refused(self):
        for root_size in [999999, 64510]:
            rows = copy.deepcopy(self.rows)
            rows[1]["sizeMiB"] = root_size
            with self.assertRaises(Refused):
                plan("manual", rows, self.disk)

    def test_mounts_filesystems_and_fields_are_allowlisted(self):
        for key, value in [("mountpoint", "/etc"), ("mountpoint", "/"), ("filesystem", "btrfs"),
                           ("dev_path", "/dev/sda"), ("startMiB", 0)]:
            rows = copy.deepcopy(self.rows)
            rows[-1][key] = value
            with self.assertRaises(Refused):
                plan("manual", rows, self.disk)

    def test_invalid_sizes_never_become_disk_commands(self):
        for value in [True, False, 1.5, -1, None, "20480", float("nan"), float("inf")]:
            rows = copy.deepcopy(self.rows)
            rows[1]["sizeMiB"] = value
            with self.assertRaises(Refused):
                plan("manual", rows, self.disk)

    def test_only_last_partition_can_fill_remaining_space(self):
        self.rows[1]["sizeMiB"] = 0
        with self.assertRaises(Refused):
            plan("manual", self.rows, self.disk)

    def test_automatic_layout_cannot_hide_custom_rows(self):
        with self.assertRaises(Refused):
            plan("erase", self.rows, self.disk)

    def test_efi_and_root_order_and_efi_limits(self):
        for rows in [self.rows[::-1], self.rows[1:], [self.rows[0]],
                     [{**self.rows[0], "sizeMiB": 8192}, *self.rows[1:]]]:
            with self.assertRaises(Refused):
                plan("manual", rows, self.disk)

    def test_every_custom_mount_is_verified_against_its_partition(self):
        rows = plan("manual", self.rows, self.disk)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "etc").mkdir()
            (root / "etc/fstab").write_text("UUID=efi /boot vfat defaults 0 2\nUUID=root / ext4 defaults 0 1\nUUID=home /home ext4 defaults 0 2\n")
            def query(args):
                mount = args[3]
                row = next(r for r in rows if str(root / r["mountpoint"].lstrip("/")) == mount)
                return subprocess.CompletedProcess(args, 0, json.dumps({"filesystems": [{
                    "source": "/dev/vda" + str(row["number"]),
                    "fstype": "vfat" if row["filesystem"] == "fat32" else "ext4"}]}))
            verify_target_mounts(root, self.disk, rows, query)
            def incorrect_home(args):
                result = query(args)
                if args[3].endswith("/home"):
                    result.stdout = json.dumps({"filesystems": [{"source": "/dev/vdb3", "fstype": "ext4"}]})
                return result
            with self.assertRaises(Refused):
                verify_target_mounts(root, self.disk, rows, incorrect_home)
            (root / "etc/fstab").write_text("UUID=root / ext4 defaults 0 1\n")
            with self.assertRaises(Refused):
                verify_target_mounts(root, self.disk, rows, query)


if __name__ == "__main__":
    unittest.main()
