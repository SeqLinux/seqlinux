"""Select signed distribution drivers from actual PCI display devices, not usernames."""
import json
from pathlib import Path
from policy import Refused
import legacy_driver


def detect(sysfs=Path("/sys/bus/pci/devices")):
    supported = set(json.loads(Path(__file__).with_name("nvidia-open-ids.json").read_text())["deviceIds"])
    nvidia = []
    for device in sorted(sysfs.iterdir()):
        if (device / "class").read_text().strip().lower().startswith("0x03"):
            if (device / "vendor").read_text().strip().lower() == "0x10de":
                identifier = (device / "device").read_text().strip().lower().removeprefix("0x")
                nvidia.append(identifier)
    if nvidia and set(nvidia) == {"134d"} and legacy_driver.LIVE.is_dir():
        return {"driver": "nvidia-580xx", "devices": nvidia}
    if any(identifier not in supported for identifier in nvidia):
        raise Refused("An NVIDIA GPU is outside the reviewed nvidia-open support list. No automatic driver guessed.")
    return {"driver": "nvidia-open" if nvidia else "mesa", "devices": nvidia}


def packages(info):
    if info.get("driver") == "nvidia-580xx":
        return ["nvidia-580xx-dkms=580.196.07-1", "nvidia-580xx-utils=580.196.07-1", "linux-headers", "nvidia-prime", "egl-wayland"]
    if info.get("driver") == "nvidia-open":
        return ["nvidia-open", "nvidia-utils", "egl-wayland"]
    if info.get("driver") == "mesa":
        return []
    raise Refused("Unsupported graphics driver selection.")


def configure(root, info, write):
    if info["driver"] not in ("nvidia-open", "nvidia-580xx"):
        return
    write(root, "etc/modprobe.d/seq-nvidia.conf", "options nvidia_drm modeset=1 fbdev=1\n")
    write(root, "etc/mkinitcpio.conf.d/seq-nvidia.conf",
          'MODULES+=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)\n')
    if info["driver"] == "nvidia-580xx":
        write(root, "etc/modprobe.d/seq-legacy-nouveau.conf", "blacklist nouveau\n")
    write(root, "usr/share/seqlinux/graphics.json", json.dumps(info, indent=2) + "\n")
