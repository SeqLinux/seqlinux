#!/usr/bin/env python3
"""Generate a new build tree from allowlisted sources, never from a home backup."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent / "terminal"))
from stage import stage_user_defaults
sys.path.insert(0, str(Path(__file__).resolve().parent / "repository"))
from staging import stage as stage_repository
import legacy_driver

REPO = Path(__file__).resolve().parents[1]
RELENG = Path("/usr/share/archiso/configs/releng")


def validate_binary(binary):
    # Host CRT objects can silently add x86-64-v3 even with -march=x86-64.
    notes = subprocess.run(["readelf", "-n", str(binary)], text=True,
                           capture_output=True, check=True).stdout
    if "x86-64-baseline" not in notes or any(level in notes for level in
                                            ("x86-64-v2", "x86-64-v3", "x86-64-v4")):
        raise ValueError("Installer ELF requires a newer CPU. Rebuild with distribution/build_installer and a stock Arch sysroot.")
    dynamic = subprocess.run(["readelf", "-d", str(binary)], text=True,
                             capture_output=True, check=True).stdout
    if "RPATH" in dynamic or "RUNPATH" in dynamic:
        raise ValueError("Installer ELF contains a build-machine library search path.")


def write(root, relative, text, executable=False):
    path = root / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    path.chmod(0o755 if executable else 0o644)


def copy(root, relative, source, executable=False):
    path = root / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, path)
    path.chmod(0o755 if executable else 0o644)


def link(root, relative, target):
    path = root / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.symlink_to(target)


def stage_branding(root, payload):
    """Stage only project-owned assets and defaults, never the developer's home."""
    source = REPO / "distribution/branding"
    branding = payload / "branding"
    system = branding / "system"
    copy(branding, "release.json", source / "release.json")
    release = json.loads((source / "release.json").read_text())
    copy(system, "usr/share/backgrounds/seqlinux/default.png", source / "assets/wallpaper.png")
    copy(system, "usr/share/icons/hicolor/scalable/apps/seqlinux.svg", source / "assets/logo.svg")
    shutil.copytree(source / "sddm/seqlinux", system / "usr/share/sddm/themes/seqlinux")
    theme_config = (source / "sddm/seqlinux/theme.conf").read_text().splitlines()
    write(system, "usr/share/sddm/themes/seqlinux/theme.conf", "\n".join(
        f'releaseLabel=SeqLinux {release["version"]}' if line.startswith("releaseLabel=") else line
        for line in theme_config) + "\n")
    copy(system, "usr/lib/seqlinux/branding.py", REPO / "seq-installer/engine/branding.py")
    copy(system, "usr/libexec/seq-brand-system", source / "seq-brand-system", True)
    copy(system, "usr/share/libalpm/hooks/99-seqlinux-branding.hook", source / "99-seqlinux-branding.hook")
    copy(system, "usr/share/seqlinux/branding/logo.txt", source / "assets/logo.txt")
    fetch = json.loads((source / "fastfetch.jsonc").read_text().replace("@VERSION@", release["version"]))
    write(system, "etc/xdg/fastfetch/config.jsonc", json.dumps(fetch, indent=4) + "\n")
    copy(system, "usr/bin/neofetch", source / "neofetch", True)
    write(system, "etc/sddm.conf.d/10-seqlinux-theme.conf",
          "[Theme]\nCurrent=seqlinux\nCursorTheme=breeze_cursors\nCursorSize=24\nFont=Noto Sans,11\n")
    # Plasma discovers this as a normal wallpaper and uses its standard default panel.
    wallpaper = "usr/share/wallpapers/SeqLinux"
    copy(system, wallpaper + "/contents/images/3840x2160.png", source / "assets/wallpaper.png")
    write(system, wallpaper + "/metadata.json", json.dumps({"KPlugin": {
        "Id": "SeqLinux", "Name": "SeqLinux", "Authors": [{"Name": "SeqLinux Project"}]}}))
    look = "usr/share/plasma/look-and-feel/org.seqlinux.desktop"
    write(system, look + "/metadata.json", json.dumps({"KPackageStructure": "Plasma/LookAndFeel",
        "KPlugin": {"Id": "org.seqlinux.desktop", "Name": "SeqLinux", "Version": release["version"]}}))
    copy(system, look + "/contents/defaults", source / "plasma-defaults")
    copy(system, look + "/contents/layouts/org.kde.plasma.desktop-layout.js", source / "seq-desktop-layout.js")
    common = payload / "common-skel"
    # System terminal files are installed from the signed terminal package.
    # Keeping them out of branding also preserves its symlink-free contract.
    stage_user_defaults(common)
    # Preserve the laptop's presentation and editable per-user ASCII logo.
    fetch["logo"]["source"] = "~/.config/fastfetch/logo.txt"
    write(common, ".config/fastfetch/config.jsonc", json.dumps(fetch, indent=4) + "\n")
    copy(common, ".config/fastfetch/logo.txt", source / "assets/logo.txt")
    write(common, ".config/kdeglobals", "[KDE]\nLookAndFeelPackage=org.seqlinux.desktop\n")
    write(common, ".config/kcminputrc", "[Mouse]\ncursorTheme=breeze_cursors\ncursorSize=24\n")
    write(common, ".config/gtk-3.0/settings.ini",
          '[Settings]\ngtk-cursor-theme-name=breeze_cursors\ngtk-cursor-theme-size=24\n')
    write(common, ".icons/default/index.theme", "[Icon Theme]\nInherits=breeze_cursors\n")
    # Give the live installer the same identity/assets, without installed-only hooks.
    copy(root, "usr/share/backgrounds/seqlinux/default.png", source / "assets/wallpaper.png")
    copy(root, "usr/share/icons/hicolor/scalable/apps/seqlinux.svg", source / "assets/logo.svg")
    copy(root, "usr/lib/seqlinux/branding.py", REPO / "seq-installer/engine/branding.py")
    copy(root, "usr/share/seqlinux/branding/release.json", source / "release.json")
    copy(root, "root/customize_airootfs.sh", source / "customize-live.sh", True)


