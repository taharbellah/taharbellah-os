#!/usr/bin/env bash
set -euo pipefail

BASE="/home/antigravity/taharbellah-os"
KERNEL="$BASE/out/bzImage-taharbellah"
INITRD="$BASE/out/initramfs-taharbellah.cpio.gz"
MODE="${1:---console}"

if [ "$MODE" = "--selftest" ]; then
    exec qemu-system-x86_64 \
        -kernel "$KERNEL" \
        -initrd "$INITRD" \
        -m 512M \
        -smp 2 \
        -nographic \
        -no-reboot \
        -append "console=ttyS0 quiet taharbellah.selftest=1"
elif [ "$MODE" = "--gui" ]; then
    exec qemu-system-x86_64 \
        -kernel "$KERNEL" \
        -initrd "$INITRD" \
        -m 2048M \
        -smp 2 \
        -vga virtio \
        -display gtk \
        -append "console=tty0"
else
    exec qemu-system-x86_64 \
        -kernel "$KERNEL" \
        -initrd "$INITRD" \
        -m 1024M \
        -smp 2 \
        -nographic \
        -append "console=ttyS0"
fi
