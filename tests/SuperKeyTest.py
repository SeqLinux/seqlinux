"""Test the Lua startup binding with a fake compositor and isolated preferences."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "integration/hypr/seqlinux/super-key.lua"


class SuperKeyTest(unittest.TestCase):
    def run_binding(self, preference):
        harness = 'local count=0; hl={bind=function(key, action, options) assert(key=="SUPER + SUPER_L"); assert(options.release); count=count+1 end, dsp={exec_cmd=function(command) assert(command=="qs -c seqlinux ipc call super tap"); return {} end}}; dofile(' + json.dumps(str(SCRIPT)) + '); print(count)'
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory) / "seqlinux"
            config.mkdir()
            if preference is not None:
                (config / "seqshell.ini").write_text(preference)
            result = subprocess.run(["lua", "-e", harness], capture_output=True, text=True, check=True,
                                    env={**os.environ, "XDG_CONFIG_HOME": directory})
        return int(result.stdout.strip())

    def test_none_creates_no_binding(self):
        self.assertEqual(self.run_binding("[SeqShell]\nsuperTapAction=none\n"), 0)

    def test_default_and_actions_keep_one_tap_binding(self):
        self.assertEqual(self.run_binding(None), 1)
        for action in ("launcher", "menu", "settings", "controlcenter"):
            with self.subTest(action=action):
                self.assertEqual(self.run_binding("[SeqShell]\nsuperTapAction=" + action + "\n"), 1)

    def test_other_settings_sections_do_not_disable_the_binding(self):
        self.assertEqual(self.run_binding("[Other]\nsuperTapAction=none\n[SeqShell]\naccent=#72db85\n"), 1)


if __name__ == "__main__":
    unittest.main()
