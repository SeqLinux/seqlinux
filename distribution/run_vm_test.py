#!/usr/bin/env python3
"""Boot an ISO using only a new sparse disk file; never attach host devices."""
import argparse
import json
import os
from pathlib import Path
import shutil


def launch(image, tools, directory, display_model="virtio-vga", cpu_model="host",
           disk_model="virtio", sector_size=512, media_device="cdrom", memory=4096, second_disk=False,
           tail_kib=0):
    if os.geteuid() == 0:
        raise ValueError("Run the test VM as a normal user.")
    if tail_kib not in (0, 512):
        raise ValueError("QA disk tail must be zero or 512 KiB")
    disk_bytes = 64 * 1024 ** 3 + tail_kib * 1024
    image, tools, directory = image.resolve(), tools.resolve(), directory.resolve()
    if not image.is_file() or image.suffix != ".iso" or str(image).startswith("/dev/"):
        raise ValueError("Select an existing ISO file, not a device.")
    if any("," in str(path) for path in (image, tools, directory)):
        raise ValueError("QEMU test paths must not contain commas.")
    binary = tools / "usr/bin/qemu-system-x86_64"
    code = tools / "usr/share/edk2/x64/OVMF_CODE.4m.fd"
    variables = tools / "usr/share/edk2/x64/OVMF_VARS.4m.fd"
    if not all(path.is_file() for path in (binary, code, variables)):
        raise ValueError("Fetch the signed private QEMU tools first.")
    directory.mkdir(parents=True, mode=0o700, exist_ok=False)
    with (directory / "target.raw").open("xb") as disk:
        disk.truncate(disk_bytes)
    extra = []
    if second_disk:
        if disk_model != "sata":
            raise ValueError("The two-disk QA fixture uses SATA only")
        with (directory / "secondary.raw").open("xb") as disk:
            disk.truncate(64 * 1024 ** 3)
        extra = ["-drive", f"file={directory / 'secondary.raw'},format=raw,if=none,id=secondary",
                 "-device", "ide-hd,bus=ide.1,drive=secondary,serial=SEQSECONDTEST"]
    shutil.copyfile(variables, directory / "OVMF_VARS.fd")
    (directory / "test-vm.json").write_text(json.dumps({"image": str(image), "virtualDisk": "target.raw",
        "physicalDevices": [], "displayModel": display_model, "cpuModel": cpu_model,
        "diskModel": disk_model, "sectorSize": sector_size, "mediaDevice": media_device, "memoryMiB": memory,
        "testOnly": True, "secondDisk": second_disk, "diskBytes": disk_bytes}, indent=2))
    if disk_model not in ("virtio", "sata", "nvme") or sector_size not in (512, 4096) or media_device not in ("cdrom", "usb"):
        raise ValueError("Unsupported test device configuration")
    target = {"virtio": "virtio-blk-pci", "sata": "ide-hd,bus=ide.0", "nvme": "nvme"}[disk_model]
    target += f",drive=target,serial=SEQINSTALLTEST,logical_block_size={sector_size},physical_block_size={sector_size}"
    if media_device == "usb":
        target += ",bootindex=2"
    media = (["-cdrom", str(image), "-boot", "order=d"] if media_device == "cdrom" else
             ["-drive", f"file={image},format=raw,if=none,id=installer,readonly=on",
              "-device", "usb-storage,drive=installer,removable=on,bootindex=1"])
    args = [str(binary), "-name", "seq-installer-test", "-machine", "q35,accel=kvm", "-cpu", cpu_model,
            "-m", str(memory), "-smp", "2", "-L", str(tools / "usr/share/qemu"),
            "-drive", f"if=pflash,format=raw,readonly=on,file={code}",
            "-drive", f"if=pflash,format=raw,file={directory / 'OVMF_VARS.fd'}",
            "-drive", f"file={directory / 'target.raw'},format=raw,if=none,id=target",
            "-device", target, *extra, "-device", display_model,
            "-device", "qemu-xhci", "-device", "usb-tablet", *media, "-netdev", "user,id=n0",
            "-device", "virtio-net-pci,netdev=n0,romfile=", "-device", "virtio-serial-pci",
            "-chardev", f"socket,path={directory / 'qga.sock'},server=on,wait=off,id=qga0",
            "-device", "virtserialport,chardev=qga0,name=org.qemu.guest_agent.0",
            "-qmp", f"unix:{directory / 'qmp.sock'},server=on,wait=off", "-display", "none",
            "-serial", f"file:{directory / 'serial.log'}", "-pidfile", str(directory / "qemu.pid")]
    environment = dict(os.environ, LD_LIBRARY_PATH=str(tools / "usr/lib"), QEMU_MODULE_DIR=str(tools / "usr/lib/qemu"))
    os.execve(binary, args, environment)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--image", type=Path, required=True)
    parser.add_argument("--tools", type=Path, required=True)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--display-model", choices=("virtio-vga", "VGA"), default="virtio-vga")
    parser.add_argument("--cpu-model", choices=("host", "kvm64"), default="host")
    parser.add_argument("--disk-model", choices=("virtio", "sata", "nvme"), default="virtio")
    parser.add_argument("--sector-size", type=int, choices=(512, 4096), default=512)
    parser.add_argument("--media-device", choices=("cdrom", "usb"), default="cdrom")
    parser.add_argument("--memory", type=int, choices=(4096, 8192, 16384), default=4096)
    parser.add_argument("--second-disk", action="store_true", help="Add a second new private SATA disk file for dual-boot QA")
    parser.add_argument("--tail-kib", type=int, choices=(0, 512), default=0,
                        help="Append 512 KiB to test non-integral-MiB physical-disk geometry")
    args = parser.parse_args()
    launch(args.image, args.tools, args.directory, args.display_model, args.cpu_model,
           args.disk_model, args.sector_size, args.media_device, args.memory, args.second_disk, args.tail_kib)
