"""Session boundaries, with synthetic IPC replies and no desktop mutations."""
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "integration/bin/seqshell-session"
loader = importlib.machinery.SourceFileLoader("session_guard", str(HELPER.with_name("seqshell-session-guard")))
spec = importlib.util.spec_from_loader(loader.name, loader)
guard = importlib.util.module_from_spec(spec)
loader.exec_module(guard)


class SessionIsolationTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix="seq-session-")
        self.addCleanup(self.directory.cleanup)
        self.socket = socket.socket(socket.AF_UNIX)
        self.addCleanup(self.socket.close)
        self.socket.bind(str(Path(self.directory.name) / "wayland-1"))
        self.environment = {
            "PATH": os.defpath,
            "XDG_CURRENT_DESKTOP": "SeqDesktop:Hyprland",
            "XDG_SESSION_TYPE": "wayland",
            "XDG_RUNTIME_DIR": self.directory.name,
            "WAYLAND_DISPLAY": "wayland-1",
            "HYPRLAND_INSTANCE_SIGNATURE": "test-instance",
        }
        self.instance = {"instance": "test-instance", "wl_socket": "wayland-1", "pid": os.getpid()}

    def test_real_identity_requires_matching_compositor_reply(self):
        with patch.object(guard, "query", side_effect=[[self.instance], [{"name": "test-output"}]]) as query:
            guard.check_session(self.environment)
        self.assertEqual(query.call_args_list[1].args[0], ["--instance", "test-instance", "-j", "monitors"])

    def test_kde_rejected_even_with_valid_stale_hyprland_variables(self):
        for desktop in ["KDE", "plasma", "KDE:Hyprland", "NotHyprland", ""]:
            with self.subTest(desktop=desktop), patch.object(guard, "query") as query:
                with self.assertRaises(ValueError):
                    guard.check_session({**self.environment, "XDG_CURRENT_DESKTOP": desktop})
                query.assert_not_called()

    def test_incomplete_or_non_wayland_session_rejected(self):
        for values in [{"XDG_SESSION_TYPE": "x11"}, {"HYPRLAND_INSTANCE_SIGNATURE": ""},
                       {"WAYLAND_DISPLAY": ""}, {"XDG_RUNTIME_DIR": "relative"}]:
            with self.subTest(values=values), self.assertRaises(ValueError):
                guard.check_session({**self.environment, **values})

    def test_reused_socket_does_not_authorize_ended_compositor(self):
        with patch.object(guard, "query", return_value=[]):
            with self.assertRaisesRegex(ValueError, "has ended"):
                guard.check_session(self.environment)

    def test_other_hyprland_instance_does_not_authorize_current_display(self):
        with patch.object(guard, "query", return_value=[{**self.instance, "instance": "another"}]):
            with self.assertRaises(ValueError):
                guard.check_session(self.environment)

    def test_nested_hyprland_does_not_authorize_kde_wayland_socket(self):
        with patch.object(guard, "query", return_value=[{**self.instance, "wl_socket": "wayland-2"}]):
            with self.assertRaisesRegex(ValueError, "different compositor"):
                guard.check_session(self.environment)

    def test_absolute_wayland_path_supported(self):
        environment = {**self.environment, "WAYLAND_DISPLAY": str(Path(self.directory.name) / "wayland-1")}
        with patch.object(guard, "query", side_effect=[[self.instance], [{"name": "test-output"}]]):
            guard.check_session(environment)

    def test_stale_process_is_rejected(self):
        with patch.object(guard, "query", return_value=[{**self.instance, "pid": -1}]):
            with self.assertRaises(ValueError):
                guard.check_session(self.environment)

    def test_missing_socket_is_rejected_before_ipc(self):
        with patch.object(guard, "query") as query:
            with self.assertRaises(FileNotFoundError):
                guard.check_session({**self.environment, "WAYLAND_DISPLAY": "expired"})
            query.assert_not_called()

    def test_socket_owned_by_another_user_is_rejected(self):
        with patch.object(guard.os, "getuid", return_value=os.getuid() + 1), \
                patch.object(guard, "query") as query:
            with self.assertRaisesRegex(ValueError, "another user"):
                guard.check_session(self.environment)
            query.assert_not_called()

    def test_compositor_without_a_live_output_is_rejected(self):
        with patch.object(guard, "query", side_effect=[[self.instance], []]):
            with self.assertRaisesRegex(ValueError, "no active display"):
                guard.check_session(self.environment)

    def test_unresponsive_instance_and_invalid_json_cleanly_skip(self):
        for error in [subprocess.TimeoutExpired("hyprctl", 2), json.JSONDecodeError("bad", "", 0),
                      FileNotFoundError("expired compositor socket")]:
            with self.subTest(error=error), patch.dict(os.environ, self.environment, clear=True), \
                    patch.object(guard, "check_session", side_effect=error):
                self.assertEqual(guard.main(), 1)

    def test_all_launch_paths_refuse_kde_before_systemctl_or_qs(self):
        environment = {**self.environment, "XDG_CURRENT_DESKTOP": "KDE"}
        for mode in ["check", "start", "run", "fallback", "ready", "legacy"]:
            result = subprocess.run(["bash", str(HELPER), mode], env=environment,
                                    text=True, capture_output=True, timeout=5)
            with self.subTest(mode=mode):
                self.assertEqual(result.returncode, 1, result.stderr)
                self.assertIn("current desktop is not", result.stderr)

    def test_unexpected_clean_shell_exit_triggers_failure_and_keeps_real_exit_codes(self):
        # Execute only the function body with command stubs, never a real shell.
        body = HELPER.read_text().split("run_shell() {", 1)[1].split("\n}\n", 1)[0]
        for child_status, expected in ((0, 1), (23, 23)):
            script = ("check_session() { return 0; }; "
                      f"python3() {{ return {child_status}; }}; "
                      "run_shell() {" + body + "\n}; run_shell")
            result = subprocess.run(["bash", "-c", script], env={"PATH": os.defpath},
                                    text=True, capture_output=True, timeout=2)
            self.assertEqual(result.returncode, expected)
            if not child_status:
                self.assertIn("exited unexpectedly", result.stderr)

    def test_startup_waits_for_initial_hyprland_ipc_without_bypassing_guard(self):
        error = json.JSONDecodeError("IPC not ready", "", 0)
        with patch.dict(os.environ, self.environment, clear=True), \
                patch.object(guard, "check_session", side_effect=[error, None]) as check, \
                patch.object(guard.time, "sleep") as sleep:
            self.assertEqual(guard.main(["--wait"]), 0)
            self.assertEqual(check.call_count, 2)
            sleep.assert_called_once_with(0.15)

    def test_startup_wait_does_not_retry_plasma_or_hide_persistent_failure(self):
        with patch.dict(os.environ, {**self.environment, "XDG_CURRENT_DESKTOP":"KDE"}, clear=True), \
                patch.object(guard, "check_session") as check, patch.object(guard.time, "sleep") as sleep:
            self.assertEqual(guard.main(["--wait"]), 1)
            check.assert_not_called()
            sleep.assert_not_called()
        with patch.dict(os.environ, self.environment, clear=True), \
                patch.object(guard, "check_session", side_effect=ValueError("not ready")), \
                patch.object(guard.time, "monotonic", side_effect=[0, 6]), \
                patch.object(guard.time, "sleep") as sleep:
            self.assertEqual(guard.main(["--wait"]), 1)
            sleep.assert_not_called()

    def test_both_units_use_clean_conditions_and_remain_unenabled(self):
        for name in ["seqshell.service", "seqshell-fallback.service"]:
            unit = (ROOT / "integration/systemd/user" / name).read_text()
            self.assertIn("ExecCondition=%h/.local/bin/seqshell-session check", unit)
            self.assertNotIn("WantedBy=", unit)
        unit = (ROOT / "integration/systemd/user/seqshell.service").read_text()
        self.assertIn("ExecStart=%h/.local/bin/seqshell-session run", unit)


if __name__ == "__main__":
    unittest.main()
