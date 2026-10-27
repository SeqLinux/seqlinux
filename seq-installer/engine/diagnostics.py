"""Bounded, read-only support report from fixed installer logs.

No request, caller path, subprocess, mount operation or credential file is read.
The ISO-only polkit helper exposes this report, never a general root shell.
"""
import os
from pathlib import Path
import re
import stat
import unicodedata

from policy import Refused

LOGS = ("/run/seq-installer/install.log", "/var/log/archinstall/install.log")
MAX_BYTES = 128 * 1024
MAX_LINES = 240
ANSI = re.compile(r"\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\))")
SENSITIVE = re.compile(r"(?i)\b\w*(?:password|passwd|secret|token|private_key)\w*\b\s*[=:]")
HASH = re.compile(r"\$(?:y|6|5|2[aby])\$[^\s\"',}]+")


def sanitise(text):
    text = ANSI.sub("", text).replace("\r", "\n")
    text = "".join(char for char in text if char in "\n\t" or unicodedata.category(char)[0] != "C")
    lines = []
    for line in text.splitlines():
        # Drop the whole field rather than attempting to parse arbitrary log JSON.
        if SENSITIVE.search(line.replace('"', "").replace("'", "")):
            lines.append("[Sensitive field omitted]")
        else:
            lines.append(HASH.sub("[Password hash omitted]", line))
    return "\n".join(lines[-MAX_LINES:])


def _trusted(info, directory=False):
    if (info.st_uid != 0 or info.st_mode & (stat.S_IWGRP | stat.S_IWOTH)
            or not (stat.S_ISDIR(info.st_mode) if directory else stat.S_ISREG(info.st_mode))):
        raise Refused("Untrusted diagnostic log; refusing to read it.")


def read_log(path):
    """Walk every component with no-follow FDs, including the final log file."""
    parts = Path(path).parts
    if not parts or parts[0] != "/" or ".." in parts:
        raise Refused("Invalid fixed diagnostic path.")
    descriptor = os.open("/", os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC)
    try:
        _trusted(os.fstat(descriptor), directory=True)
        for index, component in enumerate(parts[1:]):
            directory = index < len(parts) - 2
            flags = os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK
            if directory:
                flags |= os.O_DIRECTORY
            following = os.open(component, flags, dir_fd=descriptor)
            os.close(descriptor)
            descriptor = following
            _trusted(os.fstat(descriptor), directory=directory)
        length = os.fstat(descriptor).st_size
        start = max(0, length - MAX_BYTES)
        os.lseek(descriptor, start, os.SEEK_SET)
        data = os.read(descriptor, MAX_BYTES)
        if start:
            data = data.partition(b"\n")[2]
        return sanitise(data.decode("utf-8", errors="replace"))
    finally:
        os.close(descriptor)


def collect():
    if os.geteuid() != 0:
        raise Refused("Use seq-installer-logs from the active installer session.")
    from host import trusted_tree, IMAGE_MARKER, IMAGE_CONTRACT
    if trusted_tree(IMAGE_MARKER).read_text().strip() != IMAGE_CONTRACT:
        raise Refused("Installer diagnostics are available only in the installer image.")
    sections = ["SeqLinux installer diagnostic report\nReview before sharing. No automatic upload."]
    found = False
    for path in LOGS:
        try:
            body = read_log(path)
            found = True
        except FileNotFoundError:
            body = "Not created in this boot. Logs in /run do not survive a reboot."
        except (OSError, Refused) as error:
            # Do not substitute a different path or suppress an unsafe-file failure.
            body = "Cannot read trusted log: " + type(error).__name__
        sections.append(f"\n--- {path} (last {MAX_LINES} lines, at most {MAX_BYTES} bytes) ---\n{body}")
    return {"event": "diagnostics", "available": found, "text": "\n".join(sections)}
