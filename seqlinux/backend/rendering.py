"""Explicit user rendering preferences; never change the compositor environment."""
import json
from pathlib import Path
import subprocess
import sys

HELPER = Path.home() / ".local/bin/seq-render"


def call(*arguments):
    if not HELPER.is_file():
        raise RuntimeError("The SeqLinux rendering helper is not installed")
    result = subprocess.run([sys.executable, str(HELPER), *arguments], capture_output=True,
                            text=True, timeout=5)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or "Rendering helper failed")
    return json.loads(result.stdout)


def get():
    if not HELPER.is_file():
        return {"available": False, "requested": "auto", "effective": "not installed",
                "reason": "The rendering helper is not installed in this user account"}
    return {"available": True, **call("status")}


def apply(payload):
    if set(payload) != {"mode"} or payload["mode"] not in ("auto", "gpu", "software"):
        raise ValueError("Choose Auto, GPU or Software")
    call("set", payload["mode"])


def restart():
    # Reuse the independent session guard before touching a user service.
    guard = Path.home() / ".local/bin/seqshell-session"
    subprocess.run(["/usr/bin/bash", str(guard), "check"], check=True, capture_output=True, timeout=5)
    subprocess.run(["/usr/bin/systemctl", "--user", "--no-block", "restart", "seqshell.service"],
                   check=True, capture_output=True, timeout=5)
