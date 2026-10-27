#!/usr/bin/python3
"""ISO-only, unprivileged libnm service. Credentials travel only over stdin/D-Bus."""
import pwd
import json
import os
from pathlib import Path
import resource
import sys
import uuid

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validation import validate_request, valid_password, deduplicate
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine"))
from host import facts
from policy import environment_errors


def emit(value):
    print(json.dumps(value), flush=True)


def main():
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    errors = environment_errors(facts())
    if errors:
        emit({"event": "error", "message": "Networking is available only in the supported SeqLinux installer live session."})
        return 1
    # Importing libnm must never create a client on the developer's installed OS.
    import gi
    gi.require_version("NM", "1.0")
    from gi.repository import NM, GLib, Gio, GObject
    AP_SECURITY = getattr(NM, "80211ApSecurityFlags")
    AP_FLAGS = getattr(NM, "80211ApFlags")

    class NetworkService:
        def __init__(self):
            self.client = NM.Client.new(None)
            self.loop = GLib.MainLoop()
            self.watchers = []
            self.pending = 0
            self.timeout = 0
            self.busy = False
            self.connecting = None
            self.activation = None
            self.profile = None
            self.cancellable = None
            self.message = ""
            self.client.connect("notify", self.schedule)
            os.set_blocking(sys.stdin.fileno(), False)
            self.input = bytearray()
            GLib.io_add_watch(sys.stdin.fileno(), GLib.IO_IN | GLib.IO_HUP, self.read_request)
            self.schedule()

        def schedule(self, *_):
            if not self.pending:
                self.pending = GLib.timeout_add(150, self.publish)

        def security(self, ap):
            flags = ap.get_wpa_flags() | ap.get_rsn_flags()
            if flags & AP_SECURITY.KEY_MGMT_802_1X:
                return "enterprise"
            if flags & AP_SECURITY.KEY_MGMT_PSK:
                return "wpa-psk"
            if flags & AP_SECURITY.KEY_MGMT_SAE:
                return "sae"
            if flags & AP_SECURITY.KEY_MGMT_OWE:
                return "owe"
            return "unsupported" if ap.get_flags() & AP_FLAGS.PRIVACY else "open"

        def publish(self):
            self.pending = 0
            for obj, signal in self.watchers:
                GObject.signal_handler_disconnect(obj, signal)
            self.watchers.clear()
            rows, adapters = [], []
            wired = False
            wifi_connection = ""
            for device in self.client.get_devices():
                self.watchers.append((device, device.connect("notify", self.schedule)))
                if device.get_device_type() == NM.DeviceType.ETHERNET and device.get_state() == NM.DeviceState.ACTIVATED:
                    wired = True
                if not isinstance(device, NM.DeviceWifi) or not device.get_managed():
                    continue
                adapters.append(device.get_iface())
                self.watchers.append((device, device.connect("access-point-added", self.schedule)))
                self.watchers.append((device, device.connect("access-point-removed", self.schedule)))
                active = device.get_active_access_point()
                for ap in device.get_access_points():
                    ssid = ap.get_ssid()
                    if not ssid or not ssid.get_size():
                        continue
                    raw = bytes(ssid.get_data())
                    connected = bool(active and NM.Object.get_path(active) == NM.Object.get_path(ap)
                                     and device.get_state() == NM.DeviceState.ACTIVATED)
                    # NM.Device.get_path() is a hardware/udev path, not a D-Bus ID.
                    row = {"id": NM.Object.get_path(device) + "|" + NM.Object.get_path(ap), "device": device.get_iface(),
                           "name": raw.decode("utf-8", errors="replace"), "ssidKey": raw.hex(),
                           "strength": int(ap.get_strength()), "security": self.security(ap), "connected": connected}
                    rows.append(row)
                    if connected:
                        wifi_connection = row["name"]
                    self.watchers.append((ap, ap.connect("notify", self.schedule)))
            if self.connecting and self.activation:
                self.watchers.append((self.activation, self.activation.connect("notify", self.schedule)))
                state = self.connecting.get_state()
                if self.activation.get_state() == NM.ActiveConnectionState.ACTIVATED:
                    self.finish("Wi-Fi connected.")
                elif (state in (NM.DeviceState.FAILED, NM.DeviceState.UNAVAILABLE)
                      or self.activation.get_state() == NM.ActiveConnectionState.DEACTIVATED):
                    self.finish("Connection failed. Check the password, signal and wireless switch.")
            emit({"event": "state", "available": self.client.get_nm_running(), "busy": self.busy,
                  "enabled": self.client.wireless_get_enabled(),
                  "hardwareEnabled": self.client.wireless_hardware_get_enabled(), "hasWifi": bool(adapters),
                  "interfaces": adapters, "wired": wired, "connection": wifi_connection,
                  "connectivity": int(self.client.get_connectivity()), "networks": deduplicate(rows),
                  "message": self.message})
            return False

        def finish(self, message):
            if self.timeout:
                GLib.source_remove(self.timeout)
                self.timeout = 0
            self.busy = False
            self.connecting = None
            self.activation = None
            self.cancellable = None
            self.message = message
            self.schedule()

        def failure(self, operation, error):
            # Never stringify a request or settings object: either can contain secrets.
            print(f"Seq installer network: {operation} failed ({error.domain}:{error.code})", file=sys.stderr, flush=True)
            if operation == "scan":
                if not self.busy:
                    self.message = "Wi-Fi scan failed. Wait a few seconds and scan again."
                self.schedule()
                return
            self.finish("Network action failed. Check the password, adapter and connection permissions.")

        def expired(self):
            self.timeout = 0
            device = self.connecting
            if self.cancellable:
                self.cancellable.cancel()
            if device:
                device.disconnect_async(None, self.disconnected, None)
            self.finish("Connection timed out. Check the password and try again.")
            return False

        def scan_finished(self, device, result, _):
            try:
                device.request_scan_finish(result)
                if not self.busy:
                    self.message = "Scan requested. Available networks update automatically."
            except GLib.Error as error:
                self.failure("scan", error)
            self.schedule()

        def activated(self, client, result, _):
            try:
                self.activation, _ = client.add_and_activate_connection2_finish(result)
                self.schedule()
            except GLib.Error as error:
                self.failure("connect", error)
            finally:
                if self.profile:
                    self.profile.clear_secrets()
                    self.profile = None

        def disconnected(self, device, result, _):
            try:
                device.disconnect_finish(result)
                self.finish("Wi-Fi disconnected.")
            except GLib.Error as error:
                self.failure("disconnect", error)

        def resolve(self, identifier):
            for device in self.client.get_devices():
                if isinstance(device, NM.DeviceWifi) and device.get_managed():
                    for ap in device.get_access_points():
                        if NM.Object.get_path(device) + "|" + NM.Object.get_path(ap) == identifier:
                            return device, ap
            raise ValueError("This network is no longer available. Scan again.")

        def connect(self, device, ap, password):
            security = self.security(ap)
            if security in ("enterprise", "unsupported"):
                raise ValueError("Enterprise and legacy WEP networks are not supported by this installer. Use a personal hotspot or Ethernet.")
            if not valid_password(password, security):
                raise ValueError("Enter a valid Wi-Fi password. WPA/WPA2 requires 8–63 bytes or a 64-digit hexadecimal key.")
            profile = NM.SimpleConnection.new()
            setting = NM.SettingConnection.new()
            setting.props.id = "Seq installer Wi-Fi"
            setting.props.uuid = str(uuid.uuid4())
            setting.props.type = "802-11-wireless"
            setting.props.autoconnect = False
            setting.add_permission("user", pwd.getpwuid(os.getuid()).pw_name, None)
            profile.add_setting(setting)
            wireless = NM.SettingWireless.new()
            wireless.props.ssid = ap.get_ssid()
            wireless.props.mode = "infrastructure"
            profile.add_setting(wireless)
            if security != "open":
                auth = NM.SettingWirelessSecurity.new()
                auth.props.key_mgmt = security
                if security != "owe":
                    auth.props.psk = password
                profile.add_setting(auth)
            for cls in (NM.SettingIP4Config, NM.SettingIP6Config):
                ip = cls.new()
                ip.props.method = "auto"
                profile.add_setting(ip)
            self.busy = True
            self.connecting = device
            self.message = "Connecting to Wi-Fi…"
            self.cancellable = Gio.Cancellable()
            self.timeout = GLib.timeout_add_seconds(90, self.expired)
            # NM may use a /run tmpfs keyfile, never persistent /etc storage.
            # Disconnecting removes this volatile, live-only profile.
            options = GLib.Variant("a{sv}", {"persist": GLib.Variant("s", "volatile")})
            self.client.add_and_activate_connection2(profile, device, NM.Object.get_path(ap), options,
                                                     self.cancellable, self.activated, None)
            self.profile = profile
            del password
            self.schedule()

        def dispatch(self, value):
            value = validate_request(value)
            action = value["action"]
            if self.busy and action != "refresh":
                raise ValueError("Wait for the current network action to finish.")
            if action == "refresh":
                self.schedule()
            elif action == "wifi":
                if not self.client.wireless_hardware_get_enabled():
                    raise ValueError("Wi-Fi is blocked by a hardware switch or firmware. Enable the wireless switch first.")
                self.client.wireless_set_enabled(value["enabled"])
                self.message = ""
                self.schedule()
            elif action == "scan":
                for device in self.client.get_devices():
                    if isinstance(device, NM.DeviceWifi) and device.get_managed():
                        device.request_scan_async(None, self.scan_finished, None)
            else:
                device, ap = self.resolve(value["id"])
                if action == "connect":
                    password = value.pop("password")
                    try:
                        self.connect(device, ap, password)
                    finally:
                        del password
                else:
                    device.disconnect_async(None, self.disconnected, None)

        def read_request(self, descriptor, condition):
            if condition & GLib.IO_HUP:
                self.loop.quit()
                return False
            try:
                chunk = os.read(descriptor, 4096)
                if not chunk:
                    self.loop.quit()
                    return False
                self.input.extend(chunk)
                if len(self.input) > 16384:
                    self.input[:] = b"\x00" * len(self.input)
                    self.input.clear()
                    raise ValueError("Network request is too large.")
                while b"\n" in self.input:
                    end = self.input.index(b"\n")
                    raw = bytes(self.input[:end])
                    self.input[:end] = b"\x00" * end
                    del self.input[:end + 1]
                    value = json.loads(raw)
                    del raw
                    self.dispatch(value)
                    value.clear()
            except (json.JSONDecodeError, UnicodeError):
                self.message = "Invalid network request or credentials. Select the network and try again."
                self.schedule()
            except ValueError as error:
                self.message = str(error)
                self.schedule()
            except GLib.Error as error:
                self.failure("request", error)
            return True

    service = NetworkService()
    service.loop.run()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except BrokenPipeError:
        pass
    except Exception as error:
        # Error types are useful diagnostics; exception text can contain input data.
        print("Seq installer network: " + type(error).__name__, file=sys.stderr, flush=True)
        emit({"event": "error", "message": "NetworkManager service could not start. Open diagnostics for details."})
        sys.exit(1)
