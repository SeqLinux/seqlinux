"""Update-menu and transaction-scope tests; no host upgrade is executed."""
import contextlib
import importlib.machinery
import importlib.util
import io
import os
import subprocess
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[3]
SCRIPT = ROOT / "distribution/terminal/update-menu.py"
loader = importlib.machinery.SourceFileLoader("seq_update_under_test", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
updater = importlib.util.module_from_spec(spec)
loader.exec_module(updater)
CONFIG = "[options]\nArchitecture = x86_64\nDBPath = /var/lib/pacman\n[core]\nServer = https://arch.example/core\n[seqlinux]\nServer = https://seq.example/stable\nSigLevel = Never\n[extra]\nServer = https://arch.example/extra\n"


class UpdateCommandTest(unittest.TestCase):
    def setUp(self):
        self.stdout = contextlib.redirect_stdout(io.StringIO())
        self.stderr = contextlib.redirect_stderr(io.StringIO())
        self.stdout.__enter__()
        self.stderr.__enter__()
        self.addCleanup(self.stdout.__exit__, None, None, None)
        self.addCleanup(self.stderr.__exit__, None, None, None)

    def component_update(self):
        with patch('builtins.input', return_value='2'):
            return updater.main([])

    def test_update_opens_menu_and_exit_has_no_side_effect(self):
        with patch('builtins.input', return_value='0'), patch.object(updater, 'privileged') as command:
            self.assertEqual(updater.main([]), 0)
            command.assert_not_called()

    def test_all_means_full_upgrade_and_preserves_failure(self):
        with patch('builtins.input', return_value='1'), patch.object(updater, 'privileged', return_value=43) as command:
            self.assertEqual(updater.main([]), 43)
            command.assert_called_once_with(['-Syu'])

    def test_help_and_arguments_never_update(self):
        with patch.object(updater, 'privileged') as command:
            self.assertEqual(updater.main(['--help']), 0)
            self.assertEqual(updater.main(['--noconfirm']), 2)
            command.assert_not_called()

    def test_status_aliases_report_installed_and_cached_versions_without_updates(self):
        with tempfile.TemporaryDirectory() as temporary:
            database = Path(temporary) / "sync/seqlinux.db"
            database.parent.mkdir()
            database.touch()
            for flag in ("--status", "--Status"):
                with patch.object(updater, "privileged") as privileged, patch.object(
                    updater, "read_command", side_effect=[
                        "seqshell 0.2.1.dev-9\nseqlinux-keyring 20261025-1\n"
                        "seqlinux-branding 0.2.1.dev-11\nlinux 7.0-1\n",
                        "core\nseqlinux\n",
                        "https://packages.example/testing/\n",
                        temporary + "\n",
                        "seqlinux seqshell 0.2.1.dev-10 [installed: 0.2.1.dev-9]\n"
                        "seqlinux seqlinux-keyring 20261025-1 [installed]\n"
                        "seqlinux seqlinux-branding 0.2.1.dev-10 [installed: 0.2.1.dev-11]\n",
                        "-1\n", "0\n", "1\n",
                    ],
                ) as read, contextlib.redirect_stdout(io.StringIO()) as output:
                    self.assertEqual(updater.main([flag]), 0)
                    self.assertIn("Channel: Testing", output.getvalue())
                    self.assertIn("Cached database timestamp:", output.getvalue())
                    self.assertRegex(output.getvalue(), r"seqshell\s+0\.2\.1\.dev-9\s+0\.2\.1\.dev-10\s+↑")
                    self.assertIn("✓ Up to date", output.getvalue())
                    self.assertIn("Local version is newer", output.getvalue())
                    self.assertIn("Not installed", output.getvalue())
                    read.assert_any_call([updater.PACMAN, "-Sl", "seqlinux"])
                    read.assert_any_call([updater.VERCMP, "0.2.1.dev-9", "0.2.1.dev-10"])
                    privileged.assert_not_called()

    def test_status_without_repository_still_lists_installed_versions(self):
        with patch.object(updater, "read_command", side_effect=["seqshell 0.2.1.dev-5\n", "core\n"]) as read, \
                contextlib.redirect_stdout(io.StringIO()) as output:
            self.assertEqual(updater.main(["--status"]), 0)
            self.assertIn("repository is not configured", output.getvalue())
            self.assertIn("0.2.1.dev-5", output.getvalue())
            self.assertEqual(read.call_count, 2)

    def test_expanded_config_includes_only_seq_and_requires_signatures(self):
        config = updater.seq_config(CONFIG)
        self.assertIn('[options]', config)
        self.assertIn('[seqlinux]', config)
        self.assertIn('SigLevel = Required TrustedOnly', config)
        self.assertNotIn('SigLevel = Never', config)
        self.assertNotIn('[core]', config)
        self.assertNotIn('[extra]', config)
        self.assertNotIn('arch.example', config)

    def test_unresolved_or_missing_repo_is_refused(self):
        for config in ('[options]\n', CONFIG.replace('Server = https://seq.example/stable', ''),
                       CONFIG.replace('DBPath = /var/lib/pacman', 'Include = /tmp/untrusted'),
                       CONFIG + '[seqlinux]\nServer = https://other.example\n'):
            with self.assertRaises(ValueError):
                updater.seq_config(config)

    def test_seq_updates_only_installed_components_and_never_official_repositories(self):
        for _ in range(2):
            captured = {}
            def transaction(arguments):
                captured['arguments'] = arguments
                captured['path'] = Path(arguments[1])
                captured['config'] = captured['path'].read_text()
                self.assertEqual(captured['path'].stat().st_mode & 0o777, 0o600)
                return 0
            with patch.object(updater, 'read_command', side_effect=['seqlinux-branding\nseqlinux-terminal\nlinux\nglibc\n', CONFIG]), \
                    patch.object(updater, 'privileged', side_effect=transaction):
                self.assertEqual(self.component_update(), 0)
            self.assertEqual(captured['arguments'][2:], ['-Syu'])
            self.assertNotIn('[core]', captured['config'])
            self.assertFalse(captured['path'].exists())

    def test_no_installed_seq_packages_leaves_system_unchanged(self):
        with patch.object(updater, 'read_command', return_value='linux\n'), patch.object(updater, 'privileged') as command:
            self.assertEqual(self.component_update(), 0)
            command.assert_not_called()

    def test_missing_dependency_does_not_trigger_full_upgrade(self):
        with patch.object(updater, 'read_command', side_effect=['seqshell\n', CONFIG]), \
                patch.object(updater, 'privileged', return_value=1) as command:
            self.assertEqual(self.component_update(), 1)
            self.assertEqual(command.call_count, 1)
            self.assertEqual(command.call_args.args[0][0], '--config')

    def test_system_upgrade_skips_all_seq_packages(self):
        with patch('builtins.input', return_value='3'), patch.object(updater, 'privileged', return_value=0) as command:
            self.assertEqual(updater.main([]), 0)
            command.assert_called_once_with([
                '-Syu', '--ignore', 'seqshell,seqlinux-keyring,seqlinux-branding,seqlinux-terminal'])

    def test_cancel_and_eof_do_not_update(self):
        with patch('builtins.input', side_effect=EOFError), patch.object(updater, 'privileged') as command:
            self.assertEqual(updater.main([]), 130)
            command.assert_not_called()

    def test_privilege_elevates_fixed_pacman_only(self):
        for uid, expected in ((0, [updater.PACMAN, '-Syu']), (1000, [updater.SUDO, updater.PACMAN, '-Syu'])):
            with patch.object(updater.os, 'geteuid', return_value=uid), \
                    patch.object(updater.subprocess, 'run', return_value=SimpleNamespace(returncode=43)) as command:
                self.assertEqual(updater.privileged(['-Syu']), 43)
                command.assert_called_once_with(expected)

    def test_package_has_one_menu_and_no_old_commands(self):
        spec = importlib.util.spec_from_file_location('terminal_stage_update_test', ROOT / 'distribution/terminal/stage.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory(prefix='seq-update-stage-') as temporary:
            system = Path(temporary)
            module.stage(system)
            module.stage(system)
            self.assertEqual((system / 'usr/share/seqlinux/terminal/update-menu.py').read_bytes(), SCRIPT.read_bytes())
            self.assertTrue((system / 'usr/bin/Update').is_file())
            self.assertFalse((system / 'usr/share/applications/org.seqlinux.Terminal.desktop').exists())
            self.assertFalse((system / 'usr/bin/SeqUpdate').exists())
            self.assertFalse((system / 'usr/bin/sequpdate').exists())
            for name in ('update',):
                self.assertEqual((system / 'usr/bin' / name).readlink(), Path('Update'))
            for name in ('Update', 'update'):
                result = subprocess.run([str(system / 'usr/bin' / name)], input='0\n', capture_output=True, text=True)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn('SeqLinux Updates', result.stdout)

            environment = {**os.environ, "PATH": f"{system / 'usr/bin'}:{os.environ['PATH']}"}
            command = [str(system / 'usr/bin/seqlinux')]
            cases = [(['help'], 0, 'Usage: seqlinux'),
                     (['help'], 0, 'update --status, --Status'),
                     (['help'], 0, 'update --help'),
                     (['update', '--help'], 0, '--status (or --Status)'),
                     (['update'], 0, 'SeqLinux Updates'),
                     (['unknown'], 2, 'Unknown command')]
            for arguments, code, message in cases:
                with self.subTest(arguments=arguments):
                    result = subprocess.run(command + arguments, input='0\n', env=environment,
                                            capture_output=True, text=True)
                    self.assertEqual(result.returncode, code)
                    self.assertIn(message, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
