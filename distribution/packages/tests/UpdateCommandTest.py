"""Exercise the command using substituted executables, never the host package manager."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[3]
SCRIPT = ROOT / "distribution/terminal/sequpdate"


class UpdateCommandTest(unittest.TestCase):
    def invoke(self, arguments=(), root=False, exit_code=0):
        with tempfile.TemporaryDirectory(prefix="seq-update-test-") as temporary:
            directory = Path(temporary)
            pacman = directory / "pacman"
            sudo = directory / "sudo"
            pacman.write_text('#!/bin/bash\nprintf "pacman:%s\\n" "$*"\nexit ' + str(exit_code) + '\n')
            sudo.write_text('#!/bin/bash\nprintf "sudo\\n"\nexec "$@"\n')
            for binary in (pacman, sudo):
                binary.chmod(0o755)
            source = SCRIPT.read_text().replace('/usr/bin/pacman', str(pacman)).replace('/usr/bin/sudo', str(sudo))
            source = source.replace('(( EUID == 0 ))', '(( ' + ('0' if root else '1') + ' == 0 ))')
            staged = directory / "sequpdate"
            staged.write_text(source)
            return subprocess.run(["bash", str(staged), *arguments], capture_output=True, text=True)

    def test_user_requests_privilege_and_full_upgrade(self):
        result = self.invoke()
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "sudo\npacman:-Syu\n")

    def test_root_does_not_call_sudo(self):
        result = self.invoke(root=True)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "pacman:-Syu\n")

    def test_exit_status_is_not_hidden_or_retried(self):
        result = self.invoke(exit_code=43)
        self.assertEqual(result.returncode, 43)
        self.assertEqual(result.stdout.count('pacman:'), 1)

    def test_help_never_updates(self):
        for argument in ('--help', '-h'):
            result = self.invoke([argument])
            self.assertEqual(result.returncode, 0)
            self.assertIn('Usage:', result.stdout)
            self.assertNotIn('pacman:', result.stdout)

    def test_extra_arguments_cannot_disable_checks_or_select_packages(self):
        for arguments in (['--noconfirm'], ['seqshell'], ['--help', 'extra'], ['-Sy'], ['--', 'x']):
            result = self.invoke(arguments)
            self.assertEqual(result.returncode, 2)
            self.assertNotIn('pacman:', result.stdout)
            self.assertIn('Unsupported arguments', result.stderr)

    def test_package_stages_both_names_without_autostart(self):
        spec = importlib.util.spec_from_file_location('terminal_stage_update_test', ROOT / 'distribution/terminal/stage.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory(prefix='seq-update-stage-') as temporary:
            system = Path(temporary)
            module.stage(system)
            binary = system / 'usr/bin/sequpdate'
            self.assertEqual(binary.read_bytes(), SCRIPT.read_bytes())
            self.assertTrue(binary.stat().st_mode & 0o111)
            self.assertEqual((system / 'usr/bin/update').readlink(), Path('sequpdate'))
            module.stage(system)
            self.assertEqual((system / 'usr/bin/update').readlink(), Path('sequpdate'))


if __name__ == '__main__':
    unittest.main()
