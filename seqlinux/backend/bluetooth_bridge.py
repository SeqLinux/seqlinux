#!/usr/bin/env python3
"""Event-driven BlueZ state and per-application pairing agent over a private pipe."""
import json
import os
import signal
import sys
import uuid
import gi
from gi.repository import Gio, GLib, GLibUnix

ADAPTER = "org.bluez.Adapter1"
DEVICE = "org.bluez.Device1"
AGENT = "org.bluez.Agent1"
AGENT_PATH = "/org/seqlinux/SeqShell/BluetoothAgent"
AGENT_XML = """<node><interface name="org.bluez.Agent1">
<method name="Release"/><method name="Cancel"/>
<method name="RequestPinCode"><arg type="o" direction="in"/><arg type="s" direction="out"/></method>
<method name="RequestPasskey"><arg type="o" direction="in"/><arg type="u" direction="out"/></method>
<method name="DisplayPinCode"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
<method name="DisplayPasskey"><arg type="o" direction="in"/><arg type="u" direction="in"/><arg type="q" direction="in"/></method>
<method name="RequestConfirmation"><arg type="o" direction="in"/><arg type="u" direction="in"/></method>
<method name="RequestAuthorization"><arg type="o" direction="in"/></method>
<method name="AuthorizeService"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
</interface></node>"""


def unpack(value):
    if isinstance(value, GLib.Variant):
        return unpack(value.unpack())
    if isinstance(value, dict):
        return {key: unpack(item) for key, item in value.items()}
    if isinstance(value, (list, tuple)):
        return [unpack(item) for item in value]
    return value


def agent_response(kind, value):
    """Validate input before answering a waiting system-bus invocation."""
    if kind == "pin":
        if not isinstance(value, str) or not 1 <= len(value) <= 16 or any(ord(c) < 32 for c in value):
            raise ValueError("Enter a PIN of 1–16 characters")
        return GLib.Variant("(s)", (value,))
    if kind == "passkey":
        if not isinstance(value, str) or not value.isascii() or not value.isdigit() or not 1 <= len(value) <= 6:
            raise ValueError("Enter a passkey of up to six digits")
        return GLib.Variant("(u)", (int(value),))
    return None


