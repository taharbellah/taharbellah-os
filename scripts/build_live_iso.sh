#!/usr/bin/env bash
set -euo pipefail

# TaharBellah OS 0.2 — Debian Minimal + Hardened Custom Kernel + macOS-style GNOME Live ISO Builder
#
# Usage (run as root on a Debian/Ubuntu Linux host):
#   sudo ./scripts/build_live_iso.sh [options]
#
# Options:
#   --release <trixie|bookworm>   Debian base release (default: trixie)
#   --rebuild-kernel              Merge configs/desktop-gpu.fragment & rebuild kernel/modules
#   --clean                       Remove previous build/iso workspace before building
#   --iso-name <filename>         Output ISO filename (default: taharbellah-os-0.2-amd64.iso)
#   --help                        Show this help message

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

KERNEL_SRC="$BASE_DIR/linux-6.18.70"
KERNEL_BUILD="$BASE_DIR/build/linux"
MODULES_STAGE="$BASE_DIR/build/modules"
KVER="6.18.70-taharbellah"
BUILD_JOBS="${BUILD_JOBS:-}"

ISO_WORK="$BASE_DIR/build/iso"
CHROOT_DIR="$ISO_WORK/chroot"
ISO_ROOT="$ISO_WORK/image"
OVERLAY_DIR="$BASE_DIR/assets/rootfs-overlay"
OUT_DIR="$BASE_DIR/out"

DEBIAN_RELEASE="trixie"
REBUILD_KERNEL=0
CLEAN_BUILD=0
ISO_NAME="taharbellah-os-0.2-amd64.iso"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --release)
            DEBIAN_RELEASE="$2"
            shift 2
            ;;
        --rebuild-kernel)
            REBUILD_KERNEL=1
            shift
            ;;
        --clean)
            CLEAN_BUILD=1
            shift
            ;;
        --iso-name)
            ISO_NAME="$2"
            shift 2
            ;;
        --help|-h)
            cat <<'USAGE'
TaharBellah OS 0.2 — Debian Minimal + Hardened Custom Kernel + macOS-style GNOME Live ISO Builder

Usage (run as root on a Debian/Ubuntu Linux host):
  sudo ./scripts/build_live_iso.sh [options]

Options:
  --release <trixie|bookworm>   Debian base release (default: trixie)
  --rebuild-kernel              Merge configs/desktop-gpu.fragment & rebuild kernel/modules
  --clean                       Remove previous build/iso workspace before building
  --iso-name <filename>         Output ISO filename (default: taharbellah-os-0.2-amd64.iso)
  --help                        Show this help message
USAGE
            exit 0
            ;;
        *)
            echo "ERROR: Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

if [[ "${EUID}" -ne 0 ]]; then
    echo "ERROR: This script must be run as root (needed for debootstrap, chroot, and mounts)." >&2
    echo "Run: sudo $0 $*" >&2
    exit 1
fi

cleanup() {
    set +e
    for mp in dev/pts dev proc sys run; do
        if mountpoint -q "$CHROOT_DIR/$mp" 2>/dev/null; then
            umount -lf "$CHROOT_DIR/$mp" 2>/dev/null || true
        fi
    done
}
trap cleanup EXIT

echo "==> [1/7] Checking host dependencies..."
HOST_DEPS=(debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools dosfstools rsync curl git bc bison flex libelf-dev libssl-dev dwarves kmod zstd)
MISSING=()
for pkg in "${HOST_DEPS[@]}"; do
    if ! dpkg -s "$pkg" >/dev/null 2>&1; then
        MISSING+=("$pkg")
    fi
