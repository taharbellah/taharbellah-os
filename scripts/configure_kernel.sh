#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
KERNEL_DIR="${1:-$BASE_DIR/linux-6.18.70}"
BUILD_DIR="${2:-$BASE_DIR/build/linux}"
CONFIG_OUT="${CONFIG_OUT:-$BASE_DIR/configs/taharbellah_6.18.config}"
SC="$KERNEL_DIR/scripts/config"

mkdir -p "$BUILD_DIR"

echo "==> Generating base x86_64_defconfig..."
make -C "$KERNEL_DIR" O="$BUILD_DIR" x86_64_defconfig

cfg() {
    "$SC" --file "$BUILD_DIR/.config" "$@"
}

echo "==> [1/6] Applying taharbellah OS identity & boot options..."
cfg --set-str LOCALVERSION "-taharbellah"
cfg --disable LOCALVERSION_AUTO
cfg --set-str DEFAULT_HOSTNAME "taharbellah"
cfg --enable EFI
cfg --enable EFI_STUB
cfg --enable EFIVAR_FS
cfg --enable BLK_DEV_INITRD
cfg --module ZSMALLOC
cfg --module ZRAM
cfg --disable HZ_100
cfg --enable HZ_250
cfg --disable HZ_300
cfg --disable HZ_1000
cfg --disable PM_DEBUG
cfg --disable PM_TRACE
cfg --disable SLUB_DEBUG
cfg --disable SCHEDSTATS
cfg --enable RD_GZIP
cfg --enable RD_ZSTD
cfg --enable DEVTMPFS
cfg --enable DEVTMPFS_MOUNT
cfg --enable TMPFS
cfg --enable TMPFS_POSIX_ACL
cfg --enable BINFMT_ELF
cfg --enable BINFMT_SCRIPT
cfg --enable SERIAL_8250
cfg --enable SERIAL_8250_CONSOLE
cfg --enable VIRTIO_PCI
cfg --enable VIRTIO_BLK
cfg --enable VIRTIO_SCSI
cfg --enable VIRTIO_NET
cfg --enable VIRTIO_CONSOLE
cfg --enable VIRTIO_BALLOON
cfg --enable VIRTIO_INPUT

echo "==> [2/6] Stripping unnecessary bloat & legacy attack surface..."
# Debug / dangerous kernel interfaces
cfg --enable EXPERT
cfg --disable DEBUG_FS
cfg --disable FTRACE
cfg --disable BLK_DEV_IO_TRACE
cfg --disable SECURITY_SELINUX
cfg --disable IWLWIFI_DEVICE_TRACING
cfg --disable KEXEC
cfg --disable KEXEC_FILE
cfg --disable HIBERNATION
cfg --disable MAGIC_SYSRQ
cfg --disable DEVMEM
cfg --disable IO_URING
cfg --disable USERFAULTFD
cfg --disable IA32_EMULATION
cfg --disable X86_VSYSCALL_EMULATION
cfg --enable LEGACY_VSYSCALL_NONE
cfg --disable COMPAT_BRK
cfg --disable LEGACY_PTYS
cfg --disable PROC_KCORE
cfg --disable KALLSYMS_ALL
# Legacy buses & unused protocols
cfg --disable PCMCIA
cfg --disable PCCARD
cfg --disable PARPORT
cfg --disable BLK_DEV_FD
cfg --disable GAMEPORT
cfg --disable HAMRADIO
cfg --disable INFINIBAND
cfg --disable ISDN
cfg --disable FDDI
cfg --disable CAN
cfg --disable ATM
cfg --disable NFC
cfg --enable BT
cfg --enable BT_BREDR
cfg --enable BT_LE
cfg --module BT_HCIBTUSB
cfg --module BT_HCIUART
cfg --disable SOUND
cfg --disable DRM_NOUVEAU
cfg --disable DRM_RADEON
cfg --disable DRM_AMDGPU
cfg --disable DRM_I915
cfg --disable DRM_XE
cfg --disable E1000
cfg --disable E1000E
cfg --disable IGB
cfg --disable SKY2
cfg --disable TIGON3
cfg --disable ATL1C
cfg --disable BNX2
cfg --disable 8139CP
cfg --disable 8139TOO
cfg --disable R8169
cfg --disable FORCEDETH
cfg --disable MACB
cfg --disable NET_VENDOR_AMD
cfg --disable NET_VENDOR_BROADCOM
cfg --disable NET_VENDOR_CHELSIO
cfg --disable NET_VENDOR_MARVELL
cfg --disable NET_VENDOR_MELLANOX
cfg --disable NET_VENDOR_MICREL
cfg --disable NET_VENDOR_MYRI
cfg --disable NET_VENDOR_NVIDIA
cfg --disable NET_VENDOR_OKI
cfg --disable NET_VENDOR_QLOGIC
cfg --disable NET_VENDOR_SUN
cfg --disable NET_VENDOR_TEHUTI
cfg --disable NET_VENDOR_TI
cfg --disable NET_VENDOR_VIA
cfg --disable NET_VENDOR_XILINX
cfg --disable AGP
cfg --disable STAGING
cfg --disable INFINIBAND
cfg --disable MEDIA_SUPPORT
cfg --disable YENTA
cfg --disable HOTPLUG_PCI_SHPC
cfg --disable NFS_FS
cfg --disable NFSD
cfg --disable CIFS
cfg --disable 9P_FS

