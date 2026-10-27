"""User-owned idle policy. Never unlock a session or change PAM authentication."""
import json
import os
from pathlib import Path
import shlex
import shutil
import signal
import subprocess
import tempfile
import time

from common import CONFIG_HOME, STATE_HOME, lock, run

CONFIG = CONFIG_HOME / 'hypr/hypridle.conf'
PREFIX = '# SeqShell idle policy v1: '
DEFAULTS = dict(lockMinutes=5, displayMinutes=10, suspendMinutes=0, lockBeforeSleep=True)
LEGACY = '''general {
    lock_cmd = ~/.local/bin/seq-lock
    before_sleep_cmd = ~/.local/bin/seq-lock
    # after_sleep_cmd = hyprctl dispatch dpms on
    ignore_dbus_inhibit = false
}
# 5 minutes → lock
listener {
    timeout = 300
    on-timeout = loginctl lock-session
}
# 10 minutes → displays off
listener {
    timeout = 600
    on-timeout = hyprctl eval 'hl.dispatch(hl.dsp.dpms({action="off"}))'
    on-resume = hyprctl eval 'hl.dispatch(hl.dsp.dpms({action="on"}))'
}
'''


def validate(value):
    if not isinstance(value, dict) or set(value) != set(DEFAULTS):
        raise ValueError('Expected lock, display and suspend timers and the before-sleep option')
    for key in ('lockMinutes', 'displayMinutes', 'suspendMinutes'):
        if type(value[key]) is not int or not 0 <= value[key] <= 1440:
            raise ValueError('Timers must be whole minutes from 0 (Never) to 1440')
    if type(value['lockBeforeSleep']) is not bool:
        raise ValueError('Lock before sleep must be a boolean')
    return dict(value)


def locker():
    local = Path.home() / '.local/bin/seq-lock'
    candidate = shutil.which('seq-lock') or (str(local) if local.is_file() else '')
    if not candidate or any(char in candidate for char in '\n\r#'):
        raise ValueError('Seq Lock helper is unavailable or has an unsupported path')
    return shlex.quote(candidate)


def render(value):
    value = validate(value)
    command = locker()
    lines = [PREFIX + json.dumps(value, sort_keys=True),
             '# Generated from Settings → Lock & Sleep. Manual locking stays enabled.',
             'general {', '    lock_cmd = ' + command,
             '    before_sleep_cmd = ' + (command if value['lockBeforeSleep'] else ''),
             '    after_sleep_cmd = hyprctl eval \'hl.dispatch(hl.dsp.dpms({action="on"}))\'',
             '    ignore_dbus_inhibit = false', '}', '']
    actions = {
        'lockMinutes': ('loginctl lock-session', ''),
        'displayMinutes': ('hyprctl eval \'hl.dispatch(hl.dsp.dpms({action="off"}))\'',
                           'hyprctl eval \'hl.dispatch(hl.dsp.dpms({action="on"}))\''),
        'suspendMinutes': ('systemctl suspend', ''),
    }
    for key, (timeout, resume) in actions.items():
        if value[key]:
            lines += ['listener {', f'    timeout = {value[key] * 60}', '    on-timeout = ' + timeout]
            if resume:
                lines.append('    on-resume = ' + resume)
            lines += ['}', '']
    return '\n'.join(lines) + '\n'


def normalized(text):
    return ''.join(line.split('#', 1)[0].strip() for line in text.splitlines())


def policy(text):
    if text.startswith(PREFIX):
        value = validate(json.loads(text.splitlines()[0][len(PREFIX):]))
        if text != render(value):
            raise ValueError('Hypridle config was edited outside SeqShell; it will not be overwritten')
        return value
    if not text or normalized(text) == normalized(LEGACY):
        return dict(DEFAULTS)
    raise ValueError('Custom Hypridle config detected. Keep it or back it up before adopting SeqShell timers')