class BluetoothBridge:
    def __init__(self):
        self.loop = GLib.MainLoop()
        self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        self.objects = {}
        self.owner = None
        self.registered = False
        self.calls = {}
        self.pairing = set()
        self.scans = {}
        self.wanted_scans = set()
        self.prompt = None
        self.invocation = None
        self.prompt_timeout = None
        self.emit_timeout = None
        self.input_buffer = b""
        self.stopping = False
        self.bus.register_object(AGENT_PATH, Gio.DBusNodeInfo.new_for_xml(AGENT_XML).interfaces[0], self.agent_call, None, None)
        self.bus.signal_subscribe("org.bluez", "org.freedesktop.DBus.ObjectManager", None, None, None, Gio.DBusSignalFlags.NONE, self.object_signal)
        self.bus.signal_subscribe("org.bluez", "org.freedesktop.DBus.Properties", "PropertiesChanged", None, None, Gio.DBusSignalFlags.NONE, self.property_signal)
        Gio.bus_watch_name_on_connection(self.bus, "org.bluez", Gio.BusNameWatcherFlags.NONE, self.appeared, self.vanished)
        GLib.io_add_watch(sys.stdin.fileno(), GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.read_input)
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self.stop)
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self.stop)

    def emit(self, data):
        try:
            print(json.dumps(data), flush=True)
        except BrokenPipeError:
            self.loop.quit()

    def error(self, message):
        # Never print command payloads or PIN/passkey responses.
        print("SeqShell Bluetooth: " + str(message), file=sys.stderr, flush=True)
        self.emit({"event": "result", "ok": False, "message": str(message)})

    def schedule_state(self):
        if self.emit_timeout is None:
            self.emit_timeout = GLib.timeout_add(50, self.send_state)

    def send_state(self):
        self.emit_timeout = None
        adapters, devices = [], []
        for path, interfaces in self.objects.items():
            if ADAPTER in interfaces:
                p = interfaces[ADAPTER]
                adapters.append({"path": path, "name": p.get("Alias", p.get("Name", "Bluetooth")), "address": p.get("Address", ""),
                                 "powered": p.get("Powered", False), "discovering": path in self.scans, "discoverable": p.get("Discoverable", False)})
            if DEVICE in interfaces:
                p = interfaces[DEVICE]
                battery = interfaces.get("org.bluez.Battery1", {}).get("Percentage")
                devices.append({"path": path, "adapter": p.get("Adapter", ""), "name": p.get("Alias", p.get("Name", p.get("Address", "Device"))),
                                "address": p.get("Address", ""), "icon": p.get("Icon", "bluetooth"), "paired": p.get("Paired", False),
                                "connected": p.get("Connected", False), "trusted": p.get("Trusted", False), "blocked": p.get("Blocked", False), "battery": battery})
        self.emit({"event": "state", "available": bool(self.owner), "agentReady": self.registered, "adapters": adapters,
                   "devices": devices, "busy": list(self.calls.values())})
        return False

    def appeared(self, connection, name, owner):
        self.owner = owner
        self.reload()
        self.bus.call("org.bluez", "/org/bluez", "org.bluez.AgentManager1", "RegisterAgent",
                      GLib.Variant("(os)", (AGENT_PATH, "KeyboardDisplay")), None, Gio.DBusCallFlags.NONE, 10000, None, self.agent_registered)
        # Do not request default-agent status: Blueman and other clients retain theirs.

    def agent_registered(self, connection, result):
        try:
            connection.call_finish(result)
            self.registered = True
        except GLib.Error as error:
            self.error(error.message)
        self.schedule_state()

    def vanished(self, connection, name):
        self.owner = None
        self.registered = False
        self.objects.clear()
        self.cancel_prompt("org.bluez.Error.Canceled")
        for source in self.scans.values():
            GLib.source_remove(source)
        self.scans.clear()
        self.wanted_scans.clear()
        self.calls.clear()
        self.pairing.clear()
        self.schedule_state()

    def reload(self):
        self.bus.call("org.bluez", "/", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects", None, None,
                      Gio.DBusCallFlags.NONE, 10000, None, self.reloaded)

    def reloaded(self, connection, result):
        try:
            self.objects = unpack(connection.call_finish(result))[0]
            self.schedule_state()
        except GLib.Error as error:
            self.error(error.message)

    def object_signal(self, connection, sender, path, interface, member, parameters):
        values = unpack(parameters)
        if member == "InterfacesAdded":
            self.objects.setdefault(values[0], {}).update(values[1])
        elif member == "InterfacesRemoved":
            for name in values[1]:
                self.objects.get(values[0], {}).pop(name, None)
            if ADAPTER in values[1] and values[0] in self.scans:
                GLib.source_remove(self.scans.pop(values[0]))
            if ADAPTER in values[1]:
                self.wanted_scans.discard(values[0])
        self.schedule_state()

    def property_signal(self, connection, sender, path, interface, member, parameters):
        name, changed, invalidated = unpack(parameters)
        self.objects.setdefault(path, {}).setdefault(name, {}).update(changed)
        if invalidated:
            self.reload()
        if set(changed) - {"RSSI", "TxPower", "ManufacturerData", "ServiceData"} or invalidated:
            self.schedule_state()

    def request(self, action, path, interface, method, parameters=None, success=None):
        token = uuid.uuid4().hex
        self.calls[token] = {"action": action, "path": path}
        self.schedule_state()
        def completed(connection, result):
            self.calls.pop(token, None)
            try:
                connection.call_finish(result)
                if success:
                    success()
                messages = {"scan": "Searching for devices…", "stop_scan": "Search stopped", "pair": "Device paired", "connect": "Connected", "disconnect": "Disconnected", "forget": "Device forgotten"}
                self.emit({"event": "result", "ok": True, "message": messages.get(action, action.replace("_", " ").capitalize() + " completed")})
            except GLib.Error as error:
                if action == "scan":
                    self.wanted_scans.discard(path)
                self.error(error.message)
            finally:
                if action == "pair":
                    self.pairing.discard(path)
                    if self.prompt and self.prompt["path"] == path:
                        self.cancel_prompt("org.bluez.Error.Canceled")
                self.reload()
                self.schedule_state()
        self.bus.call("org.bluez", path, interface, method, parameters, None, Gio.DBusCallFlags.NONE,
                      120000 if action == "pair" else 45000, None, completed)

    def start_scan(self, path):
        if path in self.wanted_scans or path in self.scans:
            return
        self.wanted_scans.add(path)
        def started():
            if path in self.wanted_scans:
                self.scans[path] = GLib.timeout_add_seconds(45, lambda: self.scan_expired(path))
            else:
                # Closing the page while StartDiscovery is in flight still stops
                # our discovery reference as soon as BlueZ acknowledges it.
                self.request("stop_scan", path, ADAPTER, "StopDiscovery")
        self.request("scan", path, ADAPTER, "StartDiscovery", success=started)

    def scan_expired(self, path):
        self.scans.pop(path, None)
        self.wanted_scans.discard(path)
        self.request("stop_scan", path, ADAPTER, "StopDiscovery")
        return False

    def stop_scan(self, path):
        self.wanted_scans.discard(path)
        source = self.scans.pop(path, None)
        if source:
            GLib.source_remove(source)
            self.request("stop_scan", path, ADAPTER, "StopDiscovery")

    def command(self, data):
        if not isinstance(data, dict):
            raise ValueError("Invalid Bluetooth request")
        action = data.get("action")
        path = data.get("path", "")
        if action == "reply":
            return self.reply(data)
        if action == "refresh":
            return self.reload()
        if action == "cancel":
            self.cancel_prompt("org.bluez.Error.Canceled")
            for device in list(self.pairing):
                self.request("cancel_pair", device, DEVICE, "CancelPairing")
            return
        if action == "stop_all_scans":
            for adapter in set(self.scans) | self.wanted_scans:
                self.stop_scan(adapter)
            return
        interfaces = self.objects.get(path, {})
        if action in {"power", "scan", "stop_scan"}:
            if ADAPTER not in interfaces:
                raise ValueError("Bluetooth adapter is unavailable")
            if action == "power":
                if not isinstance(data.get("value"), bool):
                    raise ValueError("Power must be on or off")
                self.request(action, path, "org.freedesktop.DBus.Properties", "Set", GLib.Variant("(ssv)", (ADAPTER, "Powered", GLib.Variant("b", data["value"]))))
            elif action == "scan":
                if not interfaces[ADAPTER].get("Powered"):
                    raise ValueError("Turn Bluetooth on before scanning")
                self.start_scan(path)
            else:
                self.stop_scan(path)
            return
        if DEVICE not in interfaces:
            raise ValueError("Bluetooth device is no longer available")
        if any(call["path"] == path for call in self.calls.values()) and action != "cancel_pair":
            raise ValueError("An operation is already running for this device")
        if action == "pair":
            if not self.registered:
                raise ValueError("Pairing agent is not ready")
            if self.pairing:
                raise ValueError("Finish or cancel the current pairing first")
            self.pairing.add(path)
            self.request(action, path, DEVICE, "Pair")
        elif action in {"connect", "disconnect", "cancel_pair"}:
            self.request(action, path, DEVICE, {"connect": "Connect", "disconnect": "Disconnect", "cancel_pair": "CancelPairing"}[action])
        elif action == "forget":
            adapter = interfaces[DEVICE].get("Adapter")
            if adapter not in self.objects:
                raise ValueError("Bluetooth adapter is unavailable")
            self.request(action, adapter, ADAPTER, "RemoveDevice", GLib.Variant("(o)", (path,)))
        elif action in {"trust", "block"}:
            if not isinstance(data.get("value"), bool):
                raise ValueError("Expected an on/off value")
            self.request(action, path, "org.freedesktop.DBus.Properties", "Set", GLib.Variant("(ssv)", (DEVICE, "Trusted" if action == "trust" else "Blocked", GLib.Variant("b", data["value"]))))
        else:
            raise ValueError("Unsupported Bluetooth action")

    def cancel_prompt(self, error="org.bluez.Error.Rejected"):
        if self.invocation:
            self.invocation.return_dbus_error(error, "Pairing canceled by the user")
        self.invocation = None
        self.prompt = None
        if self.prompt_timeout:
            GLib.source_remove(self.prompt_timeout)
            self.prompt_timeout = None
        self.emit({"event": "prompt", "prompt": None})

    def agent_call(self, connection, sender, object_path, interface, method, parameters, invocation):
        if sender != self.owner:
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Only BlueZ may request pairing authorization")
            return
        values = unpack(parameters)
        if method in {"Cancel", "Release"}:
            self.cancel_prompt("org.bluez.Error.Canceled")
            if method == "Release":
                self.registered = False
                self.schedule_state()
            invocation.return_value(None)
            return
        if self.invocation:
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Another pairing request is waiting")
            return
        path = values[0]
        props = self.objects.get(path, {}).get(DEVICE, {})
        kinds = {"RequestPinCode": "pin", "RequestPasskey": "passkey", "RequestConfirmation": "confirm",
                 "RequestAuthorization": "authorize", "AuthorizeService": "service", "DisplayPinCode": "display_pin", "DisplayPasskey": "display_passkey"}
        kind = kinds.get(method)
        if kind is None:
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Unsupported pairing request")
            return
        if self.prompt_timeout:
            GLib.source_remove(self.prompt_timeout)
        self.prompt = {"id": uuid.uuid4().hex, "kind": kind, "path": path, "name": props.get("Alias", props.get("Address", "Device"))}
        if kind in {"confirm", "display_passkey"}:
            self.prompt["code"] = f"{values[1]:06d}"
        elif kind == "display_pin":
            self.prompt["code"] = values[1]
        elif kind == "service":
            self.prompt["service"] = values[1]
        if kind.startswith("display_"):
            if kind == "display_passkey":
                self.prompt["entered"] = values[2]
            invocation.return_value(None)
        else:
            self.invocation = invocation
        self.prompt_timeout = GLib.timeout_add_seconds(90, self.expire_prompt)
        self.emit({"event": "prompt", "prompt": self.prompt})

    def expire_prompt(self):
        self.prompt_timeout = None
        self.cancel_prompt("org.bluez.Error.Canceled")
        return False

    def reply(self, data):
        if not self.prompt or data.get("id") != self.prompt["id"] or not self.invocation:
            raise ValueError("Pairing request has expired")
        if data.get("accept") is not True:
            self.cancel_prompt()
            return
        response = agent_response(self.prompt["kind"], data.get("value", ""))
        self.invocation.return_value(response)
        self.invocation = None
        self.cancel_prompt()

    def read_input(self, descriptor, condition):
        chunk = os.read(sys.stdin.fileno(), 65536)
        if not chunk:
            self.stop()
            return False
        self.input_buffer += chunk
        if len(self.input_buffer) > 65536:
            self.error("Bluetooth request exceeds the size limit")
            self.input_buffer = b""
            return True
        while b"\n" in self.input_buffer:
            line, self.input_buffer = self.input_buffer.split(b"\n", 1)
            try:
                self.command(json.loads(line))
            except Exception as error:
                self.error(str(error))
        return True

    def stop(self, *_):
        if self.stopping:
            return False
        self.stopping = True
        self.cancel_prompt("org.bluez.Error.Canceled")
        for path in list(self.scans):
            try:
                self.bus.call_sync("org.bluez", path, ADAPTER, "StopDiscovery", None, None, Gio.DBusCallFlags.NONE, 1500, None)
            except GLib.Error as error:
                print("SeqShell Bluetooth cleanup: " + error.message, file=sys.stderr)
        self.scans.clear()
        self.loop.quit()
        return False


if __name__ == "__main__":
    try:
        BluetoothBridge().loop.run()
    except Exception as error:
        print("SeqShell Bluetooth backend: " + str(error), file=sys.stderr)
        sys.exit(1)
