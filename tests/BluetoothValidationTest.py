"""Pairing validation and cancellation checks with no real Bluetooth mutations."""
import sys
from pathlib import Path
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "seqlinux/backend"))
from bluetooth_bridge import BluetoothBridge, agent_response, ADAPTER, DEVICE


class BluetoothValidationTest(unittest.TestCase):
    def bridge(self):
        result = BluetoothBridge.__new__(BluetoothBridge)
        result.owner = ":1.100"
        result.objects = {"/adapter": {ADAPTER: {"Powered": True}}, "/device": {DEVICE: {"Adapter": "/adapter", "Alias": "Test device"}}}
        result.pairing = set()
        result.calls = {}
        result.scans = {}
        result.wanted_scans = set()
        result.registered = True
        result.prompt = None
        result.prompt_timeout = None
        result.invocation = None
        result.emit = Mock()
        result.request = Mock()
        return result

    def test_passkey_is_bounded_numeric(self):
        self.assertEqual(agent_response("passkey", "000123").unpack(), (123,))
        for value in ["1000000", "-1", "12;reboot", "", "١٢٣", 123]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                agent_response("passkey", value)

    def test_pin_is_bounded_and_does_not_accept_controls(self):
        self.assertEqual(agent_response("pin", "A123").unpack(), ("A123",))
        for value in ["", "x" * 17, "123\n", None]:
            with self.assertRaises(ValueError):
                agent_response("pin", value)

    def test_only_bluez_can_request_authorization(self):
        bridge = self.bridge()
        invocation = Mock()
        bridge.agent_call(None, ":1.attacker", "/agent", "org.bluez.Agent1", "RequestConfirmation", None, invocation)
        invocation.return_dbus_error.assert_called_once()
        invocation.return_value.assert_not_called()

    def test_cancel_rejects_waiting_prompt(self):
        bridge = self.bridge()
        invocation = Mock()
        bridge.invocation = invocation
        bridge.prompt = {"id": "test", "kind": "confirm"}
        bridge.cancel_prompt()
        invocation.return_dbus_error.assert_called_once()
        self.assertIsNone(bridge.prompt)

    def test_confirmation_waits_for_explicit_acceptance(self):
        from gi.repository import GLib
        bridge = self.bridge()
        invocation = Mock()
        bridge.agent_call(None, bridge.owner, "/agent", "org.bluez.Agent1", "RequestConfirmation", GLib.Variant("(ou)", ("/device", 123)), invocation)
        invocation.return_value.assert_not_called()
        self.assertEqual(bridge.prompt["code"], "000123")
        bridge.reply({"id": bridge.prompt["id"], "accept": True})
        invocation.return_value.assert_called_once_with(None)
        self.assertIsNone(bridge.prompt)

    def test_stale_reply_never_authorizes(self):
        bridge = self.bridge()
        bridge.prompt = {"id": "current", "kind": "confirm"}
        bridge.invocation = Mock()
        with self.assertRaises(ValueError):
            bridge.reply({"id": "old", "accept": True})
        bridge.invocation.return_value.assert_not_called()

    def test_unknown_devices_and_actions_cannot_call_bluez(self):
        bridge = self.bridge()
        for data in [{"action": "pair", "path": "/unknown"}, {"action": "shell", "path": "/device"}, {"action": "power", "path": "/adapter", "value": "true"}]:
            with self.assertRaises(ValueError):
                bridge.command(data)
        bridge.request.assert_not_called()

    def test_pairing_is_serial_and_requires_our_agent(self):
        bridge = self.bridge()
        bridge.pairing.add("/another")
        with self.assertRaises(ValueError):
            bridge.command({"action": "pair", "path": "/device"})
        bridge.pairing.clear()
        bridge.registered = False
        with self.assertRaises(ValueError):
            bridge.command({"action": "pair", "path": "/device"})
        bridge.request.assert_not_called()

    def test_closing_page_during_discovery_start_releases_our_scan(self):
        bridge = self.bridge()
        bridge.start_scan("/adapter")
        completed = bridge.request.call_args.kwargs["success"]
        bridge.command({"action": "stop_all_scans"})
        completed()
        self.assertFalse(bridge.scans)
        bridge.request.assert_called_with("stop_scan", "/adapter", ADAPTER, "StopDiscovery")

    def test_repeated_scan_does_not_acquire_duplicate_discovery_references(self):
        bridge = self.bridge()
        bridge.start_scan("/adapter")
        bridge.start_scan("/adapter")
        bridge.request.assert_called_once()


if __name__ == "__main__":
    unittest.main()
