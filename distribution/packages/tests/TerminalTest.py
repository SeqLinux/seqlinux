"""Exercise a real interactive Bash through a private PTY, never the user's rc."""
import errno
import fcntl
import os
from pathlib import Path
import pty
import subprocess
import struct
import termios
import tempfile
import unittest

TERMINAL = Path(__file__).resolve().parents[2] / "terminal"


class TerminalTest(unittest.TestCase):
    def run_shell(self, command, personal="", entry="bashrc", disabled=False, columns=120):
        with tempfile.TemporaryDirectory(prefix="seq-terminal-test-") as temporary:
            home = Path(temporary)
            (home / ".bashrc").write_text(personal)
            binary = home / "bin/fastfetch"
            binary.parent.mkdir()
            binary.write_text("#!/bin/bash\nprintf 'FETCH_MARKER:%s\\n' \"$*\"\n")
            binary.chmod(0o755)
            if disabled:
                marker = home / ".config/seqlinux/terminal-no-fetch"
                marker.parent.mkdir(parents=True)
                marker.touch()
            environment = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
                               PATH=str(binary.parent) + ":/usr/bin", TERM="xterm-256color", STARSHIP_SHELL="bash")
            for key in ("SEQ_TERMINAL_WELCOMED", "SEQ_TERMINAL_CLEAN", "SEQ_TERMINAL_PROFILE_LOADED", "SSH_CONNECTION"):
                environment.pop(key, None)
            master, slave = pty.openpty()
            fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 36, columns, 0, 0))
            try:
                process = subprocess.Popen(["bash", "--noprofile", "--rcfile", str(TERMINAL / entry), "-ic", command],
                                           stdin=slave, stdout=slave, stderr=slave, cwd=home, env=environment)
                os.close(slave)
                slave = None
                output = b""
                while True:
                    try:
                        chunk = os.read(master, 65536)
                        if not chunk:
                            break
                        output += chunk
                    except OSError as error:
                        if error.errno == errno.EIO:
                            break
                        raise
                self.assertEqual(process.wait(timeout=10), 0, output.decode(errors="replace"))
                return output.decode(errors="replace")
            finally:
                os.close(master)
                if slave is not None:
                    os.close(slave)

    def test_real_interactive_welcome_only_once(self):
        output = self.run_shell('source "' + str(TERMINAL / "bashrc") + '"; seq-terminal-help')
        self.assertEqual(output.count("FETCH_MARKER"), 1)
        self.assertIn("Ctrl+R", output)

    def test_known_laptop_welcome_and_new_profile_do_not_duplicate(self):
        personal = '[[ -n ${SEQ_TERMINAL_CLEAN-} ]] || fastfetch\n'
        output = self.run_shell("true", personal=personal, entry="interactive.bash")
        self.assertEqual(output.count("FETCH_MARKER"), 1)

    def test_new_iso_bashrc_still_shows_welcome_in_seq_terminal(self):
        personal = 'source "' + str(TERMINAL / "bashrc") + '"\n'
        output = self.run_shell("true", personal=personal, entry="interactive.bash")
        self.assertEqual(output.count("FETCH_MARKER"), 1)

    def test_user_can_disable_startup_information(self):
        self.assertNotIn("FETCH_MARKER", self.run_shell("true", disabled=True))

    def test_narrow_terminal_hides_only_logo_not_user_configuration(self):
        self.assertIn("FETCH_MARKER:--logo none", self.run_shell("true", columns=80))
        self.assertNotIn("--logo none", self.run_shell("true", columns=140))

    def test_mkcd_and_up_handle_spaces_and_invalid_values(self):
        output = self.run_shell('mkcd "a directory" && [[ $PWD == *"/a directory" ]] && up && '
                                '[[ $PWD != *"/a directory" ]] && ! up bad && ! up 0 && '
                                'up 01 && printf "FUNCTIONS_OK\\n"')
        self.assertIn("FUNCTIONS_OK", output)

    def test_non_interactive_source_is_silent_and_does_not_add_functions(self):
        answer = subprocess.run(["bash", "--noprofile", "-c", 'source "' + str(TERMINAL / "bashrc")
                                 + '"; ! declare -F mkcd'], capture_output=True, text=True)
        self.assertEqual(answer.returncode, 0)
        self.assertEqual(answer.stdout + answer.stderr, "")


if __name__ == "__main__":
    unittest.main()
