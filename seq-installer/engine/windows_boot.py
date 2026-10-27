"""Discover Windows EFI loaders read-only and generate fixed GRUB chainload entries.

Never mount NTFS, copy a Windows loader, change the Windows ESP or run os-prober.
The firmware's existing Windows entries remain independent recovery paths.
"""
import re
from policy import Refused, walk_devices
from free_space import ESP


def discover(nodes, command):
    result, seen = [], set()
    for node in nodes:
        for part in walk_devices(node):
            identifier = part.get("uuid") or ""
            if (part.get("type") != "part" or (part.get("parttype") or "").lower() != ESP
                    or part.get("fstype") != "vfat" or not re.fullmatch(r"[0-9a-fA-F]{4}-[0-9a-fA-F]{4}", identifier)):
                continue
            reply = command(["/usr/bin/mdir", "-b", "-i", part["path"], "::/EFI/Microsoft/Boot/bootmgfw.efi"])
            if reply.returncode == 0:
                if identifier.upper() in seen:
                    raise Refused("Duplicate Windows EFI filesystem UUIDs; resolve the ambiguity before installing.")
                seen.add(identifier.upper())
                result.append({"uuid": identifier.upper(), "path": part["path"]})
    return result


def configure(root, entries, write):
    if not entries:
        return
    text = '#!/bin/sh\nexec tail -n +3 "$0"\n'
    for entry in entries:
        identifier = entry["uuid"]
        if not re.fullmatch(r"[0-9A-F]{4}-[0-9A-F]{4}", identifier):
            raise Refused("Invalid Windows EFI filesystem identifier.")
        text += (f"menuentry 'Windows Boot Manager ({identifier})' --id seq-windows-{identifier} {{\n"
                 "    insmod part_gpt\n    insmod fat\n"
                 f"    search --no-floppy --fs-uuid --set=root {identifier}\n"
                 "    chainloader /EFI/Microsoft/Boot/bootmgfw.efi\n}\n")
    write(root, "etc/grub.d/41_seq_windows", text, 0o755)


def firmware_entries(command):
    reply = command(["/usr/bin/efibootmgr", "-v"])
    if reply.returncode:
        raise Refused("Cannot inspect UEFI boot entries before installation.")
    return {line[:8]: line for line in reply.stdout.splitlines()
            if re.match(r"^Boot[0-9A-Fa-f]{4}[ *]", line) and "windows boot manager" in line.lower()}


def verify_firmware(before, command):
    after = firmware_entries(command)
    if any(after.get(key) != value for key, value in before.items()):
        raise Refused("An existing Windows firmware entry changed; inspect boot recovery before rebooting.")


def verify_menu(root, entries):
    config = (root / "boot/grub/grub.cfg").read_text()
    if any("seq-windows-" + item["uuid"] not in config for item in entries):
        raise Refused("The generated GRUB menu is missing a detected Windows boot entry.")
