"""Synthetic GPT plans only: never opens a host block device."""
from dataclasses import replace
import copy
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine"))
from policy import Disk, GIB, MIB, Refused, archinstall_config, validate_choices
from EnginePolicyTest import choices
import free_space
import graphics
import windows_boot
from provision import write


def fixture(sector=512, path="/dev/sda"):
    def row(number, start, length, kind, identifier):
        return dict(node=path + ("p" if path[-1].isdigit() else "") + str(number),
                    start=start * MIB // sector, size=length * MIB // sector, type=kind, uuid=identifier)
    data = dict(label="gpt", id="d7300cc7-7eec-4093-a645-47e9ebcf9c46", device=path, unit="sectors",
                sectorsize=sector, firstlba=MIB // sector, lastlba=64 * GIB // sector - (128 * 128 // sector) - 2,
                partitions=[row(1, 1, 512, free_space.ESP, "1ad99425-7cdf-411a-9ab6-a7d3346975c5"),
                            row(2, 513, 16384, "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7", "79350422-99c4-44ec-b29c-75e1bf9c75c1")])
    return Disk(path, 64 * GIB, sector, "fixture", "QA disk", "fixture", contains_data=True,
                storage=free_space.canonical(data))


class PreserveStorageTest(unittest.TestCase):
    def test_physical_size_tail_obeys_archinstall_one_mib_gpt_reservation(self):
        # Archinstall 4.5 Size.gpt_end() is total_size - 1 MiB, not GPT lastLBA.
        # Integral-GiB VMs hid the previous rounding error on physical disks.
        for sector in (512, 4096):
            for size in (64 * GIB, 64 * GIB + sector, 64 * GIB + MIB // 2,
                         1_000_204_886_016, 2_000_398_934_016):
                size = size // sector * sector
                with self.subTest(sector=sector, size=size):
                    disk = fixture(sector)
                    data = json.loads(disk.storage)
                    data["lastlba"] = size // sector - 128 * 128 // sector - 2
                    disk = replace(disk, size=size, storage=free_space.canonical(data))
                    free_space.table({"partitiontable": data}, disk.path, size, sector)
                    gap = disk.view()["freeSpaces"][-1]
                    layout = free_space.plan(disk, gap["id"])
                    end = (layout[-1]["startMiB"] + layout[-1]["sizeMiB"]) * MIB
                    self.assertLessEqual(end, size - MIB)
                    self.assertLessEqual(end, (data["lastlba"] + 1) * sector)
                    self.assertEqual(end % MIB, 0)
                    old_end = (data["lastlba"] + 1) * sector // MIB
                    if old_end * MIB > size - MIB:
                        old_id = hashlib.sha256(free_space.canonical(
                            [data, gap["startMiB"], old_end]).encode()).hexdigest()
                        self.assertNotEqual(gap["id"], old_id)
                        with self.assertRaises(Refused):
                            free_space.plan(disk, old_id)

    def test_interior_gap_remains_bounded_by_next_existing_partition(self):
        disk = fixture()
        data = json.loads(disk.storage)
        data["partitions"].append(dict(node="/dev/sda3", start=60 * GIB // 512,
            size=3 * GIB // 512, type="ebd0a0a2-b9e5-4433-87c0-68b6b72699c7",
            uuid="42be8b03-b48e-4377-b39e-fb718578599b"))
        disk = replace(disk, storage=free_space.canonical(data))
        gap = disk.view()["freeSpaces"][0]
        self.assertEqual((gap["startMiB"] + gap["sizeMiB"]) * MIB, 60 * GIB)

    def test_existing_partitions_are_outside_new_layout_and_wipe_is_false(self):
        for disk in (fixture(), fixture(4096, "/dev/nvme0n1")):
            gap = disk.view()["freeSpaces"][0]
            request = {**choices(disk), "installationMode": "preserve", "spaceId": gap["id"], "bootloader": "grub"}
            validate_choices(request, {"Europe/Tallinn"}, {"us", "ru"})
            config = archinstall_config(request, disk)
            modification = config["disk_config"]["device_modifications"][0]
            self.assertIs(modification["wipe"], False)
            self.assertEqual(len(modification["partitions"]), 2)
            self.assertTrue(all(row["status"] == "create" and row["dev_path"] is None for row in modification["partitions"]))
            plan = free_space.plan(disk, gap["id"])
            self.assertEqual([row["number"] for row in plan], [3, 4])
            self.assertEqual(plan[0]["startMiB"], 16897)
            self.assertEqual(plan[0]["sizeMiB"], 1024)

    def test_no_implicit_gap_or_typed_geometry_and_grub_is_required(self):
        disk = fixture()
        gap = free_space.gaps(disk.storage, disk.size)[0]
        for patch in ({"spaceId": ""}, {"spaceId": "x" * 64}, {"bootloader": "systemd-boot"},
                      {"confirmed": False}, {"diskId": "stale"}):
            request = {**choices(disk), "installationMode": "preserve", "spaceId": gap["id"], "bootloader": "grub", **patch}
            with self.assertRaises(Refused):
                archinstall_config(request, disk)
        with self.assertRaises(Refused):
            validate_choices({**choices(disk), "startMiB": 1}, {"Europe/Tallinn"}, {"us", "ru"})

    def test_gaps_invalidate_when_any_existing_partition_metadata_changes(self):
        disk = fixture()
        selected = free_space.gaps(disk.storage, disk.size)[0]["id"]
        data = json.loads(disk.storage)
        data["partitions"][1]["name"] = "Changed Windows volume"
        changed = replace(disk, storage=free_space.canonical(data))
        self.assertNotEqual(disk.id, changed.id)
        with self.assertRaises(Refused):
            free_space.plan(changed, selected)

    def test_corrupt_overlap_mbr_bad_guid_and_geometry_are_rejected(self):
        disk = fixture()
        for mutation in (lambda d: d.update(label="dos"), lambda d: d.update(id="bad"),
                         lambda d: d.update(firstlba=1), lambda d: d.update(lastlba=64 * GIB // 512),
                         lambda d: d["partitions"][1].update(start=2048),
                         lambda d: d["partitions"][1].update(node="/dev/sdb2")):
            data = json.loads(disk.storage)
            mutation(data)
            with self.assertRaises(Refused):
                free_space.table({"partitiontable": data}, disk.path, disk.size, disk.sector)

    def test_lvm_is_not_deactivated_and_small_free_fragments_are_not_offered(self):
        disk = fixture()
        with self.assertRaises(Refused):
            free_space.plan(replace(disk, lvm=("fixture",)), free_space.gaps(disk.storage, disk.size)[0]["id"])
        data = json.loads(disk.storage)
        data["partitions"][1]["size"] = 62 * GIB // disk.sector
        self.assertEqual(free_space.gaps(free_space.canonical(data), disk.size), [])

    def test_postcondition_preserves_every_old_entry_and_rejects_unexpected_changes(self):
        disk = fixture()
        layout = free_space.plan(disk, free_space.gaps(disk.storage, disk.size)[0]["id"])
        data = json.loads(disk.storage)
        for row in layout:
            data["partitions"].append(dict(node=disk.path + str(row["number"]), start=row["startMiB"] * MIB // 512,
                                          size=row["sizeMiB"] * MIB // 512, type=free_space.ESP,
                                          uuid=f"00000000-0000-4000-8000-{row['number']:012d}"))
        def command(args):
            return subprocess.CompletedProcess(args, 0, json.dumps({"partitiontable": data}), "")
        free_space.verify_preserved(disk, layout, command)
        data["partitions"][1]["name"] = "modified"
        with self.assertRaises(Refused):
            free_space.verify_preserved(disk, layout, command)

    def test_windows_discovery_is_read_only_and_generated_code_has_no_caller_commands(self):
        nodes = [{"type": "part", "parttype": free_space.ESP, "fstype": "vfat", "uuid": "1234-abCD", "path": "/dev/sda1"}]
        command = Mock(return_value=subprocess.CompletedProcess([], 0, "bootmgfw.efi", ""))
        entries = windows_boot.discover(nodes, command)
        self.assertEqual(entries, [{"uuid": "1234-ABCD", "path": "/dev/sda1"}])
        self.assertEqual(command.call_args.args[0][:4], ["/usr/bin/mdir", "-b", "-i", "/dev/sda1"])
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            windows_boot.configure(root, entries, write)
            script = root / "etc/grub.d/41_seq_windows"
            self.assertEqual(script.stat().st_mode & 0o777, 0o755)
            self.assertIn("search --no-floppy --fs-uuid --set=root 1234-ABCD", script.read_text())
            self.assertIn("chainloader /EFI/Microsoft/Boot/bootmgfw.efi", script.read_text())
            with self.assertRaises(Refused):
                windows_boot.configure(root, [{"uuid": "1234-ABCD;reboot"}], write)
        with self.assertRaises(Refused):
            windows_boot.discover(nodes * 2, command)

    def test_windows_firmware_entries_cannot_disappear(self):
        before = {"Boot0001": "Boot0001* Windows Boot Manager HD(1,...)"}
        command = Mock(return_value=subprocess.CompletedProcess([], 0, before["Boot0001"] + "\n", ""))
        windows_boot.verify_firmware(before, command)
        command.return_value = subprocess.CompletedProcess([], 0, "Boot0002* SeqLinux\n", "")
        with self.assertRaises(Refused):
            windows_boot.verify_firmware(before, command)


class GraphicsDriverTest(unittest.TestCase):
    def test_real_pci_fields_pick_rtx4060_not_audio_or_unknown_legacy_nvidia(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            card = root / "0000:01:00.0"
            card.mkdir()
            for key, value in (("class", "0x030000"), ("vendor", "0x10de"), ("device", "0x2882")):
                (card / key).write_text(value + "\n")
            info = graphics.detect(root)
            self.assertEqual(info, {"driver": "nvidia-open", "devices": ["2882"]})
            self.assertIn("nvidia-open", graphics.packages(info))
            (card / "class").write_text("0x040300")
            self.assertEqual(graphics.detect(root)["driver"], "mesa")
            (card / "class").write_text("0x030000")
            (card / "device").write_text("0x1b80")
            with self.assertRaises(Refused):
                graphics.detect(root)

    def test_nvidia_configuration_is_target_only_and_not_written_for_intel(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            graphics.configure(root, {"driver": "mesa"}, write)
            self.assertFalse((root / "etc/modprobe.d/seq-nvidia.conf").exists())
            graphics.configure(root, {"driver": "nvidia-open", "devices": ["2882"]}, write)
            self.assertIn("modeset=1", (root / "etc/modprobe.d/seq-nvidia.conf").read_text())
            self.assertIn("nvidia_drm", (root / "etc/mkinitcpio.conf.d/seq-nvidia.conf").read_text())


if __name__ == "__main__":
    unittest.main()
