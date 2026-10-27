#!/usr/bin/python3
"""Line-delimited JSON worker. Inspection is read-only; install is ISO-only."""
import json
import os
from pathlib import Path
import stat
import sys

# This check precedes imports from sibling modules when invoked with privilege.
# The packaged launcher uses python -I; no caller PYTHONPATH or user site loads.
if os.geteuid() == 0 and sys.argv[1:] in (["install"], ["inspect"], ["logs"]):
    package = Path(__file__).resolve().parent
    for entry in [package, *package.parents, *package.rglob("*")]:
        info = entry.stat()
        if entry.is_symlink() or info.st_uid != 0 or info.st_mode & (stat.S_IWGRP | stat.S_IWOTH):
            print(json.dumps({"event": "error", "message": "The installer engine is not a trusted system package."}))
            sys.exit(1)

sys.path.insert(0, str(Path(__file__).resolve().parent))
from host import inspect
from policy import Refused

pipe_closed = False


def emit(value):
    global pipe_closed
    if not pipe_closed:
        try:
            print(json.dumps(value), flush=True)
        except BrokenPipeError:
            # A UI crash must not interrupt filesystem operations in its worker.
            pipe_closed = True


def main():
    if sys.argv[1:] == ["logs"]:
        from diagnostics import collect
        emit(collect())
        return 0
    if sys.argv[1:] == ["inspect"]:
        environment, errors, disks = inspect()
        emit({"event": "inspection", "ready": not errors, "errors": errors,
              "environment": environment, "disks": [disk.view() for disk in disks]})
        return 0
    if sys.argv[1:] != ["install"]:
        raise Refused("Usage: engine/main.py {inspect|install|logs}")
    raw = sys.stdin.buffer.read(65537)
    if len(raw) > 65536:
        raise Refused("Installation request is too large.")
    try:
        request = json.loads(raw)
    except (ValueError, UnicodeError):
        raise Refused("Invalid installation request JSON.")
    del raw
    from runner import install
    install(request, emit)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Refused as error:
        emit({"event": "error", "message": str(error)})
        sys.exit(1)
    except Exception as error:
        # Do not stringify arbitrary parsing exceptions or input-bearing objects.
        emit({"event": "error", "message": "Installer failure: " + type(error).__name__
              + ". Open Diagnostics or run seq-installer-logs; the target may be incomplete."})
        sys.exit(1)
