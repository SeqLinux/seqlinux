<div align="center">
  <img src="distribution/branding/assets/logo.svg" alt="" width="96">

  <h1>SeqLinux</h1>
  <p>An Arch Linux distribution with a choice of desktops and its own Hyprland session.</p>
  <p><a href="#desktop-options">Desktop options</a> · <a href="#updates">Updates</a> · <a href="#development">Development</a> · <a href="#licensing">Licensing</a></p>
</div>

## Desktop options

- **Seq Desktop** combines Hyprland with SeqShell, a desktop interface built
  with Quickshell, and Seq Lock, its lock screen.
- **Hyprland, KDE Plasma and GNOME** are also available as installer choices.
  You can select multiple compatible desktops and choose a session at sign-in.
- **Console only** installs the system without a graphical desktop.

See the [installer guide](seq-installer/README.md) for installer details and
the [distribution guide](distribution/README.md) for preparing an ISO.

## Updates

| Command | What it does |
| --- | --- |
| `seqlinux update` | Opens the update menu. Choose a full update, installed SeqLinux packages only, or system packages only. |
| `seqlinux update --status` | Shows the configured channel and compares installed SeqLinux packages with the locally cached package database. |
| `seqlinux help` | Lists available commands and options. |

The installer uses a pinned, signed snapshot for the initial SeqLinux packages.
New installations use the signed **Testing** channel for SeqLinux updates.
Keep package signature verification enabled. See the [package guide](distribution/packages/README.md)
for building, signing, publishing and migrating existing installations.

## Development

Start with [CONTRIBUTING.md](CONTRIBUTING.md).

| Directory | What's inside |
| --- | --- |
| [`seqlinux/`](seqlinux/) | SeqShell interface, settings and desktop services |
| [`seq-lock/`](seq-lock/) | Lock screen and authentication |
| [`seq-installer/`](seq-installer/) | Installer UI, Qt bridges and installation engine |
| [`integration/`](integration/) | Session launchers, services and recovery |
| [`distribution/`](distribution/) | ArchISO profile, branding, defaults and packages |
| [`tests/`](tests/) and [`tools/`](tools/) | Source tests and audit tools |

### Local checks

On Linux, install Bash, Lua, Python 3, bsdtar and the PyGObject/GLib typelibs,
then run from the repository root:

```sh
python3 tools/audit_source.py
python3 tools/check_source.py
python3 -m unittest discover -s tests -p '*Test.py'
python3 -m unittest discover -s seq-installer/tests -p '*Test.py'
python3 -m unittest discover -s distribution/packages/tests -p '*Test.py'
```

Session tests need permission to bind temporary Unix sockets. Use a disposable
VM for installation and storage tests, and an isolated compositor for monitor
changes and lock screen crash tests. Build the installer with stock Arch
dependencies so its binaries remain portable. Keep signing keys, credentials,
backups, ISO images and virtual disks outside the source tree.

### GitHub Actions and release checks

The [Source checks workflow](.github/workflows/checks.yml) audits tracked
files, checks syntax, runs unit tests and scans the fetched Git history with
Gitleaks. Qt/QML rendering, native builds, fresh installations and hardware
support have their own checks in the component guides.

Signed package and ISO tests require a signed snapshot. Use
`outputs/<snapshot>` as specified in
[`distribution/repository/config.json`](distribution/repository/config.json),
or point `SEQLINUX_RELEASE_FIXTURE` to an external snapshot. Set
`SEQLINUX_REQUIRE_RELEASE_FIXTURE=1` during release validation so a missing
snapshot fails the check. ISO staging also needs ArchISO tooling.

## Licensing

Original SeqLinux software is licensed under **GPL 3 only**. See
[LICENSE](LICENSE) and [LICENSE-STATUS.md](LICENSE-STATUS.md) for the scope of the
software license, the terms for wallpapers and branding, and third-party notices.
