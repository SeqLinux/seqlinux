"""Edit one static Lua binding argument; preserve actions, flags and dynamic loops."""
import hashlib
import json
import os
from pathlib import Path
import re
import tempfile
import time
from common import CONFIG_HOME, STATE_HOME, run, state, save_section, lock

SOURCE = CONFIG_HOME / "hypr/seqlinux/keybinds.lua"
PATTERN = re.compile(r'hl\.bind\(\s*((?:mainMod\s*\.\.\s*)?"(?:[^"\\]|\\.)*")\s*,')
MODIFIERS = {"SUPER": 64, "SHIFT": 1, "CTRL": 4, "ALT": 8}


def normalize(value: str) -> str:
    parts = [part.strip() for part in value.split("+")]
    if not parts or any(not part for part in parts):
        raise ValueError("Enter a shortcut such as SUPER + SHIFT + F")
    modifiers = [part.upper().replace("CONTROL", "CTRL") for part in parts[:-1]]
    if any(part not in MODIFIERS for part in modifiers) or len(set(modifiers)) != len(modifiers):
        raise ValueError("Allowed modifiers: SUPER, SHIFT, CTRL, ALT")
    key = parts[-1]
    if not re.fullmatch(r"[A-Za-z0-9_]{1,40}", key):
        raise ValueError("Use a named key, letter or function key")
    return " + ".join([part for part in MODIFIERS if part in modifiers] + [key])


def parse(source: str) -> list:
    entries = []
    main_mod = re.search(r'local\s+mainMod\s*=\s*"([A-Z]+)"', source)
    for number, line in enumerate(source.splitlines(keepends=True)):
        match = PATTERN.search(line)
        if not match:
            continue
        expression = match.group(1)
        body = line[match.end():].strip()
        key = json.loads(re.search(r'"(?:[^"\\]|\\.)*"', expression).group())
        if expression.startswith("mainMod"):
            key = (main_mod.group(1) if main_mod else "SUPER") + key
        title = line.split("--", 1)[1].strip() if "--" in line else "Application launcher" if "exec_cmd(launcher)" in body else "Shortcut"
        editable = "mouse:" not in key and "release = true" not in body
        entries.append({"id": hashlib.sha256(body.encode()).hexdigest()[:16], "title": title,
                        "key": key.strip(), "editable": editable, "line": number,
                        "start": match.start(1), "end": match.end(1), "expression": expression})
    return entries


def get() -> dict:
    source = SOURCE.read_bytes().decode()
    return {"bindings": parse(source), "source": str(SOURCE), "runtimeCount": len(json.loads(run(["hyprctl", "binds", "-j"]))),
            "defaultKeys": {key: value["key"] for key, value in state().get("shortcutDefaults", {}).items()},
            "note": "Static shortcuts are editable. Workspace loops and mouse gestures are preserved; configure the Super tap above."}


def replace_key(source: str, identifier: str, key: str, expression: str | None = None) -> str:
    entry = next((item for item in parse(source) if item["id"] == identifier), None)
    if not entry or not entry["editable"]:
        raise ValueError("Shortcut is not a supported static binding")
    lines = source.splitlines(keepends=True)
    line = lines[entry["line"]]
    replacement = json.dumps(key)
    if expression is not None:
        if not re.fullmatch(r'(?:mainMod\s*\.\.\s*)?"(?:[^"\\]|\\.)*"', expression):
            raise ValueError("Invalid original binding expression")
        replacement = expression
    lines[entry["line"]] = line[:entry["start"]] + replacement + line[entry["end"]:]
    return "".join(lines)


def apply(payload: dict) -> None:
    with lock("shortcuts"):
        _apply(payload)


def _apply(payload: dict) -> None:
    source = SOURCE.read_bytes().decode()
    entry = next((item for item in parse(source) if item["id"] == payload.get("id")), None)
    if not entry:
        raise ValueError("Shortcut changed; refresh the list")
    key = normalize(payload.get("key", ""))
    if key.lower() == normalize(entry["key"]).lower():
        return
    parts = key.split(" + ")
    mask = sum(MODIFIERS[modifier] for modifier in parts[:-1])
    active = json.loads(run(["hyprctl", "binds", "-j"]))
    if any(bind.get("modmask") == mask and bind.get("key", "").lower() == parts[-1].lower()
           and not bind.get("release") and not bind.get("submap") for bind in active):
        raise ValueError("This shortcut is already assigned")
    defaults = state().get("shortcutDefaults", {})
    defaults.setdefault(entry["id"], {"key": entry["key"], "expression": entry["expression"]})
    original = defaults[entry["id"]]
    expression = original["expression"] if key.lower() == normalize(original["key"]).lower() else None
    changed = replace_key(source, entry["id"], key, expression)
    fd, temporary = tempfile.mkstemp(prefix=".seqconf-bind-", suffix=".lua", dir=SOURCE.parent)
    replaced = False
    permissions = SOURCE.stat().st_mode & 0o777
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(changed.encode())
        run(["luac", "-p", temporary])
        backups = STATE_HOME / "backups/keybinds"
        backups.mkdir(parents=True, exist_ok=True)
        (backups / f"keybinds-{time.time_ns()}.lua").write_bytes(source.encode())
        os.chmod(temporary, permissions)
        os.replace(temporary, SOURCE)
        replaced = True
        run(["hyprctl", "reload"])
        errors = run(["hyprctl", "configerrors"])
        if errors:
            raise RuntimeError("Configuration error: " + errors)
        save_section("shortcutDefaults", defaults)
    except Exception as error:
        if replaced:
            # Restore atomically even if reload times out or persistence fails.
            fd, temporary = tempfile.mkstemp(prefix=".seqconf-bind-", suffix=".lua", dir=SOURCE.parent)
            with os.fdopen(fd, "wb") as stream:
                stream.write(source.encode())
                stream.flush()
                os.fsync(stream.fileno())
            os.chmod(temporary, permissions)
            os.replace(temporary, SOURCE)
            try:
                run(["hyprctl", "reload"])
            except Exception as rollback_error:
                raise RuntimeError(f"Original file restored, but reload failed: {rollback_error}; edit failed: {error}") from error
            raise RuntimeError(f"Original binding restored: {error}") from error
        raise
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def reset(payload: dict) -> None:
    original = state().get("shortcutDefaults", {}).get(payload.get("id"))
    if not original:
        raise ValueError("No previous shortcut is saved for this action")
    apply({"id": payload["id"], "key": original["key"]})