def prepare(destination, binary, shared_cache=None, repository_release=None, legacy_release=None):
    if destination.exists():
        raise ValueError("Use a new output directory; existing build trees are never overwritten.")
    if not binary.is_file():
        raise ValueError("Build seq-installer/native first.")
    validate_binary(binary)
    destination.mkdir(parents=True)
    profile = destination / "profile"
    root = profile / "airootfs"
    for name in ("profiledef.sh", "pacman.conf", "packages.x86_64"):
        copy(profile, name, REPO / "distribution/iso" / name)
    cache = shared_cache.resolve() if shared_cache else destination / "package-cache"
    if not cache.is_relative_to(REPO / "work"):
        raise ValueError("The build cache must stay inside this project's work directory.")
    cache.mkdir(parents=True, exist_ok=True)
    pacman = (profile / "pacman.conf").read_text().replace("CacheDir = /var/cache/pacman/pkg/",
              f"CacheDir = {cache}")
    write(profile, "pacman.conf", pacman)
    # Preserve keyring wiring, not the rescue desktop or unused PXE hooks.
    for relative in ("etc/systemd/system/etc-pacman.d-gnupg.mount",
                     "etc/systemd/system/pacman-init.service", "etc/systemd/journald.conf.d/volatile-storage.conf"):
        copy(root, relative, RELENG / "airootfs" / relative)
    copy(root, "etc/mkinitcpio.conf.d/archiso.conf", REPO / "distribution/iso/archiso.conf")
    copy(root, "usr/lib/initcpio/install/seq-nvidia", REPO / "distribution/iso/seq-nvidia-initramfs", True)
    write(root, "etc/udev/rules.d/61-seq-nvidia.rules",
          'ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x03????", RUN{builtin}+="kmod load nvidia_drm"\n')
    write(root, "etc/modprobe.d/seq-nvidia.conf", "options nvidia_drm modeset=1 fbdev=1\n")
    write(root, "etc/mkinitcpio.d/linux.preset", "PRESETS=('archiso')\nALL_kver='/boot/vmlinuz-linux'\n"
          "archiso_config='/etc/mkinitcpio.conf.d/archiso.conf'\narchiso_image='/boot/initramfs-linux.img'\n")
    write(root, "etc/locale.gen", "en_US.UTF-8 UTF-8\n")
    write(root, "etc/locale.conf", "LANG=en_US.UTF-8\n")
    write(root, "etc/vconsole.conf", "KEYMAP=us\n")
    link(root, "etc/localtime", "/usr/share/zoneinfo/Etc/UTC")
    write(root, "etc/hostname", "seq-installer\n")
    write(root, "etc/passwd", "root:x:0:0:root:/root:/usr/bin/bash\n"
          "seq-installer:x:1000:1000:Seq Installer:/home/seq-installer:/usr/bin/bash\n")
    write(root, "etc/group", "root:x:0:\nseq-installer:x:1000:\n")
    write(root, "etc/shadow", "root:!*:14871::::::\nseq-installer:!*:14871::::::\n")
    write(root, "etc/seq-installer/image", "SeqLinux installer UEFI v2\n")
    copy(root, "etc/seq-installer/hyprland.lua", REPO / "distribution/iso/kiosk.lua")
    copy(root, "usr/libexec/seq-installer-ui", binary, True)
    copy(root, "usr/bin/seq-installer", REPO / "distribution/iso/seq-installer-launch", True)
    for helper in ("seq-installer-session", "seq-installer-terminal", "seq-installer-help",
                   "seq-installer-diagnostics", "seq-installer-recover", "seq-installer-logs"):
        copy(root, "usr/bin/" + helper, REPO / "distribution/iso" / helper, True)
    copy(root, "etc/seq-installer/terminal.bashrc", REPO / "distribution/iso/terminal.bashrc")
    copy(root, "usr/libexec/seq-installer-worker", REPO / "distribution/iso/seq-installer-worker", True)
    copy(root, "usr/libexec/seq-installer-inspect", REPO / "distribution/iso/seq-installer-inspect", True)
    copy(root, "usr/libexec/seq-installer-log-reader", REPO / "distribution/iso/seq-installer-log-reader", True)
    copy(root, "usr/share/polkit-1/actions/org.seqlinux.installer.policy", REPO / "distribution/iso/org.seqlinux.installer.policy")
    copy(root, "etc/polkit-1/rules.d/49-seq-installer.rules", REPO / "distribution/iso/49-seq-installer.rules")
    copy(root, "etc/pacman.conf", REPO / "distribution/iso/pacman-runtime.conf")
    copy(root, "etc/pacman.d/mirrorlist", REPO / "distribution/iso/mirrorlist")
    # Match ArchISO's console autologin pattern. A compositor is not a greetd greeter.
    # TTY2 stays usable when either the UI or the compositor fails.
    for tty in ("tty1", "tty2"):
        write(root, f"etc/systemd/system/getty@{tty}.service.d/autologin.conf",
              '[Service]\nExecStart=\nExecStart=-/usr/bin/agetty --noreset --noclear --autologin seq-installer - ${TERM}\n')
        link(root, f"etc/systemd/system/getty.target.wants/getty@{tty}.service",
             "/usr/lib/systemd/system/getty@.service")
    write(root, "etc/skel/.bash_profile",
          '# ISO-only autologin; distribution defaults are in a separate payload.\n'
          'case "$(tty)" in\n'
          '  /dev/tty1) exec /usr/bin/seq-installer-session ;;\n'
          '  /dev/tty2) /usr/bin/seq-installer-help ;;\n'
          'esac\n')
    link(root, "etc/systemd/system/default.target", "/usr/lib/systemd/system/graphical.target")
    link(root, "etc/systemd/system/systemd-firstboot.service", "/dev/null")
    for unit in ("NetworkManager", "systemd-timesyncd", "pacman-init", "qemu-guest-agent"):
        target = "../pacman-init.service" if unit == "pacman-init" else "/usr/lib/systemd/system/" + unit + ".service"
        link(root, "etc/systemd/system/multi-user.target.wants/" + unit + ".service", target)
    write(profile, "efiboot/loader/loader.conf", "default 01-seqlinux.conf\ntimeout 3\neditor no\n")
    write(profile, "efiboot/loader/entries/01-seqlinux.conf",
          "title SeqLinux Installer\nlinux /%INSTALL_DIR%/boot/%ARCH%/vmlinuz-linux\n"
          "initrd /%INSTALL_DIR%/boot/%ARCH%/initramfs-linux.img\n"
          # Keep the source mounted: disk protection must identify its backing device.
          "options archisobasedir=%INSTALL_DIR% archisosearchuuid=%ARCHISO_UUID% seq.installer=install copytoram=n\n")
    ui = root / "usr/share/seq-installer"
    allowed = ("Main.qml", "VmMain.qml", "components", "pages", "models", "services", "theme", "assets", "data", "engine", "network")
    ignore = shutil.ignore_patterns("__pycache__", "*.pyc")
    for name in allowed:
        source = REPO / "seq-installer" / name
        if source.is_dir():
            shutil.copytree(source, ui / name, ignore=ignore)
        else:
            copy(ui, name, source)
    # Public, signed distribution archives only; never include host/home caches.
    bundled = ui / "package-cache"
    bundled.mkdir()
    for archive in cache.iterdir():
        if archive.name.endswith((".pkg.tar.zst", ".pkg.tar.zst.sig")):
            if archive.is_symlink() or not archive.is_file():
                raise ValueError("Unexpected file type in the private build cache")
            shutil.copyfile(archive, bundled / archive.name)
    payload = root / "usr/share/seqlinux/installer-defaults"
    stage_branding(root, payload)
    shutil.copytree(REPO / "distribution/minimal", payload / "minimal-skel")
    (payload / "minimal-skel/.local/bin/seq-hyprland-wallpaper").chmod(0o755)
    skel = payload / "skel"
    for folder in ("seqlinux", "seq-lock"):
        shutil.copytree(REPO / folder, skel / ".config/quickshell" / folder, ignore=ignore)
    for name in ("seqshell-session", "seqshell-session-guard", "seq-lock", "seq-render"):
        copy(skel, ".local/bin/" + name, REPO / "integration/bin" / name, True)
    copy(skel, ".local/share/seqlinux/render-probe/shell.qml", REPO / "integration/render-probe/shell.qml")
    for name in ("config.jsonc", "style.css"):
        copy(skel, ".local/share/seqlinux/fallback-waybar/" + name, REPO / "integration/fallback-waybar" / name)
    for name in ("seqshell.service", "seqshell-fallback.service"):
        copy(skel, ".config/systemd/user/" + name, REPO / "integration/systemd/user" / name)
    copy(skel, ".config/hypr/hypridle.conf", REPO / "integration/hypr/hypridle.conf")
    copy(skel, ".config/swaync/config.json", REPO / "integration/swaync/config.json")
    write(skel, ".config/swaync/style.css",
          "/* SeqShell generates the notification theme after its IPC becomes ready. */\n")
    copy(skel, ".config/hypr/hyprland.lua", REPO / "distribution/defaults/hyprland.lua")
    for name in ("appearance.lua", "keybinds.lua", "startup.lua"):
        copy(skel, ".config/hypr/seqlinux/" + name, REPO / "distribution/defaults" / name)
    copy(skel, ".config/hypr/seqlinux/super-key.lua", REPO / "integration/hypr/seqlinux/super-key.lua")
    write(skel, ".config/hypr/seqlinux/keyboard.lua", 'hl.config({input={kb_layout="us",kb_options="grp:win_space_toggle"}})\n')
    for name in ("seq-screenshot-area", "seq-screenshot-full"):
        copy(skel, ".local/bin/" + name, REPO / "distribution/defaults/seq-screenshot", True)
    repository_config = json.loads((REPO / "distribution/repository/config.json").read_text())
    snapshot = repository_release or REPO / "outputs" / repository_config["snapshot"]
    stage_repository(root, payload, snapshot)
    if legacy_release is not None:
        legacy_driver.stage(root, profile, legacy_release)

    # Removed home copies no longer need ArchISO permission overrides.
    definition = (profile / "profiledef.sh").read_text().splitlines()
    write(profile, "profiledef.sh", "\n".join(line for line in definition
          if not line.strip().startswith('["/') or
          (root / line.split('"')[1].lstrip('/')).exists()) + "\n")
    # Reject accidental developer paths/secrets before a root builder consumes it.
    for entry in root.rglob("*"):
        if entry.is_file() and entry.suffix in (".qml", ".py", ".lua", ".conf", ".service", ".json"):
            if "/home/SeqLinux" in entry.read_text():
                raise ValueError("Username-specific path in distribution payload: " + str(entry))
    write(destination, "build-plan.json", json.dumps({"profile": "profile", "mode": "x86-64 UEFI hardware and virtual machines",
          "engine": "archinstall 4.5-1", "source": "allowlisted repository files, not host filesystem clone",
          "repository": repository_config, "repositorySnapshot": snapshot.name,
          "components": "signed pacman-owned packages, no per-user QML copies"}, indent=2) + "\n")
    return profile


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--cache", type=Path, help="Reuse a private cache inside the project's work directory")
    parser.add_argument("--repository-release", type=Path,
                        help="Signed public release snapshot; defaults to the pinned release in outputs/")
    parser.add_argument("--legacy-nvidia-release", type=Path,
                        help="Use the reviewed signed NVIDIA 580xx snapshot for a GeForce 940MX development ISO")
    args = parser.parse_args()
    print(prepare(args.destination.resolve(), args.binary.resolve(), args.cache, args.repository_release,
                  args.legacy_nvidia_release))
