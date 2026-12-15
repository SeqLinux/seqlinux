#!/usr/bin/env bash
# Development installer for x86-64 UEFI computers and virtual machines.
iso_name="seqlinux-installer"
iso_label="SEQLINUX_INSTALL"
iso_publisher="SeqLinux Project"
iso_application="SeqLinux Installer"
iso_version="2026.12.15-stable-test"
install_dir="seq"
buildmodes=('iso')
bootmodes=('uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '12' '-b' '1M')
file_permissions=(
    ["/etc/shadow"]="0:0:400"
    ["/root"]="0:0:750"
    ["/root/customize_airootfs.sh"]="0:0:755"
    ["/usr/bin/seq-installer"]="0:0:755"
    ["/usr/bin/seq-installer-session"]="0:0:755"
    ["/usr/bin/seq-installer-terminal"]="0:0:755"
    ["/usr/bin/seq-installer-help"]="0:0:755"
    ["/usr/bin/seq-installer-diagnostics"]="0:0:755"
    ["/usr/bin/seq-installer-logs"]="0:0:755"
    ["/usr/libexec/seq-installer-log-reader"]="0:0:755"
    ["/usr/bin/seq-installer-recover"]="0:0:755"
    ["/usr/libexec/seq-installer-ui"]="0:0:755"
    ["/usr/libexec/seq-installer-worker"]="0:0:755"
    ["/usr/libexec/seq-installer-inspect"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/branding/system/usr/libexec/seq-brand-system"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/branding/system/usr/bin/neofetch"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/minimal-skel/.local/bin/seq-hyprland-wallpaper"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/skel/.local/bin/seq-lock"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/skel/.local/bin/seq-render"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/skel/.local/bin/seqshell-session"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/skel/.local/bin/seqshell-session-guard"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/skel/.local/bin/seq-screenshot-area"]="0:0:755"
    ["/usr/share/seqlinux/installer-defaults/skel/.local/bin/seq-screenshot-full"]="0:0:755"
)
