"""LVM plans use synthetic metadata and fake sysfs; no host block-device access."""
import copy
from dataclasses import replace
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine"))
from lvm_storage import Group, inventory, groups_for_disk, verified_mappings, deactivate
from policy import Disk, GIB, Refused, eligible_disk
from runner import prepare_storage
from host import disk_layout, has_holders

VG = "aaaaaa-bbbb-cccc-dddd-eeee-ffff-gggggg"
PV = "111111-2222-3333-4444-5555-6666-777777"
LV = "AAAAAA-BBBB-CCCC-DDDD-EEEE-FFFF-GGGGGG"


class LvmStorageTest(unittest.TestCase):
    def setUp(self):
        self.node = {"path": "/dev/sda", "kname": "sda", "type": "disk", "size": 64 * GIB,
                     "log-sec": 512, "ro": False, "rm": False, "maj:min": "8:0", "mountpoints": [None],
                     "children": [{"path": "/dev/sda3", "kname": "sda3", "type": "part", "maj:min": "8:3",
                                   "fstype": "LVM2_member", "uuid": PV, "mountpoints": [None], "children": [
                                       {"path": "/dev/mapper/ubuntu--vg-ubuntu--lv", "kname": "dm-0",
                                        "type": "lvm", "fstype": "ext4", "mountpoints": [None]}]}]}
        self.data = {"pv": [{"pv_name": "/dev/sda3", "pv_uuid": PV, "vg_uuid": VG,
                             "pv_attr": "a--", "pv_missing": "0"}],
                     "vg": [{"vg_uuid": VG, "vg_seqno": "2", "pv_count": "1", "vg_attr": "wz--n--",
                             "vg_sysid": "", "vg_lock_type": ""}],
                     "lv": [{"vg_uuid": VG, "lv_uuid": LV, "lv_attr": "-wi-------"}]}
        self.group = Group(VG, "2", (("/dev/sda3", PV),), ((LV, "-wi-------"),))
        self.disk = Disk("/dev/sda", 64 * GIB, 512, "fixture", "SSD", "SERIAL", "active-layout", True,
                         (self.group,), ("/dev/mapper/ubuntu--vg-ubuntu--lv",), "physical-layout")

    def test_complete_single_disk_ubuntu_group_is_eligible_after_independent_verification(self):
        self.assertEqual(groups_for_disk(self.node, self.data), (self.group,))
        self.assertFalse(eligible_disk(self.node, "/sys/devices/pci/sda"))
        self.assertTrue(eligible_disk(self.node, "/sys/devices/pci/sda", (), ("/dev/sda3",), self.disk.mappings))
        self.assertFalse(eligible_disk(self.node, "/sys/devices/pci/sda", ("8:3",), ("/dev/sda3",), self.disk.mappings))
        self.node["children"][0]["children"][0]["mountpoints"] = ["/media/ubuntu"]
        self.assertFalse(eligible_disk(self.node, "/sys/devices/pci/sda", (), ("/dev/sda3",), self.disk.mappings))

    def test_other_disk_and_missing_pvs_are_never_deactivated(self):
        self.data["vg"][0]["pv_count"] = "2"
        with self.assertRaises(Refused):
            groups_for_disk(self.node, self.data)
        self.data["pv"].append({**self.data["pv"][0], "pv_name": "/dev/sdb1", "pv_uuid": LV})
        with self.assertRaisesRegex(Refused, "another disk"):
            groups_for_disk(self.node, self.data)

    def test_multiple_pvs_on_the_same_disk_are_supported(self):
        self.node["children"].append({"path": "/dev/sda4", "type": "part", "fstype": "LVM2_member"})
        self.data["pv"].append({**self.data["pv"][0], "pv_name": "/dev/sda4", "pv_uuid": LV})
        self.data["vg"][0]["pv_count"] = "2"
        group, = groups_for_disk(self.node, self.data)
        self.assertEqual(group.pvs, (("/dev/sda3", PV), ("/dev/sda4", LV)))

    def test_partial_exported_shared_and_foreign_groups_are_protected(self):
        for key, value in (("vg_attr", "wz-pn--"), ("vg_attr", "wzx-n--"), ("vg_sysid", "other-host"),
                           ("vg_lock_type", "sanlock"), ("pv_count", "2"), ("vg_seqno", "bad")):
            data = copy.deepcopy(self.data)
            data["vg"][0][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(Refused):
                groups_for_disk(self.node, data)

    def test_duplicate_or_invalid_metadata_is_rejected(self):
        for section in ("pv", "vg"):
            data = copy.deepcopy(self.data)
            data[section].append(data[section][0])
            with self.assertRaises(Refused):
                groups_for_disk(self.node, data)
        self.data["pv"][0]["pv_missing"] = "1"
        with self.assertRaises(Refused):
            groups_for_disk(self.node, self.data)

    def test_unassigned_pv_requires_no_group_deactivation(self):
        self.data["pv"][0]["vg_uuid"] = ""
        self.assertEqual(groups_for_disk(self.node, self.data), (Group("", "", (("/dev/sda3", PV),), ()),))

    def test_active_mapping_requires_matching_kernel_uuid(self):
        with tempfile.TemporaryDirectory(prefix="seq-lvm-sysfs-") as temporary:
            root = Path(temporary)
            uuid = root / "dm-0/dm/uuid"
            uuid.parent.mkdir(parents=True)
            uuid.write_text("LVM-" + VG.replace("-", "") + LV.replace("-", ""))
            self.assertEqual(verified_mappings(self.node, (self.group,), root), self.disk.mappings)
            uuid.write_text("LVM-other-disk")
            with self.assertRaises(Refused):
                verified_mappings(self.node, (self.group,), root)

    def test_metadata_and_lvm_activation_are_part_of_consent_identity(self):
        self.assertNotEqual(self.disk.id, replace(self.disk, lvm=(replace(self.group, sequence="3"),)).id)
        self.assertNotEqual(self.disk.id, replace(self.disk, mappings=()).id)
        before = disk_layout(self.node, physical_only=True)
        del self.node["children"][0]["children"]
        self.assertEqual(before, disk_layout(self.node, physical_only=True))

    def test_inventory_is_read_only_and_rejects_tool_warnings(self):
        replies = [subprocess.CompletedProcess([], 0, json.dumps({"report": [{section: rows}]}), "")
                   for section, rows in self.data.items()]
        with patch("host.command", side_effect=replies) as command:
            self.assertEqual(inventory(command), self.data)
            for call in command.call_args_list:
                self.assertIn("--readonly", call.args[0])
        with patch("host.command", return_value=subprocess.CompletedProcess([], 0, "{}", "duplicate PV warning")) as command:
            with self.assertRaises(Refused):
                inventory(command)

    def test_deactivation_is_scoped_to_uuid_and_verified_devices(self):
        with patch("runner.checked") as command:
            deactivate(self.disk, command, None)
            self.assertEqual(command.call_args_list[0].args[0],
                             ["/usr/bin/vgchange", "--activate", "n", "--select", "vg_uuid=" + VG,
                              "--devices", "/dev/sda3"])
            self.assertEqual(len(command.call_args_list), 2)

    def test_post_deactivation_rechecks_physical_identity_and_no_active_mapping(self):
        current = replace(self.disk, mappings=(), layout="inactive-layout")
        number = (2048, "signature")
        with patch("runner.deactivate"), patch("runner.inspect", return_value=({}, [], [current])), \
             patch("runner.verify_target_block", return_value=number):
            prepare_storage(self.disk, number, None)
        for changed in (replace(current, identity="replaced-device"), replace(current, physical_layout="changed"),
                        replace(current, lvm=()), self.disk):
            with patch("runner.deactivate"), patch("runner.inspect", return_value=({}, [], [changed])), \
                 patch("runner.verify_target_block", return_value=number), self.assertRaises(Refused):
                prepare_storage(self.disk, number, None)


if __name__ == "__main__":
    unittest.main()