def get():
    try:
        if CONFIG.is_symlink():
            raise ValueError('Symlinked Hypridle configs are not overwritten')
        value = policy(CONFIG.read_text() if CONFIG.exists() else '')
        return {**value, 'available': bool(shutil.which('hypridle')), 'reason': ''}
    except (ValueError, OSError) as error:
        return {**DEFAULTS, 'available': False, 'reason': str(error)}


def atomic_config(text):
    CONFIG.parent.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(prefix='.seq-idle-', dir=CONFIG.parent)
    try:
        with os.fdopen(fd, 'w') as stream:
            stream.write(text)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(name, CONFIG)
    finally:
        if os.path.exists(name):
            os.unlink(name)


def check_session():
    helper = shutil.which('seqshell-session') or str(Path.home() / '.local/bin/seqshell-session')
    run([helper, 'check'])


def current_daemon():
    """Select only this user's Hypridle on the same Wayland connection."""
    found = []
    for entry in Path('/proc').iterdir():
        if not entry.name.isdigit():
            continue
        try:
            if entry.stat().st_uid != os.getuid() or (entry / 'comm').read_text().strip() != 'hypridle':
                continue
            # Compare only session identity; never log or export process environments.
            identity = {}
            for pair in (entry / 'environ').read_bytes().split(b'\0'):
                key, _, value = pair.partition(b'=')
                if key in (b'WAYLAND_DISPLAY', b'XDG_RUNTIME_DIR'):
                    identity[key.decode()] = value.decode()
            if any(identity.get(key) != os.environ.get(key) for key in ('WAYLAND_DISPLAY', 'XDG_RUNTIME_DIR')):
                continue
            args = (entry / 'cmdline').read_bytes().decode().strip('\0').split('\0')
            if len(args) != 1:
                raise ValueError('Hypridle uses custom launch arguments; not restarting it automatically')
            found.append(int(entry.name))
        except (FileNotFoundError, ProcessLookupError):
            continue
    if len(found) > 1:
        raise ValueError('Multiple Hypridle processes on this display; not guessing which to restart')
    return found[0] if found else None


def start_daemon():
    STATE_HOME.mkdir(parents=True, exist_ok=True)
    log = STATE_HOME / 'hypridle.log'
    with log.open('ab') as stream:
        process = subprocess.Popen([shutil.which('hypridle') or 'hypridle'], stdout=stream, stderr=stream,
                                   start_new_session=True)
    time.sleep(0.3)
    if process.poll() is not None:
        raise RuntimeError('Hypridle did not stay running; see ' + str(log))


def stop_daemon(pid):
    # Hold a pidfd so PID reuse cannot redirect a stop request to another app.
    descriptor = os.pidfd_open(pid)
    try:
        if current_daemon() != pid:
            raise ValueError('Hypridle session identity changed; nothing was stopped')
        signal.pidfd_send_signal(descriptor, signal.SIGTERM)
        import select
        poller = select.poll()
        poller.register(descriptor, select.POLLIN)
        if not poller.poll(2000):
            raise RuntimeError('Hypridle did not stop; no force kill was attempted')
    finally:
        os.close(descriptor)


def apply(value):
    value = validate(value)
    check_session()
    if not shutil.which('hypridle'):
        raise ValueError('Hypridle is not installed')
    with lock('idle'):
        if CONFIG.is_symlink():
            raise ValueError('Symlinked Hypridle configs are not overwritten')
        old = CONFIG.read_text() if CONFIG.exists() else ''
        policy(old)  # Refuse unknown/custom content before saving or stopping anything.
        new = render(value)
        pid = current_daemon()
        backup = STATE_HOME / 'idle-backups'
        backup.mkdir(parents=True, exist_ok=True)
        fd, path = tempfile.mkstemp(prefix='hypridle-', suffix='.conf', dir=backup)
        with os.fdopen(fd, 'w') as stream:
            stream.write(old)
        atomic_config(new)
        try:
            if pid:
                stop_daemon(pid)
            start_daemon()
        except Exception:
            atomic_config(old)
            if not current_daemon():
                start_daemon()
            raise
