#!/usr/bin/env python3
"""Small QMP input driver for installer QA. Use invented test credentials only."""
import argparse
import json
from pathlib import Path
import time
from vm_control import request


def play(directory, actions, width=1280, height=800):
    # The guest may switch QEMU's active pointer to vmmouse after window changes.
    # Explicitly target the USB tablet used by these absolute-coordinate tests.
    mice = request(directory, {"execute": "query-mice"}).get("return", [])
    tablet = next((mouse for mouse in mice if mouse.get("name") == "QEMU HID Tablet"), None)
    if tablet and not tablet.get("current"):
        request(directory, {"execute": "human-monitor-command", "arguments": {
            "command-line": "mouse_set " + str(tablet["index"])}})
    def events(values):
        result = request(directory, {"execute":"input-send-event", "arguments":{"events":values}})
        if "error" in result:
            raise RuntimeError(result["error"])
    def key(codes):
        result = request(directory, {"execute":"send-key", "arguments":{
            "keys":[{"type":"qcode","data":code} for code in codes], "hold-time":50}})
        if "error" in result:
            raise RuntimeError(result["error"])
        time.sleep(0.1)
    for action in actions:
        if "click" in action:
            x, y = action["click"]
            events([{"type":"abs", "data":{"axis":"x","value":round(x / (width - 1) * 32767)}},
                    {"type":"abs", "data":{"axis":"y","value":round(y / (height - 1) * 32767)}}])
            time.sleep(0.1)
            events([{"type":"btn", "data":{"down":True,"button":"left"}}])
            time.sleep(0.1)
            events([{"type":"btn", "data":{"down":False,"button":"left"}}])
        elif "text" in action:
            for character in action["text"]:
                if character not in "abcdefghijklmnopqrstuvwxyz0123456789":
                    raise ValueError("Test typing accepts lowercase ASCII and digits only")
                key([character])
        elif "key" in action:
            key(action["key"])
        else:
            raise ValueError("Unknown test input action")
        time.sleep(0.15)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("actions", help="JSON list of click/key/text actions, using test data only")
    args = parser.parse_args()
    play(args.directory.resolve(), json.loads(args.actions))
