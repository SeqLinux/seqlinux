# SeqLinux packages and repository

| Package | Contents |
|---|---|
| `seqshell` | SeqShell, Seq Lock, the Python backend, session helpers, user services, a renderer probe, and fallback Waybar |
| `seqlinux-branding` | Logos, wallpapers, the SDDM theme, and Fastfetch branding |
| `seqlinux-terminal` | Seq Terminal with Kitty, Bash, Starship, fzf, completion, history, and shortcuts |
| `seqlinux-keyring` | The public release key for pacman |

Package versions are independent of the ISO version. Increase `pkgrel` when
releasing changes under the same `pkgver`. See [LICENSE-STATUS.md](../../LICENSE-STATUS.md)
for distribution and asset licensing.

## Build the packages

Use an Arch or SeqLinux system. For release builds, use a clean Arch VM or a
devtools clean chroot. Run the package build as a regular user.

```sh
sudo pacman -Syu --needed base-devel python gnupg devtools
python3 distribution/packages/prepare.py work/packages-release-r1
cd work/packages-release-r1
makepkg --verifysource
makepkg --log
```

The generated PKGBUILD pins the checksum of `payload.tar.gz`.
`source-manifest.json` records the contents. Keep build artifacts, private
keys, virtual disks, and backups outside Git.

## Prepare the release keyring

Generate a signing key on a trusted machine. Protect it with a passphrase and
keep the private key backup and the revocation certificate offline. Replace the
placeholder below with the full primary fingerprint and verify it independently.

```sh
gpg --full-generate-key
gpg --list-secret-keys --keyid-format long --fingerprint
export RELEASE_FPR='REPLACE_WITH_FULL_PRIMARY_KEY_FINGERPRINT'
gpg --armor --export "$RELEASE_FPR" > seqlinux-release.asc
python3 distribution/packages/prepare_keyring.py work/keyring-release-r1 seqlinux-release.asc --fingerprint "$RELEASE_FPR"
cd work/keyring-release-r1
makepkg --log
```

Upload only the public key. For key rotation, distribute an updated keyring
signed with the existing trusted key before signing releases with its replacement.

## Publish a signed snapshot

From the repository root, after building the packages and keyring:

```sh
python3 distribution/packages/publish.py outputs/pacman-release-r1 \
  work/packages-release-r1/*.pkg.tar.zst work/keyring-release-r1/*.pkg.tar.zst \
  --key "$RELEASE_FPR"
```

The publisher signs the packages, the pacman database, and the snapshot checksum
manifest. It creates a new output directory. Supply the previous snapshot on
subsequent releases so clients can still fetch older package files during
a channel switch. Published archives are immutable.

```sh
python3 distribution/packages/prepare.py work/packages-release-r2 --pkgrel 4
# Build the packages with makepkg in work/packages-release-r2.
python3 distribution/packages/publish.py outputs/pacman-release-r2 \
  work/packages-release-r2/*.pkg.tar.zst work/keyring-release-r1/*.pkg.tar.zst \
  --key "$RELEASE_FPR" --previous outputs/pacman-release-r1
```

## Self-host a snapshot with Caddy

Use an unprivileged Debian container or a dedicated Debian VM. On Proxmox, give
the guest its own IP and keep host mounts, devices, and VM disks outside it.
Run the following commands as root in the guest:

```sh
apt update
apt install caddy python3 gnupg rsync openssh-server
adduser repo
install -d -o repo -g repo -m 0755 /srv/seqlinux-repo /srv/seqlinux-incoming
install -d -m 0755 /opt/seqlinux-repo /etc/seqlinux-repo
```

Set up public-key SSH access for `repo`. As administrator, copy
`server/activate.py` to `/opt/seqlinux-repo/activate.py` and the verified public
key to `/etc/seqlinux-repo/seqlinux-release.asc`.

```sh
gpg --show-keys --fingerprint /etc/seqlinux-repo/seqlinux-release.asc
gpg --dearmor --output /etc/seqlinux-repo/release.gpg /etc/seqlinux-repo/seqlinux-release.asc
chmod 0644 /etc/seqlinux-repo/release.gpg
```

Keep the script and keyring owned by root. Use the pinned keyring to verify
uploads and keep the private signing key on the signing machine.

