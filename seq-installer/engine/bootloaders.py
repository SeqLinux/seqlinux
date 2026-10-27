"""Fixed target-only bootloader commands, separate from UI and partition planning."""


def finalize(root, selection, checked, log):
    if selection == "grub":
        # Upstream already installed the removable fallback. Register our own
        # labelled entry without deleting any firmware entry belonging elsewhere.
        checked(["/usr/bin/arch-chroot", str(root), "grub-install", "--target=x86_64-efi",
                 "--efi-directory=/boot", "--bootloader-id=SeqLinux", "--recheck"], log)
        checked(["/usr/bin/arch-chroot", str(root), "grub-mkconfig", "-o", "/boot/grub/grub.cfg"], log)
