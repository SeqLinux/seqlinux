"""Report project metadata separately from the actual host distribution."""
import json
import os
from pathlib import Path
import platform
import shlex
import shutil
from common import CONFIG_HOME, STATE_FILE, read, run


def get() -> dict:
    manifest = Path(__file__).resolve().parent.parent / "config/seqconf.json"
    conf = json.loads(manifest.read_text())
    override = CONFIG_HOME / "seqlinux/seqconf.json"
    if override.exists():
        user_conf = json.loads(override.read_text())
        if not isinstance(user_conf, dict):
            raise ValueError("SeqConf must be a JSON object")
        conf.update({key: value for key, value in user_conf.items() if key in conf and isinstance(value, type(conf[key]))})
    os_info = {}
    for line in read("/etc/os-release").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            parsed = shlex.split(value)
            os_info[key] = parsed[0] if parsed else ""
    packages = []
    if shutil.which("pacman"):
        # Optional tools must not hide the rest of the machine information.
        for package in ["quickshell", "qt6-base", "hyprland", "awww"]:
            try:
                packages.append(run(["pacman", "-Q", package]))
            except RuntimeError:
                packages.append(package + " — not installed")
    memory = next((line.split()[1] for line in read("/proc/meminfo").splitlines() if line.startswith("MemTotal:")), "0")
    cpu = next((line.split(":", 1)[1].strip() for line in read("/proc/cpuinfo").splitlines() if line.startswith("model name")), platform.machine())
    return {"conf": conf, "manifest": str(manifest), "override": str(override), "stateFile": str(STATE_FILE),
            "os": os_info.get("PRETTY_NAME", "Unknown Linux distribution"), "kernel": platform.release(),
            "osVersion": os_info.get("VERSION_ID", ""), "osBuild": os_info.get("BUILD_ID", ""),
            "architecture": platform.machine(), "hostname": platform.node(), "cpu": cpu,
            "memoryGiB": round(int(memory) / 1048576, 1), "model": read("/sys/class/dmi/id/product_version"),
            "runtimeVersion": run(["qs", "--version"]), "packages": "\n".join(packages),
            "desktop": os.environ.get("XDG_CURRENT_DESKTOP", ""), "sessionType": os.environ.get("XDG_SESSION_TYPE", "Wayland")}
