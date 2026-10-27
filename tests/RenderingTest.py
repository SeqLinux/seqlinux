"""Synthetic graphics detection; never create windows or alter host preferences."""
import importlib.machinery
import importlib.util
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch
import subprocess

ROOT = Path(__file__).resolve().parents[1]
loader = importlib.machinery.SourceFileLoader("seq_render", str(ROOT / "integration/bin/seq-render"))
spec = importlib.util.spec_from_loader(loader.name, loader)
render = importlib.util.module_from_spec(spec)
loader.exec_module(render)
backend_spec = importlib.util.spec_from_file_location("rendering_backend", ROOT / "seqlinux/backend/rendering.py")
backend = importlib.util.module_from_spec(backend_spec)
backend_spec.loader.exec_module(backend)


class RenderingTest(unittest.TestCase):
    def test_physical_and_virtio_devices_keep_gpu_without_probing(self):
        probe = Mock()
        for driver in ("i915", "amdgpu", "nvidia", "virtio_gpu"):
            mode, _ = render.choose("auto", {"drivers": [driver], "virtualization": "none"}, probe)
            self.assertEqual(mode, "gpu")
        probe.assert_not_called()

    def test_hypervisor_name_alone_does_not_force_software(self):
        probe = Mock()
        mode, _ = render.choose("auto", {"drivers": [], "virtualization": "oracle"}, probe)
        self.assertEqual(mode, "gpu")
        probe.assert_not_called()

    def test_working_virtual_gpu_is_retained(self):
        probe = Mock(return_value=(True, "", False))
        self.assertEqual(render.choose("auto", {"drivers": ["vmwgfx"]}, probe)[0], "gpu")
        probe.assert_called_once_with("gpu")

    def test_software_requires_failed_gpu_and_successful_software_buffer_probe(self):
        probe = Mock(side_effect=[(False, "invalid arguments for wl_surface.attach", True), (True, "", False)])
        self.assertEqual(render.choose("auto", {"drivers": ["vmwgfx"]}, probe)[0], "software")
        self.assertEqual([call.args[0] for call in probe.call_args_list], ["gpu", "software"])

    def test_missing_modules_and_both_renderers_failing_are_not_hidden(self):
        for results in ([(False, "module is not installed", False)],
                        [(False, "Wayland graphics failure", True), (False, "failure", True)]):
            with self.assertRaises(RuntimeError):
                render.choose("auto", {"drivers": ["vmwgfx"]}, Mock(side_effect=results))

    def test_explicit_preferences_are_validated_and_skip_probe(self):
        probe = Mock()
        for mode in ("gpu", "software"):
            self.assertEqual(render.choose(mode, {"drivers": ["vmwgfx"]}, probe)[0], mode)
        probe.assert_not_called()
        with self.assertRaises(ValueError):
            render.choose("command", {}, probe)

    def test_environment_is_per_child_not_a_global_os_mutation(self):
        original = {"PATH": "/usr/bin", "XDG_CURRENT_DESKTOP": "Hyprland", "KEEP": "value"}
        software = render.environment("software", original)
        self.assertNotIn("QT_QUICK_BACKEND", original)
        self.assertEqual(software["QT_QUICK_BACKEND"], "software")
        self.assertEqual(software["LIBGL_ALWAYS_SOFTWARE"], "1")
        self.assertEqual(render.environment("gpu", software), original)

    def test_configuration_is_private_strict_and_not_shell_text(self):
        with tempfile.TemporaryDirectory(prefix="seq-render-test-") as directory, \
             patch.dict(os.environ, {"XDG_CONFIG_HOME": directory}):
            self.assertEqual(render.read_mode(), "auto")
            path = render.config_path()
            render.atomic_json(path, {"mode": "software"})
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)
            self.assertEqual(render.read_mode(), "software")
            for data in ({"mode": "software;reboot"}, {"mode": "auto", "command": "bad"}, []):
                render.atomic_json(path, data)
                with self.assertRaises(ValueError):
                    render.read_mode()

    def test_cache_invalidates_on_session_preference_and_driver_changes(self):
        info = {"drivers": ["vmwgfx"], "virtualization": "oracle"}
        with patch.dict(os.environ, {"HYPRLAND_INSTANCE_SIGNATURE": "fixture-one"}):
            first = render.fingerprint("auto", info)
        with patch.dict(os.environ, {"HYPRLAND_INSTANCE_SIGNATURE": "fixture-two"}):
            self.assertNotEqual(first, render.fingerprint("auto", info))
        self.assertNotEqual(first, render.fingerprint("software", info))

    def test_nonexistent_or_foreign_runtime_directory_is_refused(self):
        with patch.dict(os.environ, {"XDG_RUNTIME_DIR": "relative"}):
            with self.assertRaises(ValueError):
                render.runtime_path()

    def test_backend_does_not_accept_extra_keys_or_shell_commands(self):
        with patch.object(backend, "call") as call:
            for payload in ({"mode": "auto", "command": "bad"}, {"mode": "gpu;reboot"}, {}):
                with self.assertRaises(ValueError):
                    backend.apply(payload)
            call.assert_not_called()
            backend.apply({"mode": "software"})
            call.assert_called_once_with("set", "software")

    def test_restart_requires_the_existing_hyprland_session_guard(self):
        with patch.object(backend.subprocess, "run", side_effect=subprocess.CalledProcessError(1, "guard")) as run:
            with self.assertRaises(subprocess.CalledProcessError):
                backend.restart()
            self.assertEqual(run.call_count, 1)
            self.assertEqual(run.call_args.args[0][-1], "check")

    def test_emergency_launcher_does_not_modify_preference_or_probe(self):
        with patch.object(render.os, "geteuid", return_value=1000), patch.object(render, "select") as select, \
             patch.object(render.os, "execvpe") as execute:
            render.main(["run-software", "--", "kitty"])
            select.assert_not_called()
            self.assertEqual(execute.call_args.args[0], "kitty")
            self.assertEqual(execute.call_args.args[2]["QT_QUICK_BACKEND"], "software")


if __name__ == "__main__":
    unittest.main()
