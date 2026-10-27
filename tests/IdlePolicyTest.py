"""Idle settings tests use temporary configs and mocked processes, never real sleep."""
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'seqlinux/backend'))
import idle
import common


class IdlePolicyTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix='seq-idle-test-')
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        state = patch.object(common, 'STATE_HOME', self.root / 'state')
        state.start()
        self.addCleanup(state.stop)
        for name, value in [('CONFIG', self.root / 'hypr/hypridle.conf'), ('STATE_HOME', self.root / 'state')]:
            helper = patch.object(idle, name, value)
            helper.start()
            self.addCleanup(helper.stop)
        helper = patch.object(idle, 'locker', return_value="'/test home/bin/seq-lock'")
        helper.start()
        self.addCleanup(helper.stop)

    def test_legacy_policy_is_recognized_without_rewriting_it(self):
        idle.CONFIG.parent.mkdir()
        idle.CONFIG.write_text(idle.LEGACY)
        self.assertEqual(idle.get()['lockMinutes'], 5)
        self.assertEqual(idle.CONFIG.read_text(), idle.LEGACY)

    def test_valid_timers_roundtrip_and_commands_are_fixed(self):
        value = dict(lockMinutes=1, displayMinutes=7, suspendMinutes=15, lockBeforeSleep=True)
        text = idle.render(value)
        self.assertEqual(idle.policy(text), value)
        self.assertIn('timeout = 420', text)
        self.assertIn('timeout = 900', text)
        self.assertIn('on-timeout = systemctl suspend', text)
        self.assertNotIn('unlock_cmd', text)

    def test_disabling_all_timers_keeps_manual_lock_and_never_unlocks(self):
        text = idle.render(dict(lockMinutes=0, displayMinutes=0, suspendMinutes=0, lockBeforeSleep=False))
        self.assertNotIn('listener {', text)
        self.assertIn('lock_cmd =', text)
        self.assertNotIn('unlock_cmd', text)
        self.assertIn('before_sleep_cmd = \n', text)

    def test_bad_values_are_rejected(self):
        for key, value in [('lockMinutes', True), ('suspendMinutes', -1), ('displayMinutes', 1441),
                           ('lockMinutes', '5; reboot'), ('lockBeforeSleep', 'false')]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                idle.validate({**idle.DEFAULTS, key: value})
        with self.assertRaises(ValueError):
            idle.validate({**idle.DEFAULTS, 'command': 'reboot'})

    def test_custom_and_manually_edited_managed_configs_are_not_overwritten(self):
        for text in ['listener { timeout = 1 }', idle.render(idle.DEFAULTS) + '# Personal edit\n']:
            with self.assertRaises(ValueError):
                idle.policy(text)

    def test_unknown_config_refuses_before_stopping_a_process(self):
        idle.CONFIG.parent.mkdir()
        idle.CONFIG.write_text('# Custom\nlistener { timeout = 12 }\n')
        with patch.object(idle, 'check_session'), patch.object(idle, 'current_daemon') as process, \
                patch.object(idle.shutil, 'which', return_value='/usr/bin/hypridle'):
            with self.assertRaises(ValueError):
                idle.apply(idle.DEFAULTS)
            process.assert_not_called()

    def test_config_symlinks_are_refused(self):
        idle.CONFIG.parent.mkdir()
        other = self.root / 'personal'
        other.write_text(idle.LEGACY)
        idle.CONFIG.symlink_to(other)
        self.assertFalse(idle.get()['available'])

    def test_failed_start_restores_previous_config(self):
        idle.CONFIG.parent.mkdir()
        idle.CONFIG.write_text(idle.LEGACY)
        with patch.object(idle, 'check_session'), patch.object(idle, 'current_daemon', return_value=None), \
                patch.object(idle.shutil, 'which', return_value='/usr/bin/hypridle'), \
                patch.object(idle, 'start_daemon', side_effect=[RuntimeError('fixture start failure'), None]):
            with self.assertRaisesRegex(RuntimeError, 'fixture start failure'):
                idle.apply({**idle.DEFAULTS, 'lockMinutes': 30})
        self.assertEqual(idle.CONFIG.read_text(), idle.LEGACY)
        backup = next((idle.STATE_HOME / 'idle-backups').glob('*.conf'))
        self.assertEqual(backup.read_text(), idle.LEGACY)
        self.assertEqual(backup.stat().st_mode & 0o777, 0o600)

    def test_lua_logout_constructs_dispatcher_before_dispatching(self):
        import subprocess
        source = (ROOT / 'seqlinux/services/SessionActions.qml').read_text()
        self.assertIn('hl.dispatch(hl.dsp.exit())', source)
        harness = '''local calls = 0
hl = {dsp = {exit = function() return {kind = 'exit'} end},
dispatch = function(value) assert(type(value) == 'table' and value.kind == 'exit'); calls = calls + 1 end}
hl.dispatch(hl.dsp.exit())
assert(calls == 1)
'''
        subprocess.run(['lua', '-e', harness], check=True)


if __name__ == '__main__':
    unittest.main()
