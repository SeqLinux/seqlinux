#!/usr/bin/env python3
"""Audit tracked/staged sources, or a clean export, without displaying secrets."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
DENIED_PARTS = {".ssh", ".gnupg", ".aws", ".codex", ".agents", "__pycache__", "CMakeFiles",
                "work", "outputs", "build", "backups", "node_modules"}
DENIED_SUFFIXES = {".pyc", ".pyo", ".iso", ".raw", ".qcow2", ".vdi", ".vmdk", ".pem", ".key",
                   ".p12", ".pfx", ".kdbx", ".gpg", ".log", ".err", ".bak"}
PUBLIC_KEY = "distribution/repository/seqlinux-release.asc"
LARGE_WALLPAPERS = {
    "distribution/branding/assets/wallpapers/Minimalism/BlackMinimalism.png",
    "distribution/branding/assets/wallpapers/Minimalism/WhiteMinimalism.png",
    "distribution/branding/assets/wallpapers/Nature/Nature1.png",
    "distribution/branding/assets/wallpapers/Nature/Nature2.png",
}
RULES = {
    "private-key-block": re.compile(rb"(?m)^-----BEGIN (?:OPENSSH |RSA |EC |DSA |PGP )?PRIVATE KEY(?: BLOCK)?-----"),
    "github-token": re.compile(rb"\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{40,})\b"),
    "aws-access-key": re.compile(rb"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b"),
    "credential-in-url": re.compile(rb"https?://[^\s/:]+:[^\s/@]{5,}@"),
}


def paths(staged=False):
    if (ROOT / ".git").exists():
        command = ["git", "ls-files", "-z"]
        if staged:
            command = ["git", "diff", "--cached", "--name-only", "--diff-filter=ACMR", "-z"]
        result = subprocess.run(command, cwd=ROOT, check=True, capture_output=True)
        return [ROOT / name.decode() for name in result.stdout.split(b"\0") if name]
    return [item for item in ROOT.rglob("*") if item.is_file() or item.is_symlink()]


def audit(candidates, staged=False):
    findings = []
    count = total = 0
    for path in sorted(candidates):
        relative = path.relative_to(ROOT)
        name = relative.as_posix()
        forbidden = (any(part in DENIED_PARTS for part in relative.parts)
                     or path.suffix in DENIED_SUFFIXES or path.name.startswith((".env", "id_rsa", "id_ed25519"))
                     or ".pkg.tar." in path.name or path.name.endswith((".tar.gz", ".tar.zst"))
                     or (path.suffix == ".asc" and name != PUBLIC_KEY))
        if forbidden or path.is_symlink():
            findings.append({"path": name, "rule": "forbidden-file-or-symlink"})
            continue
        # A clean working file does not prove that its staged blob is clean.
        raw = (subprocess.run(["git", "show", ":" + name], cwd=ROOT, check=True,
                              capture_output=True).stdout if staged else path.read_bytes())
        count += 1
        total += len(raw)
        size_limit_mib = 10
        if name in LARGE_WALLPAPERS and raw.startswith(b"\x89PNG\r\n\x1a\n"):
            size_limit_mib = 25
        if len(raw) > size_limit_mib * 1024 * 1024:
            findings.append({"path": name, "rule": "unexpected-large-file"})
        if path.suffix in (".png", ".jpg", ".jpeg"):
            continue
        if raw.startswith(b"\x7fELF"):
            findings.append({"path": name, "rule": "compiled-binary"})
        for label, rule in RULES.items():
            for match in rule.finditer(raw):
                findings.append({"path": name, "line": raw.count(b"\n", 0, match.start()) + 1,
                                 "rule": label})
    return {"files": count, "bytes": total, "findings": findings,
            "scope": "Heuristic checks only; review code and use an independent secret scanner before publication."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--staged", action="store_true", help="Inspect staged additions/changes only")
    args = parser.parse_args()
    result = audit(paths(args.staged), args.staged)
    print(json.dumps(result, indent=2))
    sys.exit(bool(result["findings"]))