echo "==> [3/6] Enabling KSPP hardening, memory safety & isolation..."
# Core hardening
cfg --enable SECURITY
cfg --enable HARDENED_USERCOPY
cfg --enable FORTIFY_SOURCE
cfg --enable STACKPROTECTOR
cfg --enable STACKPROTECTOR_STRONG
cfg --enable STRICT_KERNEL_RWX
cfg --enable STRICT_MODULE_RWX
cfg --enable VMAP_STACK
cfg --enable RANDOMIZE_BASE
cfg --enable RANDOMIZE_MEMORY
cfg --enable SLAB_FREELIST_HARDENED
cfg --enable SLAB_FREELIST_RANDOM
cfg --enable SHUFFLE_PAGE_ALLOCATOR
cfg --enable INIT_ON_ALLOC_DEFAULT_ON
cfg --enable INIT_ON_FREE_DEFAULT_ON
cfg --enable INIT_STACK_ALL_ZERO
cfg --enable ZERO_CALL_USED_REGS
cfg --enable STRICT_DEVMEM
cfg --enable IO_STRICT_DEVMEM
cfg --enable BPF_UNPRIV_DEFAULT_OFF
cfg --enable SECURITY_DMESG_RESTRICT
cfg --enable BUG_ON_DATA_CORRUPTION
cfg --enable LIST_HARDENED
cfg --enable SCHED_STACK_END_CHECK
# Module signing (only build-signed modules may load!)
cfg --enable MODULES
cfg --enable MODULE_UNLOAD
cfg --enable MODULE_SIG
cfg --enable MODULE_SIG_ALL
cfg --enable MODULE_SIG_FORCE
cfg --enable MODULE_SIG_SHA512
cfg --set-str MODULE_SIG_HASH "sha512"
# LSMs & Lockdown
cfg --enable SECURITY_LOCKDOWN_LSM
cfg --enable SECURITY_LOCKDOWN_LSM_EARLY
cfg --enable LOCK_DOWN_KERNEL_FORCE_CONFIDENTIALITY
cfg --enable SECURITY_YAMA
cfg --enable SECURITY_LANDLOCK
cfg --enable SECURITY_APPARMOR
cfg --set-str LSM "landlock,lockdown,yama,apparmor"
# Sandboxing & namespaces
cfg --enable SECCOMP
cfg --enable SECCOMP_FILTER
cfg --enable NAMESPACES
cfg --enable UTS_NS
cfg --enable TIME_NS
cfg --enable IPC_NS
cfg --enable USER_NS
cfg --enable PID_NS
cfg --enable NET_NS
cfg --enable CGROUPS
cfg --enable CGROUP_PIDS
cfg --enable MEMCG
cfg --enable CGROUP_CPUACCT
cfg --enable CGROUP_DEVICE
cfg --enable CGROUP_FREEZER
cfg --enable PROC_CHILDREN
cfg --enable SYNC_FILE

echo "==> [4/6] Enabling privacy firewall (nftables) & network hygiene..."
cfg --enable NET
cfg --enable INET
cfg --enable IPV6
cfg --enable SYN_COOKIES
cfg --enable NETFILTER
cfg --enable NETFILTER_ADVANCED
cfg --enable NF_CONNTRACK
cfg --enable NF_TABLES
cfg --enable NF_TABLES_INET
cfg --enable NF_TABLES_IPV4
cfg --enable NF_TABLES_IPV6
cfg --enable NFT_CT
cfg --enable NFT_COUNTER
cfg --enable NFT_LIMIT
cfg --enable NFT_LOG
cfg --enable NFT_REJECT
cfg --enable NFT_REJECT_INET
cfg --enable NFT_NAT
cfg --enable NFT_MASQ
cfg --enable NF_NAT
cfg --enable NF_NAT_IPV4
cfg --enable NF_NAT_IPV6
cfg --disable IP_NF_IPTABLES

