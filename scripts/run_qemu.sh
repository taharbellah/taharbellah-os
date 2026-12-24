#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
KERNEL="${KERNEL:-$BASE_DIR/out/bzImage-taharbellah}"
INITRD="${INITRD:-$BASE_DIR/out/initramfs-taharbellah.cpio.gz}"
MODE="${1:---console}"
QEMU_RAM_CONSOLE="${QEMU_RAM_CONSOLE:-1024M}"
QEMU_RAM_GUI="${QEMU_RAM_GUI:-2048M}"
QEMU_CPUS="${QEMU_CPUS:-2}"

for cmd in qemu-system-x86_64; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: Required command not found: $cmd" >&2
        exit 1
    }
done

for artifact in "$KERNEL" "$INITRD"; do
    [[ -s "$artifact" ]] || {
        echo "ERROR: Required boot artifact is missing or empty: $artifact" >&2
        echo "Build the kernel and initramfs before launching QEMU." >&2
        exit 1
    }
done

case "$MODE" in
    --selftest)
        exec qemu-system-x86_64 \
            -kernel "$KERNEL" \
            -initrd "$INITRD" \
            -m "$QEMU_RAM_CONSOLE" \
            -smp "$QEMU_CPUS" \
            -nographic \
            -no-reboot \
            -append "console=ttyS0 quiet taharbellah.selftest=1"
        ;;
    --gui)
        exec qemu-system-x86_64 \
            -kernel "$KERNEL" \
            -initrd "$INITRD" \
            -m "$QEMU_RAM_GUI" \
            -smp "$QEMU_CPUS" \
            -vga virtio \
            -display gtk \
            -append "console=tty0"
        ;;
    --console)
        exec qemu-system-x86_64 \
            -kernel "$KERNEL" \
            -initrd "$INITRD" \
            -m "$QEMU_RAM_CONSOLE" \
            -smp "$QEMU_CPUS" \
            -nographic \
            -append "console=ttyS0"
        ;;
    *)
        echo "Usage: $0 [--console|--selftest|--gui]" >&2
        echo "Override memory with QEMU_RAM_CONSOLE or QEMU_RAM_GUI." >&2
        exit 2
        ;;
esac