done
if [[ ${#MISSING[@]} -gt 0 ]]; then
    echo "==> Installing missing host packages: ${MISSING[*]}"
    apt-get update -qq
    apt-get install -y -qq "${MISSING[@]}"
fi

# Keep compilation and SquashFS compression within the available memory budget.
if [[ -z "$BUILD_JOBS" ]]; then
    CPU_COUNT="$(nproc)"
    MEM_KB="$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)"
    MEM_JOBS=$((MEM_KB / 2097152))
    (( MEM_JOBS < 1 )) && MEM_JOBS=1
    BUILD_JOBS="$CPU_COUNT"
    (( BUILD_JOBS > MEM_JOBS )) && BUILD_JOBS="$MEM_JOBS"
fi
if ! [[ "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: BUILD_JOBS must be a positive integer." >&2
    exit 1
fi

if [[ "$CLEAN_BUILD" -eq 1 && -d "$ISO_WORK" ]]; then
    echo "==> Cleaning previous ISO workspace..."
    rm -rf -- "$ISO_WORK"
fi

if [[ "$REBUILD_KERNEL" -eq 1 ]]; then
    echo "==> [2/7] Merging desktop-gpu.fragment (GPU, audio, Wi-Fi 6/7, iwd crypto, systemd BPF) & rebuilding kernel..."
    if [[ ! -d "$KERNEL_SRC" ]]; then
        KERNEL_TAR="$BASE_DIR/linux-6.18.70.tar.xz"
        echo "==> Downloading Linux 6.18.70 LTS source from cdn.kernel.org..."
        curl -fSL --retry 3 -o "$KERNEL_TAR" "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.70.tar.xz"
        tar -xf "$KERNEL_TAR" -C "$BASE_DIR"
    fi
    mkdir -p "$KERNEL_BUILD" "$OUT_DIR"
    if [[ ! -f "$KERNEL_BUILD/.config" ]]; then
        cp "$BASE_DIR/configs/taharbellah_6.18.config" "$KERNEL_BUILD/.config"
    fi
    "$KERNEL_SRC/scripts/kconfig/merge_config.sh" -m -O "$KERNEL_BUILD" \
        "$KERNEL_BUILD/.config" "$BASE_DIR/configs/desktop-gpu.fragment"
    make -C "$KERNEL_SRC" O="$KERNEL_BUILD" olddefconfig
    make -C "$KERNEL_SRC" O="$KERNEL_BUILD" -j"$BUILD_JOBS" bzImage modules
    rm -rf "$MODULES_STAGE"
    make -C "$KERNEL_SRC" O="$KERNEL_BUILD" INSTALL_MOD_PATH="$MODULES_STAGE" modules_install
    cp "$KERNEL_BUILD/arch/x86/boot/bzImage" "$OUT_DIR/bzImage-taharbellah"
else
    echo "==> [2/7] Reusing existing TaharBellah kernel at $OUT_DIR/bzImage-taharbellah..."
    if [[ ! -f "$OUT_DIR/bzImage-taharbellah" || ! -d "$MODULES_STAGE/lib/modules/$KVER" ]]; then
        echo "ERROR: Prebuilt kernel or signed modules missing. Re-run with --rebuild-kernel." >&2
        exit 1
    fi
fi

mkdir -p "$CHROOT_DIR" "$ISO_ROOT/live" "$ISO_ROOT/boot/grub" "$OUT_DIR"

echo "==> [3/7] Bootstrapping Debian minimal ($DEBIAN_RELEASE, amd64)..."
if [[ ! -f "$CHROOT_DIR/etc/debian_version" ]]; then
    debootstrap --arch=amd64 --variant=minbase "$DEBIAN_RELEASE" "$CHROOT_DIR" http://deb.debian.org/debian
else
    echo "    (Existing chroot detected; reusing. Pass --clean for a fresh bootstrap.)"
fi

echo "==> [4/7] Injecting custom TaharBellah kernel, signed modules & overlay configs..."
install -m 644 "$OUT_DIR/bzImage-taharbellah" "$CHROOT_DIR/boot/vmlinuz-$KVER"
install -m 644 "$KERNEL_BUILD/.config" "$CHROOT_DIR/boot/config-$KVER" 2>/dev/null || \
    install -m 644 "$BASE_DIR/configs/taharbellah_6.18.config" "$CHROOT_DIR/boot/config-$KVER"

mkdir -p "$CHROOT_DIR/lib/modules"
rsync -a --delete --exclude='build' --exclude='source' \
    "$MODULES_STAGE/lib/modules/$KVER" "$CHROOT_DIR/lib/modules/"

rsync -a "$OVERLAY_DIR/" "$CHROOT_DIR/"
install -m 755 "$SCRIPT_DIR/chroot_provision.sh" "$CHROOT_DIR/tmp/chroot_provision.sh"

# Copy DNS config for chroot APT access (remove dangling symlink if systemd-resolved ran earlier)
rm -f "$CHROOT_DIR/etc/resolv.conf"
cp /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf"

mount --bind /dev "$CHROOT_DIR/dev"
mount --bind /dev/pts "$CHROOT_DIR/dev/pts"
mount -t proc proc "$CHROOT_DIR/proc"
mount -t sysfs sysfs "$CHROOT_DIR/sys"
mount -t tmpfs tmpfs "$CHROOT_DIR/run"

echo "==> [5/7] Provisioning GNOME Wayland + Dash to Dock + Blur my Shell + WhiteSur inside chroot..."
env SUDO_USER=root USER=root HOME=/root \
    chroot "$CHROOT_DIR" /tmp/chroot_provision.sh "$KVER" "$DEBIAN_RELEASE"
rm -f "$CHROOT_DIR/tmp/chroot_provision.sh"

# Copy generated live kernel & initramfs BEFORE unmounting/squashing
cp "$CHROOT_DIR/boot/vmlinuz-$KVER" "$ISO_ROOT/live/vmlinuz"
cp "$CHROOT_DIR/boot/initrd.img-$KVER" "$ISO_ROOT/live/initrd"

# Unmount virtual filesystems cleanly before creating SquashFS
cleanup

echo "==> [6/7] Compressing rootfs into filesystem.squashfs (zstd)..."
rm -f "$ISO_ROOT/live/filesystem.squashfs"
mksquashfs "$CHROOT_DIR" "$ISO_ROOT/live/filesystem.squashfs" \
    -comp zstd -Xcompression-level 6 -processors "$BUILD_JOBS" -b 1M \
    -e boot/vmlinuz-"$KVER" boot/initrd.img-"$KVER"

echo "==> [7/7] Generating hybrid UEFI + BIOS bootable ISO via grub-mkrescue..."
cat > "$ISO_ROOT/boot/grub/grub.cfg" <<'EOF'
set default="0"
set timeout=1

insmod all_video
insmod gfxterm
set gfxmode=auto
terminal_output gfxterm

menuentry "TaharBellah OS 0.2 — Live Desktop (Hardened GNOME Wayland)" {
    linux /live/vmlinuz boot=live components quiet splash live-media-timeout=10 lockdown=confidentiality
    initrd /live/initrd
}

menuentry "TaharBellah OS 0.2 — Safe Graphics Mode (nomodeset)" {
    linux /live/vmlinuz boot=live components nomodeset live-media-timeout=10 lockdown=confidentiality
    initrd /live/initrd
}

menuentry "TaharBellah OS 0.2 — Debug Serial Console" {
    linux /live/vmlinuz boot=live components console=tty0 console=ttyS0,115200n8
    initrd /live/initrd
}
EOF

OUT_ISO="$OUT_DIR/$ISO_NAME"
rm -f "$OUT_ISO" "$OUT_ISO.sha256"
grub-mkrescue -o "$OUT_ISO" "$ISO_ROOT" -- -volid "TAHARBELLAH_OS"

(cd "$OUT_DIR" && sha256sum "$ISO_NAME" > "$ISO_NAME.sha256")
echo ""
echo "=========================================================="
echo "  SUCCESS! TaharBellah OS Live ISO is ready:"
echo "    ISO      : $OUT_ISO"
echo "    Checksum : $OUT_ISO.sha256"
ls -lh "$OUT_ISO"
echo "=========================================================="
echo "Test in QEMU:"
echo "  qemu-system-x86_64 -m 4096 -smp 4 -vga virtio -display gtk -cdrom $OUT_ISO"
echo "  (Add -enable-kvm on a physical Linux host for near-native speed.)"
