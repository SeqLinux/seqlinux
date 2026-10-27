#!/usr/bin/env python3
"""Check tracked source syntax without importing code or running scripts."""
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def check(path):
    """Return the language checked, or None for an unsupported data/source file."""
    raw = path.read_bytes()
    first = raw.split(b'\n', 1)[0]
    if path.suffix == '.py' or (first.startswith(b'#!') and b'python' in first):
        compile(raw, str(path), 'exec')
        return 'Python'
    if (path.suffix in ('.sh', '.bash') or path.name in ('bashrc', 'PKGBUILD', 'PKGBUILD.in')
            or (first.startswith(b'#!') and (b'/bash' in first or b'env bash' in first or first == b'#!/bin/sh'))):
        subprocess.run(['bash', '-n', str(path)], check=True, capture_output=True)
        return 'Shell'
    if path.suffix == '.json':
        json.loads(raw)
        return 'JSON'
    return None


def main():
    names = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).split(b'\0')
    counts = {}
    failed = False
    for name in filter(None, names):
        path = ROOT / name.decode()
        if path.is_symlink():
            print(f'{name.decode()}: tracked symlinks require explicit review', file=sys.stderr)
            failed = True
            continue
        try:
            language = check(path)
            if language:
                counts[language] = counts.get(language, 0) + 1
        except (SyntaxError, ValueError, OSError, subprocess.CalledProcessError) as error:
            # Report the failing file; do not echo possibly sensitive source lines.
            detail = error.msg if isinstance(error, SyntaxError) else type(error).__name__
            print(f'{name.decode()}: {detail}', file=sys.stderr)
            failed = True
    print(json.dumps({'checked': counts, 'failed': failed}, sort_keys=True))
    return int(failed)


if __name__ == '__main__':
    sys.exit(main())
