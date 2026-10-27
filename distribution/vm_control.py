#!/usr/bin/env python3
"""JSON QMP/guest-agent client for the disposable VM test's private sockets."""
import argparse
import base64
import json
from pathlib import Path
import socket
import time


def request(directory, payload, guest=False):
    name = "qga.sock" if guest else "qmp.sock"
    with socket.socket(socket.AF_UNIX) as connection:
        connection.settimeout(10)
        connection.connect(str(directory / name))
        stream = connection.makefile("rwb", buffering=0)
        if not guest:
            json.loads(stream.readline())
            stream.write(b'{"execute":"qmp_capabilities"}\n')
            while "return" not in json.loads(stream.readline()):
                pass
        stream.write((json.dumps(payload) + "\n").encode())
        while True:
            raw = stream.readline()
            if not raw:
                raise ConnectionError("The test VM disconnected")
            result = json.loads(raw)
            if "return" in result or "error" in result:
                return result


def guest_execute(directory, arguments, timeout=10):
    if not isinstance(arguments, list) or not arguments or not all(isinstance(item, str) for item in arguments):
        raise ValueError("Expected a nonempty JSON argv list")
    reply = request(directory, {"execute":"guest-exec", "arguments":{
        "path":arguments[0], "arg":arguments[1:], "capture-output":True}}, guest=True)
    if "error" in reply:
        return reply
    process = reply["return"]["pid"]
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        state = request(directory, {"execute":"guest-exec-status", "arguments":{"pid":process}}, guest=True)
        result = state.get("return", {})
        if result.get("exited"):
            decoded = {key: result[key] for key in ("exitcode", "signal") if key in result}
            for name in ("out-data", "err-data"):
                text = base64.b64decode(result.get(name, "")).decode(errors="replace")
                decoded[name] = text[-4096:]
            return decoded
        time.sleep(0.1)
    return {"runningGuestPid":process}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("payload", help="One QMP/QGA JSON request; never supply real credentials")
    parser.add_argument("--guest", action="store_true")
    parser.add_argument("--run", action="store_true", help="Execute a JSON argv list only inside the test guest")
    args = parser.parse_args()
    payload = json.loads(args.payload)
    print(json.dumps(guest_execute(args.directory.resolve(), payload) if args.run else
                     request(args.directory.resolve(), payload, args.guest)))
