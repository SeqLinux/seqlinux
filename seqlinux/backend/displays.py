"""Transactional Hyprland Lua monitor changes with a shell-independent watchdog."""
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import uuid
from common import STATE_HOME, atomic_json, run, state, save_section, lock

PENDING = STATE_HOME / "display-preview.json"


def monitors():
    return json.loads(run(["hyprctl", "monitors", "all", "-j"]))


def get() -> dict:
    with lock("displays"):
        pending = json.loads(PENDING.read_text()) if PENDING.exists() else None
    return {"monitors": monitors(), "pending": pending, "saved": state().get("displays", {})}


def from_monitor(monitor: dict) -> dict:
    return {"output": monitor["name"], "mode": f'{monitor["width"]}x{monitor["height"]}@{monitor["refreshRate"]}',
            "scale": monitor.get("scale", 1), "x": monitor.get("x", 0), "y": monitor.get("y", 0),
            "transform": monitor.get("transform", 0), "disabled": monitor.get("disabled", False)}


def validate(payload: dict, current: list, check_layout=True) -> dict:
    selected = next((monitor for monitor in current if monitor["name"] == payload.get("output")), None)
    if not selected:
        raise ValueError("Display is no longer connected")
    mode = str(payload.get("mode", "preferred")).removesuffix("Hz")
    modes = [value.removesuffix("Hz") for value in selected.get("availableModes", [])]
    if mode != "preferred" and mode not in modes:
        exact = re.fullmatch(r"(\d+)x(\d+)@(\d+(?:\.\d+)?)", mode)
        unchanged = exact and int(exact[1]) == selected["width"] and int(exact[2]) == selected["height"] and abs(float(exact[3]) - selected.get("refreshRate", 0)) < 0.05
        if not unchanged:
            raise ValueError("Select an advertised display mode")
    scale = float(payload.get("scale", selected.get("scale", 1)))
    if not math.isfinite(scale) or not 0.5 <= scale <= 3:
        raise ValueError("Scale must be between 0.5 and 3")
    resolution = re.match(r"(\d+)x(\d+)", (modes[0] if modes else "") if mode == "preferred" else mode)
    width, height = (map(int, resolution.groups()) if resolution else (selected["width"], selected["height"]))
    if any(abs(size / scale - round(size / scale)) > 0.01 for size in (width, height)):
        raise ValueError("Scale must produce whole logical pixels; try 1, 1.25, 1.5, 2 or 4/3")
    x, y = int(payload.get("x", 0)), int(payload.get("y", 0))
    rotation = int(payload.get("transform", 0))
    if not -16000 <= x <= 16000 or not -16000 <= y <= 16000 or rotation not in range(8):
        raise ValueError("Invalid display position or rotation")
    disabled = bool(payload.get("disabled", False))
    if check_layout and disabled and not any(not monitor.get("disabled") and monitor["name"] != selected["name"] for monitor in current):
        raise ValueError("The last active display cannot be disabled")
    if check_layout and not disabled:
        logical_width, logical_height = width / scale, height / scale
        if rotation % 2:
            logical_width, logical_height = logical_height, logical_width
        for other in current:
            if other["name"] == selected["name"] or other.get("disabled"):
                continue
            ow, oh = other["width"] / other["scale"], other["height"] / other["scale"]
            if other.get("transform", 0) % 2:
                ow, oh = oh, ow
            if x < other["x"] + ow and x + logical_width > other["x"] and y < other["y"] + oh and y + logical_height > other["y"]:
                raise ValueError("Displays cannot overlap; adjust X/Y using logical pixels")
    return {"output": selected["name"], "mode": mode, "scale": scale, "x": x, "y": y,
            "transform": rotation, "disabled": disabled}


def apply(config: dict) -> None:
    apply_many([config])


def monitor_expression(config: dict) -> str:
    # All strings are JSON-quoted Lua-compatible strings; numbers are validated.
    fields = ["output=" + json.dumps(config["output"]), "disabled=" + str(config.get("disabled", False)).lower()]
    if not config.get("disabled"):
        fields += ["mode=" + json.dumps(config["mode"]), f'scale={config["scale"]}',
                   "position=" + json.dumps(f'{config["x"]}x{config["y"]}'), f'transform={config["transform"]}']
    return "hl.monitor({" + ",".join(fields) + "})"


def apply_many(configs: list) -> None:
    if not configs:
        return
    # One Lua evaluation prevents frames between layout changes, e.g. swapping outputs.
    reply = run(["hyprctl", "eval", ";".join(monitor_expression(config) for config in configs)])
    if reply != "ok":
        raise RuntimeError(reply)