For LAN-only testing you can use `:80` as the site address and
`http://CONTAINER_IP/testing` as the pacman server. Keep package signatures
required. Public service should use HTTPS. Set DNS records for a domain you
control, expose TCP 80/443 to the guest, and keep SSH on LAN or VPN. Publish an
AAAA record only when IPv6 works. If the connection uses CGNAT, public hosting
or a reverse proxy with a publicly reachable endpoint may be needed. Use
[the example Caddyfile](server/Caddyfile.example) with your own hostname.

```sh
caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
systemctl reload caddy
```

Upload each release into a new incoming directory. Run activation in the guest
after the upload has finished.

```sh
rsync -av outputs/pacman-release-r1/ repo@SERVER_IP:/srv/seqlinux-incoming/release-r1/
```

```sh
runuser -u repo -- python3 /opt/seqlinux-repo/activate.py \
  /srv/seqlinux-incoming/release-r1 release-r1 \
  --keyring /etc/seqlinux-repo/release.gpg --channel testing
```

Activation verifies the signed manifest and snapshot files before switching the
channel atomically. After testing, repeat activation with `--channel stable`.
Keep separate backups of `/srv/seqlinux-repo` and `/etc/seqlinux-repo`.

## Connect a client

Test in a VM first. Verify the release fingerprint over an independent channel
before trusting the public key.

```sh
curl --fail --location --output seqlinux-release.asc https://repo.example.com/stable/seqlinux-release.asc
gpg --show-keys --fingerprint seqlinux-release.asc
sudo pacman-key --add seqlinux-release.asc
sudo pacman-key --lsign-key "$RELEASE_FPR"
```

Back up `/etc/pacman.conf` and add a separate section alongside the Arch
repositories. Replace the example hostname with the repository you tested.

```ini
[seqlinux]
SigLevel = Required TrustedOnly
Server = https://repo.example.com/stable
```

```sh
sudo pacman -Syu seqlinux-keyring seqshell seqlinux-terminal
```

This performs a full update. Arch dependencies continue to track Arch's rolling
repositories.

### Adopt files from an older ISO

Older ISO installs may contain unowned files that conflict with package
installation. Download the three component archives and verify each signature
with the independently verified release key. From this directory, preview the
migration:

```sh
gpg --verify FILE.pkg.tar.zst.sig FILE.pkg.tar.zst
python3 adopt_legacy.py /path/to/three-components/*.pkg.tar.zst
```

If the plan is correct, apply it from a TTY outside an active update or lock
session, then install the packages:

```sh
sudo python3 adopt_legacy.py --apply /path/to/three-components/*.pkg.tar.zst
sudo pacman -Syu seqshell seqlinux-terminal
```

The script backs up matching unowned files to
`/var/backups/seqlinux/package-adoption-TIMESTAMP`. It also checks legacy
defaults in `/etc/skel`. Changed files and files owned by packages require
manual review. If package installation fails, restore the affected paths from
the specific backup before restarting applications.

### Migrate a legacy SeqShell user configuration

1. Save your work, unlock the session, and close any Seq Lock preview.
2. In a terminal or TTY, stop the panel with
   `systemctl --user stop seqshell.service seqshell-fallback.service`.
3. Check for active Quickshell processes with `pgrep -a -u "$(id -u)" -x 'qs|quickshell'`.
   Leave any active lock process alone. Migration requires Quickshell to be stopped.
4. Review the plan with `seqshell-migrate`, then run `seqshell-migrate --apply`.
5. In Seq Desktop, run `seqshell-session start` or sign in again.

The migration backs up old code, services, and helpers under
`~/.local/state/seqlinux/backups/packaging-TIMESTAMP`, while preserving personal
settings. To roll back, stop the panel, restore the backed-up paths, remove
the compatibility links created by the migration, and run
`systemctl --user daemon-reload`. Keep the backup until sign-in, locking, and
any other installed sessions have been tested.

## Seq Terminal

Launch **Seq Terminal** from the menu or run `seq-terminal`. It supplies a
Kitty/Bash profile with Fastfetch, Starship, command history, fzf, completion,
and shortcuts. Regular Kitty still uses your own configuration. Create
`~/.config/seqlinux/terminal-no-fetch` to disable startup Fastfetch, or run
`seq-terminal-help` for the shortcuts. See [Terminal updates](../terminal/UPDATES.md)
for update commands.

References: [makepkg](https://man.archlinux.org/man/makepkg.8.en),
[repo-add](https://man.archlinux.org/man/repo-add.8.en),
[pacman package signing](https://wiki.archlinux.org/title/Pacman/Package_signing),
[Caddy HTTPS](https://caddyserver.com/docs/automatic-https).
