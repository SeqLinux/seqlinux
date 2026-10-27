# SeqLinux

**Simple. Powerful. Yours.**

Private development workspace for SeqLinux, an Arch-based Linux distribution
with its own Hyprland desktop and modular Quickshell interface.

## Source layout

| Directory | Responsibility |
| --- | --- |
| `seqlinux/` | SeqShell UI, preferences, and desktop backends |
| `seq-lock/` | Independent lock screen and authentication UI |
| `integration/` | Session guards, launchers, user services, and recovery components |
| `seq-installer/` | QML wizard, native Qt bridges, privileged installation engine, and tests |
| `distribution/` | ArchISO profile, branding, defaults, terminal, and pacman packaging |
| `tests/` | SeqShell safety, validation, session-isolation, and UI tests |
| `tools/` | Source-tree audit before committing or uploading |

The organization's public presentation is maintained separately in
[SeqLinux/.github](https://github.com/SeqLinux/.github).

## Development boundaries

- Keep the host's working Hyprland/session configuration intact. Test separately.
- Never run installation/storage tests against a host physical disk.
- Run monitor mutation and session-lock crash tests only in an isolated compositor.
- Use stock Arch build dependencies for portable installer binaries; the builder
  rejects newer CPU ISA requirements and build-machine library paths.
- Code belongs in system packages; personal settings remain user-owned.
- Do not place signing keys, credentials, home backups, ISO images, or virtual
  disks in this repository. A `.gitignore` is a safety net, not a secret scanner.

See [CONTRIBUTING.md](CONTRIBUTING.md), [integration/README.md](integration/README.md),
[seq-installer/README.md](seq-installer/README.md), and
[distribution/README.md](distribution/README.md) before modifying these components.

## Local source checks

On a Linux development machine with Python and the test dependencies installed:

```sh
python3 tools/audit_source.py
python3 -m unittest discover -s tests -p '*Test.py'
python3 -m unittest discover -s seq-installer/tests -p '*Test.py'
python3 -m unittest discover -s distribution/packages/tests -p '*Test.py'
```

Session-isolation tests bind temporary Unix sockets; restrictive sandboxes may
block those fixtures. Shell tests also invoke Bash and system utilities. The
tests must not be replaced by successful-looking mocks of real hardware checks.

The ISO packaging and signed-release tests require a separately supplied,
signed release snapshot at `outputs/<snapshot>` named in
`distribution/repository/config.json`, plus ArchISO tooling for ISO staging.
They explicitly **skip** when the snapshot is absent from a source-only clone.
Alternatively, set `SEQLINUX_RELEASE_FIXTURE` to the signed snapshot's directory
outside the clone; these tests never need its private signing key.
Set `SEQLINUX_REQUIRE_RELEASE_FIXTURE=1` when validating a release to make a
missing snapshot an error instead. A skipped test is not release validation.

Qt/QML tests and fresh-ISO installation/boot checks are separate from the Python
suites; see the component documentation.

## Continuous integration

GitHub Actions runs source checks on pushes, pull requests, and manual requests:
tracked-file audit, Python/shell/JSON syntax, backend/installer/package unit tests,
and a redacted Gitleaks scan of the complete fetched Git history. Action and
scanner versions are pinned by commit or image digest. The scanner runs locally
inside a network-disabled, read-only container on a disposable GitHub runner.

Workflow permissions are read-only; checkout credentials are not persisted.
No signing keys, repository-server credentials, self-hosted runners, paid scanning
service, package upload, or ISO publication are configured. The installer suite
explicitly skips external signed-release/ISO fixtures absent from the clone.
These source checks do not certify QML rendering, native builds, installation,
hardware support, or release readiness. Review the skip messages in each run.

Run the same syntax check locally with `python3 tools/check_source.py`.
The Linux source tests require Bash, Lua, Python 3, bsdtar, and PyGObject/GLib typelibs;
CI installs these test dependencies on its disposable Ubuntu runner only.

## Packages and ISO builds

Follow [distribution/packages/README.ru.md](distribution/packages/README.ru.md)
for package preparation, signing, publication, and existing-install migration.
Follow [distribution/README.md](distribution/README.md) for the stock-Arch
installer build, ISO preparation, and disposable VM checks.

The current repository endpoint in the distribution config is a home-LAN server,
not a public download service. Do not disable signature checking to work around
network reachability. An ISO is an installation image; installed systems update
through signed pacman packages.

## Publication and licensing

Original SeqLinux software is licensed under **GPL-3.0-only**; see [LICENSE](LICENSE).
Artwork, branding, and third-party material are not automatically covered by
that grant. See [LICENSE-STATUS.md](LICENSE-STATUS.md) for scope and release-review
requirements. The repository remains private.