def configs(value):
    """Read previews created by both the old single-output and new layout UI."""
    return value if isinstance(value, list) else [value]


def validate_layout(payload: dict, current: list) -> list:
    proposals = payload.get("layout")
    if not isinstance(proposals, list) or not proposals or len(proposals) > 32:
        raise ValueError("Select at least one connected display")
    names = [item.get("output") for item in proposals if isinstance(item, dict)]
    if len(names) != len(proposals) or len(set(names)) != len(names):
        raise ValueError("Each display must occur once in the layout")
    # Validate against final geometry, not against other outputs' old positions.
    final = [dict(monitor) for monitor in current]
    for item in proposals:
        selected = next((monitor for monitor in final if monitor["name"] == item["output"]), None)
        if selected is None:
            raise ValueError("Display is no longer connected")
        checked = validate(item, current, check_layout=False)
        mode = checked["mode"]
        if mode == "preferred":
            mode = next(iter(selected.get("availableModes", [])), "")
        resolution = re.match(r"(\d+)x(\d+)", mode)
        if resolution:
            selected["width"], selected["height"] = map(int, resolution.groups())
        selected.update({key: checked[key] for key in ("x", "y", "scale", "transform", "disabled")})
    if not any(not monitor.get("disabled") for monitor in final):
        raise ValueError("The last active display cannot be disabled")
    return [validate(item, final) for item in proposals]


def preview(payload: dict) -> None:
    with lock("displays"):
        _preview(payload)


def _preview(payload: dict) -> None:
    if PENDING.exists():
        raise ValueError("Keep or revert the existing preview first")
    current = monitors()
    candidate = validate_layout(payload, current) if "layout" in payload else [validate(payload, current)]
    # Auto-position rules can move outputs not explicitly edited. Pin and snapshot
    # the entire layout so both Keep and Revert preserve all neighbouring outputs.
    before = [from_monitor(monitor) for monitor in current]
    edits = {item["output"]: item for item in candidate}
    candidate = [edits.get(item["output"], item) for item in before]
    pending = {"token": uuid.uuid4().hex, "before": before, "candidate": candidate, "deadline": int(time.time() * 1000) + 20000}
    atomic_json(PENDING, pending)
    # The watchdog outlives Quickshell so a vanished UI still gets a safe rollback.
    with (STATE_HOME / "display-watchdog.log").open("a") as log:
        subprocess.Popen([sys.executable, str(Path(__file__).with_name("main.py")), "displays", "watchdog", pending["token"]],
                         stdout=log, stderr=log, start_new_session=True)
    try:
        apply_many(candidate)
    except Exception:
        _revert()
        raise


def confirm() -> None:
    with lock("displays"):
        _confirm()


def _confirm() -> None:
    if not PENDING.exists():
        raise ValueError("Preview has already expired")
    pending = json.loads(PENDING.read_text())
    if time.time() * 1000 >= pending["deadline"]:
        _revert()
        raise ValueError("Preview has expired and was reverted")
    saved = state().get("displays", {})
    for candidate in configs(pending["candidate"]):
        saved[candidate["output"]] = candidate
    save_section("displays", saved)
    PENDING.unlink(missing_ok=True)


def revert() -> None:
    with lock("displays"):
        _revert()


def _revert() -> None:
    if PENDING.exists():
        pending = json.loads(PENDING.read_text())
        current = monitors()
        previous = [item for item in configs(pending["before"]) if any(monitor["name"] == item["output"] for monitor in current)]
        if previous and not any(not item.get("disabled") for item in previous) and not any(not monitor.get("disabled") and monitor["name"] not in [item["output"] for item in previous] for monitor in current):
            previous = [item for item in previous if not item.get("disabled")]
        apply_many(previous)
        PENDING.unlink(missing_ok=True)


def watchdog(token: str) -> None:
    time.sleep(20.2)
    with lock("displays"):
        if PENDING.exists() and json.loads(PENDING.read_text()).get("token") == token:
            _revert()


def restore() -> None:
    with lock("displays"):
        _restore()


def _restore() -> None:
    if PENDING.exists():
        return
    current = monitors()
    for config in state().get("displays", {}).values():
        if any(monitor["name"] == config["output"] for monitor in current):
            if config.get("disabled") and not any(not monitor.get("disabled") and monitor["name"] != config["output"] for monitor in current):
                continue
            apply(config)
            current = monitors()
