#!/usr/bin/env python3
"""Small JSON command interface; feature implementations are separate modules."""
import json
import sys
sys.dont_write_bytecode = True
import about
import displays
import illumination
import idle
import rendering
import shortcuts
import storage
import users
import wallpapers

MODULES = {"about": about, "wallpapers": wallpapers, "illumination": illumination,
           "displays": displays, "shortcuts": shortcuts, "storage": storage, "users": users,
           "rendering": rendering, "idle": idle}


def execute(feature, action, payload):
    if action == "restore" and feature == "desktop":
        errors = []
        for module in (wallpapers, displays):
            try:
                module.restore()
            except Exception as error:
                errors.append(str(error))
        if errors:
            raise RuntimeError("; ".join(errors))
        return {}
    module = MODULES[feature]
    if action == "get":
        pass
    elif feature == "wallpapers" and action == "apply":
        wallpapers.apply(payload)
    elif feature == "illumination" and action == "apply":
        illumination.apply(payload)
    elif feature == "rendering" and action == "apply":
        rendering.apply(payload)
    elif feature == "idle" and action == "apply":
        idle.apply(payload)
    elif feature == "rendering" and action == "restart":
        if payload:
            raise ValueError("Restart does not accept arguments")
        rendering.restart()
    elif feature == "displays" and action == "preview":
        displays.preview(payload)
    elif feature == "displays" and action == "confirm":
        displays.confirm()
    elif feature == "displays" and action == "revert":
        displays.revert()
    elif feature == "shortcuts" and action == "apply":
        shortcuts.apply(payload)
    elif feature == "shortcuts" and action == "reset":
        shortcuts.reset(payload)
    elif feature == "storage" and action in {"mount", "unmount", "open"}:
        storage.action(payload, action)
    elif feature == "users" and action == "rename":
        users.rename(payload)
    elif feature == "users" and action == "manage":
        users.manage()
    else:
        raise ValueError("Unsupported SeqConf action")
    return module.get()


if __name__ == "__main__":
    try:
        feature, action = sys.argv[1:3]
        if feature == "displays" and action == "watchdog":
            displays.watchdog(sys.argv[3])
            sys.exit(0)
        payload = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
        if not isinstance(payload, dict):
            raise ValueError("Payload must be an object")
        data = execute(feature, action, payload)
        print(json.dumps({"ok": True, "data": data, "message": "" if action == "get" else "Applied successfully"}))
    except Exception as error:
        message = str(error)
        print(json.dumps({"ok": False, "message": message}))
        print("SeqConf: " + message, file=sys.stderr)
        sys.exit(1)
