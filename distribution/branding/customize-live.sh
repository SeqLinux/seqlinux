#!/usr/bin/bash
# ArchISO runs this after package installation and removes the script afterward.
set -euo pipefail
exec /usr/bin/python3 -I /usr/lib/seqlinux/branding.py --identity-only
