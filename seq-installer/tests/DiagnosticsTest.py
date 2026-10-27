"""Read-only support report security and bounded-output regression tests."""
import os
from pathlib import Path
import stat
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine"))
import diagnostics
from policy import Refused


class DiagnosticsTest(unittest.TestCase):
    def test_filters_secrets_hashes_and_terminal_escapes(self):
        sample = '\x1b[31mERROR: package conflict\x1b[0m\x00\n"enc_password": "secret123"\n'
        sample += 'wifi_password=another-secret\nAuthorization token: abcdef\n'
        sample += 'hash: $y$j9T$example$hash\nSafe final error'
        result = diagnostics.sanitise(sample)
        for secret in ("secret123", "another-secret", "abcdef", "$y$", "\x1b", "\x00"):
            self.assertNotIn(secret, result)
        self.assertIn("ERROR: package conflict", result)
        self.assertIn("Safe final error", result)

    def test_line_limit(self):
        result = diagnostics.sanitise("\n".join(str(n) for n in range(500)))
        self.assertEqual(len(result.splitlines()), diagnostics.MAX_LINES)
        self.assertEqual(result.splitlines()[-1], "499")

    def test_trust_requires_root_ownership_and_safe_type(self):
        for owner, mode in ((1000, stat.S_IFREG | 0o600), (0, stat.S_IFREG | 0o666),
                            (0, stat.S_IFIFO | 0o600), (0, stat.S_IFLNK | 0o777)):
            with self.assertRaises(Refused):
                diagnostics._trusted(SimpleNamespace(st_uid=owner, st_mode=mode))
        diagnostics._trusted(SimpleNamespace(st_uid=0, st_mode=stat.S_IFREG | 0o600))

    def test_read_is_bounded_and_tail_preserves_error(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "log"
            path.write_bytes(b"x" * (diagnostics.MAX_BYTES * 3) + b"\nLast failure\n")
            # Temporary fixtures belong to the test user; ownership is tested above.
            with mock.patch.object(diagnostics, "_trusted"):
                self.assertEqual(diagnostics.read_log(path), "Last failure")

    def test_final_symlink_is_not_followed(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "log"
            path.symlink_to("/etc/passwd")
            with mock.patch.object(diagnostics, "_trusted"), self.assertRaises(OSError):
                diagnostics.read_log(path)

    def test_parent_symlink_is_not_followed(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "alias"
            path.symlink_to(directory, target_is_directory=True)
            with mock.patch.object(diagnostics, "_trusted"), self.assertRaises(OSError):
                diagnostics.read_log(path / "log")

    def test_missing_logs_are_explicit_not_successful_reads(self):
        with mock.patch.object(diagnostics.os, "geteuid", return_value=0), \
             mock.patch("host.trusted_tree", return_value=SimpleNamespace(read_text=lambda: "SeqLinux installer UEFI v2")), \
             mock.patch.object(diagnostics, "read_log", side_effect=FileNotFoundError):
            result = diagnostics.collect()
        self.assertFalse(result["available"])
        self.assertIn("do not survive a reboot", result["text"])

    def test_no_unprivileged_read_or_arbitrary_paths(self):
        with mock.patch.object(diagnostics.os, "geteuid", return_value=1000), self.assertRaises(Refused):
            diagnostics.collect()
        self.assertEqual(diagnostics.LOGS, ("/run/seq-installer/install.log", "/var/log/archinstall/install.log"))

    def test_reject_relative_and_parent_components(self):
        for path in ("relative.log", "/run/../etc/shadow"):
            with self.assertRaises(Refused):
                diagnostics.read_log(path)