echo "==> [5/6] Enabling ALL storage classes, encryption (LUKS/dm-crypt) & filesystems..."
# NVMe, SATA/AHCI, SCSI, USB Storage/UAS, MMC/SD, Loop, Device-Mapper
cfg --enable BLK_DEV
cfg --enable BLK_DEV_LOOP
cfg --enable BLK_DEV_NVME
cfg --enable NVME_CORE
cfg --enable ATA
cfg --enable SATA_AHCI
cfg --enable ATA_PIIX
cfg --enable SCSI
cfg --enable BLK_DEV_SD
cfg --enable BLK_DEV_SR
cfg --enable USB
cfg --enable USB_SUPPORT
cfg --enable USB_XHCI_HCD
cfg --enable USB_XHCI_PCI
cfg --enable USB_EHCI_HCD
cfg --enable USB_EHCI_PCI
cfg --enable USB_OHCI_HCD
cfg --enable USB_STORAGE
cfg --enable USB_UAS
cfg --enable MMC
cfg --enable MMC_BLOCK
cfg --enable MMC_SDHCI
cfg --enable MMC_SDHCI_PCI
# Device-Mapper & dm-crypt / LUKS encryption
cfg --enable MD
cfg --enable BLK_DEV_DM
cfg --enable DM_CRYPT
cfg --enable DM_INTEGRITY
cfg --enable DM_VERITY
cfg --enable CRYPTO
cfg --enable CRYPTO_AES
cfg --enable CRYPTO_XTS
cfg --enable CRYPTO_SHA256
cfg --enable CRYPTO_SHA512
cfg --enable CRYPTO_ESSIV
cfg --enable CRYPTO_USER_API_SKCIPHER
cfg --enable CRYPTO_DES
cfg --enable CRYPTO_USER_API_HASH
cfg --enable CRYPTO_GCM
cfg --enable CRYPTO_CCM
cfg --enable CRYPTO_CMAC
# Filesystems
cfg --enable EXT4_FS
cfg --enable EXT4_FS_POSIX_ACL
cfg --enable EXT4_FS_SECURITY
cfg --enable BTRFS_FS
cfg --enable BTRFS_FS_POSIX_ACL
cfg --enable XFS_FS
cfg --enable XFS_POSIX_ACL
cfg --enable FAT_FS
cfg --enable VFAT_FS
cfg --enable EXFAT_FS
cfg --enable NTFS3_FS
cfg --enable NTFS3_FS_POSIX_ACL
cfg --enable SQUASHFS
cfg --enable SQUASHFS_XZ
cfg --enable SQUASHFS_ZSTD
cfg --enable SQUASHFS_XATTR
cfg --enable OVERLAY_FS
cfg --enable ISO9660_FS
cfg --enable FUSE_FS
cfg --enable NLS_UTF8
cfg --enable NLS_CODEPAGE_437
cfg --enable NLS_ISO8859_1
cfg --enable NLS_ASCII
# Partition tables
cfg --enable PARTITION_ADVANCED
cfg --enable EFI_PARTITION
cfg --enable MSDOS_PARTITION

echo "==> [6/6] Enabling Wi-Fi stack, signed drivers & baseline DRM graphics..."
# Wi-Fi stack (nl80211 / cfg80211 / mac80211)
cfg --enable RFKILL
cfg --enable NETDEVICES
cfg --enable WLAN
cfg --enable CFG80211
cfg --enable MAC80211
# Common Wi-Fi drivers built as SIGNED kernel modules
cfg --enable WLAN_VENDOR_INTEL
cfg --module IWLWIFI
cfg --module IWLMVM
cfg --enable WLAN_VENDOR_REALTEK
cfg --module RTW88
cfg --module RTW88_PCI
cfg --module RTW88_8821CE
cfg --module RTW88_8822BE
cfg --module RTW88_8822CE
cfg --enable WLAN_VENDOR_ATH
cfg --module ATH9K
cfg --enable WLAN_VENDOR_MEDIATEK
cfg --module MT7601U
# Graphics (QEMU + UEFI framebuffer baseline for Wayland/GNOME)
cfg --enable DRM
cfg --enable DRM_KMS_HELPER
cfg --enable DRM_FBDEV_EMULATION
cfg --enable DRM_VIRTIO_GPU
cfg --enable DRM_SIMPLEDRM
cfg --enable DRM_BOCHS
cfg --enable FB
cfg --enable FB_EFI
cfg --enable FRAMEBUFFER_CONSOLE
cfg --enable HID
cfg --enable HID_GENERIC
cfg --enable USB_HID
cfg --enable INPUT_EVDEV

echo "==> Resolving dependencies with olddefconfig..."
make -C "$KERNEL_DIR" O="$BUILD_DIR" olddefconfig

echo "==> Saving final kernel config to configs/taharbellah_6.18.config..."
mkdir -p "$(dirname "$CONFIG_OUT")"
cp "$BUILD_DIR/.config" "$CONFIG_OUT"

echo "==> Done configuring taharbellah kernel!"
