"""Shared, unprivileged SeqConf backend utilities. Never execute interpolated shell text."""
from __future__ import annotations

import json
import os
from pathlib import Path
import subprocess
import tempfile
import fcntl
from contextlib import contextmanager

CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
STATE_HOME = Path(os.environ.get("SEQSHELL_SEQCONF_STATE_DIR", CONFIG_HOME / "seqlinux"))
STATE_FILE = STATE_HOME / "seqconf-state.json"


def run(args: list[str], timeout: int = 15) -> str:
    result = subprocess.run(args, capture_output=True, text=True, timeout=timeout,
                            env={**os.environ, "LC_ALL": "C"})
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip() or f"{args[0]} failed")
    return result.stdout.strip()


def atomic_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=".seqconf-", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            json.dump(data, stream, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def state() -> dict:
    if not STATE_FILE.exists():
        return {"schemaVersion": 1}
    data = json.loads(STATE_FILE.read_text())
    if not isinstance(data, dict) or data.get("schemaVersion") != 1:
        raise ValueError("Unsupported or malformed SeqConf state; restore its backup before editing.")
    return data


def save_section(name: str, value) -> None:
    with lock("state"):
        data = state()
        data[name] = value
        atomic_json(STATE_FILE, data)


@contextmanager
def lock(name: str):
    """Serialize competing helpers without granting any additional permissions."""
    STATE_HOME.mkdir(parents=True, exist_ok=True)
    with (STATE_HOME / ("." + name + ".lock")).open("a") as stream:
        os.chmod(stream.name, 0o600)
        fcntl.flock(stream, fcntl.LOCK_EX)
        yield


def read(path: str | Path, default="") -> str:
    try:
        return Path(path).read_text().strip()
    except OSError:
        return default


def launch_gui(args: list[str], window_class: str | None = None) -> None:
    """Keep diagnostics from external editors without retaining any credentials."""
    STATE_HOME.mkdir(parents=True, exist_ok=True)
    log = STATE_HOME / "external-editors.log"
    with log.open("a") as stream:
        subprocess.Popen(args, stdout=stream, stderr=stream, start_new_session=True)
    if window_class and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        # Existing single-instance editors may remain on another workspace.
        import time
        for _ in range(15):
            clients = json.loads(run(["hyprctl", "clients", "-j"]))
            editor = next((client for client in clients if client.get("class") == window_class and client.get("mapped")), None)
            if editor:
                selector = json.dumps("address:" + editor["address"])
                reply = run(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({window=" + selector + "}))"])
                if reply != "ok":
                    raise RuntimeError(reply)
                return
            time.sleep(0.2)
        raise RuntimeError(f"Editor window did not appear; see {log}")


def ensure_auth_agent() -> None:
    """Use the installed graphical polkit agent; never grant new policy privileges."""
    # Registering twice is rejected by polkit, so first check known agent processes.
    active = subprocess.run(["pgrep", "-u", str(os.getuid()), "-f",
                             "polkit-kde-authentication-agent|polkit-gnome-authentication-agent|hyprpolkitagent"],
                            capture_output=True).returncode == 0
    if active:
        return
    candidates = ["/usr/lib/polkit-kde-authentication-agent-1",
                  "/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1",
                  "/usr/lib/hyprpolkitagent"]
    for candidate in candidates:
        if Path(candidate).is_file():
            log = STATE_HOME / "polkit-agent.log"
            log.parent.mkdir(parents=True, exist_ok=True)
            with log.open("a") as stream:
                subprocess.Popen([candidate], stdout=stream, stderr=stream, start_new_session=True)
            import time
            time.sleep(0.5)
            return
    raise RuntimeError("No graphical polkit agent installed. Account/disk administration is unavailable.")
