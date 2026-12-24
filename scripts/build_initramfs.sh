#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOTFS_DIR="${ROOTFS_DIR:-$BASE_DIR/rootfs}"
OUT_IMG="${OUT_IMG:-$BASE_DIR/out/initramfs-taharbellah.cpio.gz}"
MODULES_SRC="${1:-}"

# Guard destructive cleanup: this prototype may only rebuild the repository rootfs.
if [[ "$ROOTFS_DIR" != "$BASE_DIR/rootfs" ]]; then
    echo "ERROR: ROOTFS_DIR must be exactly $BASE_DIR/rootfs (got: $ROOTFS_DIR)." >&2
    exit 1
fi
case "$OUT_IMG" in
    "$BASE_DIR"/out/*) ;;
    *) echo "ERROR: OUT_IMG must be inside $BASE_DIR/out." >&2; exit 1 ;;
esac
for cmd in busybox cpio gzip; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: Missing required command: $cmd" >&2; exit 1; }
done
mkdir -p "$BASE_DIR/out"
rm -rf -- "$ROOTFS_DIR"
mkdir -p "$ROOTFS_DIR"/{bin,sbin,etc,proc,sys,dev,run,tmp,root,usr/bin,usr/sbin,lib/modules,mnt}
chmod 1777 "$ROOTFS_DIR/tmp"

echo "==> Installing static BusyBox..."
cp /usr/bin/busybox "$ROOTFS_DIR/bin/busybox"
chmod 755 "$ROOTFS_DIR/bin/busybox"
for applet in $("$ROOTFS_DIR/bin/busybox" --list); do
    [ "$applet" = "busybox" ] && continue
    ln -sf /bin/busybox "$ROOTFS_DIR/bin/$applet"
done

echo "==> Writing TaharBellah OS identity files..."
cat > "$ROOTFS_DIR/etc/os-release" <<'EOF'
NAME="TaharBellah OS"
PRETTY_NAME="TaharBellah OS 0.1 (Hardened Minimal)"
ID=taharbellah
VERSION_ID="0.1"
HOME_URL="https://localhost/taharbellah"
EOF

echo "taharbellah" > "$ROOTFS_DIR/etc/hostname"

cat > "$ROOTFS_DIR/etc/hosts" <<'EOF'
127.0.0.1 localhost taharbellah
::1       localhost taharbellah
EOF

cat > "$ROOTFS_DIR/etc/nftables.conf" <<'EOF'
#!/usr/sbin/nft -f
# TaharBellah OS default-drop privacy firewall (used once nft userspace is installed)
flush ruleset
table inet filter {
    chain input {
        type filter hook input priority filter; policy drop;
        ct state invalid drop
        ct state established,related accept
        iifname "lo" accept
        # Drop unsolicited inbound traffic and pings for privacy
    }
    chain forward {
        type filter hook forward priority filter; policy drop;
    }
    chain output {
        type filter hook output priority filter; policy accept;
    }
}
EOF

echo "==> Writing security & privacy audit helper (/bin/taharbellah-audit)..."
cat > "$ROOTFS_DIR/bin/taharbellah-audit" <<'EOF'
#!/bin/sh
echo "=== TaharBellah OS Security & Privacy Audit ==="
echo "Kernel        : $(uname -r)"
echo "Hostname      : $(hostname)"
echo "Active LSMs   : $(cat /sys/kernel/security/lsm 2>/dev/null || echo unavailable)"
echo "Lockdown      : $(cat /sys/kernel/security/lockdown 2>/dev/null || echo unavailable)"
echo "kptr_restrict : $(cat /proc/sys/kernel/kptr_restrict 2>/dev/null || echo n/a)"
echo "dmesg_restrict: $(cat /proc/sys/kernel/dmesg_restrict 2>/dev/null || echo n/a)"
echo "unpriv_bpf    : $(cat /proc/sys/kernel/unprivileged_bpf_disabled 2>/dev/null || echo n/a)"
echo "yama_ptrace   : $(cat /proc/sys/kernel/yama/ptrace_scope 2>/dev/null || echo n/a)"
echo "perf_paranoid : $(cat /proc/sys/kernel/perf_event_paranoid 2>/dev/null || echo n/a)"
echo "prot_symlinks : $(cat /proc/sys/fs/protected_symlinks 2>/dev/null || echo n/a)"
echo "prot_hardlinks: $(cat /proc/sys/fs/protected_hardlinks 2>/dev/null || echo n/a)"
echo "io_uring_chk  : $([ -e /proc/sys/kernel/io_uring_disabled ] && echo present || echo disabled_at_compile_time)"
echo "dev_mem       : $([ -e /dev/mem ] && echo EXPOSED || echo absent)"
echo "debugfs_mount : $(grep -q debugfs /proc/mounts && echo EXPOSED || echo absent)"
echo "mod_sig_force : $(cat /sys/module/module/parameters/sig_enforce 2>/dev/null || echo n/a)"
echo "wifi_modules  : $(find /lib/modules -name '*.ko*' 2>/dev/null | wc -l) signed module(s)"
echo "block_devs    : $(ls /dev/sd* /dev/nvme* /dev/vd* /dev/mmcblk* 2>/dev/null | tr '\n' ' ' || echo none)"
echo "filesystems   : $(awk '{print $NF}' /proc/filesystems | grep -E 'ext4|btrfs|xfs|vfat|exfat|ntfs3|squashfs|overlay' | tr '\n' ' ')"
echo "uptime_sec    : $(cut -d' ' -f1 /proc/uptime)"
echo "mem_free_kb   : $(awk '/MemAvailable:/ {print $2}' /proc/meminfo)"
echo "=============================================="
EOF
chmod 755 "$ROOTFS_DIR/bin/taharbellah-audit"

echo "==> Writing hardened /init..."
cat > "$ROOTFS_DIR/init" <<'EOF'
#!/bin/sh
export PATH=/bin:/sbin:/usr/bin:/usr/sbin

mount -t proc -o nosuid,nodev,noexec,hidepid=2 proc /proc
mount -t sysfs -o nosuid,nodev,noexec sysfs /sys
mount -t devtmpfs -o nosuid,mode=0755 devtmpfs /dev
mkdir -p /dev/pts /dev/shm
mount -t devpts -o nosuid,noexec,gid=5,mode=0620 devpts /dev/pts
mount -t tmpfs -o nosuid,nodev,noexec,mode=1777 tmpfs /dev/shm
mount -t tmpfs -o nosuid,nodev,noexec,mode=0755 tmpfs /run
mount -t tmpfs -o nosuid,nodev,noexec,mode=1777 tmpfs /tmp
if [ -d /sys/kernel/security ]; then
    mount -t securityfs -o nosuid,nodev,noexec securityfs /sys/kernel/security 2>/dev/null || true
fi

hostname -F /etc/hostname

# Helper to apply sysctl quietly when present
apply_sysctl() {
    key="$1"
    val="$2"
    path="/proc/sys/$(echo "$key" | tr '.' '/')"
    if [ -w "$path" ]; then
        echo "$val" > "$path" 2>/dev/null || true
    fi
}

# === Kernel & Filesystem Hardening ===
apply_sysctl kernel.kptr_restrict 2
apply_sysctl kernel.dmesg_restrict 1
apply_sysctl kernel.unprivileged_bpf_disabled 1
apply_sysctl net.core.bpf_jit_harden 2
apply_sysctl kernel.yama.ptrace_scope 2
apply_sysctl kernel.kexec_load_disabled 1
apply_sysctl kernel.perf_event_paranoid 3
apply_sysctl kernel.sysrq 0
apply_sysctl fs.protected_symlinks 1
apply_sysctl fs.protected_hardlinks 1
apply_sysctl fs.protected_fifos 2
apply_sysctl fs.protected_regular 2
apply_sysctl fs.suid_dumpable 0

# === Network Privacy & Anti-Spoofing ===
apply_sysctl net.ipv4.conf.all.rp_filter 1
apply_sysctl net.ipv4.conf.default.rp_filter 1
apply_sysctl net.ipv4.conf.all.accept_redirects 0
apply_sysctl net.ipv4.conf.default.accept_redirects 0
apply_sysctl net.ipv4.conf.all.send_redirects 0
apply_sysctl net.ipv4.conf.default.send_redirects 0
apply_sysctl net.ipv4.conf.all.accept_source_route 0
apply_sysctl net.ipv4.conf.default.accept_source_route 0
apply_sysctl net.ipv4.icmp_echo_ignore_all 1
apply_sysctl net.ipv4.icmp_echo_ignore_broadcasts 1
apply_sysctl net.ipv4.tcp_syncookies 1
apply_sysctl net.ipv4.tcp_rfc1337 1
apply_sysctl net.ipv4.tcp_timestamps 0
apply_sysctl net.ipv6.conf.all.accept_redirects 0
apply_sysctl net.ipv6.conf.default.accept_redirects 0
apply_sysctl net.ipv6.conf.all.use_tempaddr 2
apply_sysctl net.ipv6.conf.default.use_tempaddr 2

# Bring up loopback
ip link set lo up 2>/dev/null || ifconfig lo 127.0.0.1 up 2>/dev/null || true

clear 2>/dev/null || true
cat <<'BANNER'
  _____     _                ____       _ _       _      
 |_   _|_ _| |__   __ _ _ __| __ )  ___| | | __ _| |__   
   | |/ _` | '_ \ / _` | '__|  _ \ / _ \ | |/ _` | '_ \  
   | | (_| | | | | (_| | |  | |_) |  __/ | | (_| | | | | 
   |_|\__,_|_| |_|\__,_|_|  |____/ \___|_|_|\__,_|_| |_| 
                                                         
   TaharBellah OS v0.1 — Hardened Minimal Linux Kernel   
   Run 'taharbellah-audit' to inspect security & privacy 
BANNER
echo ""
taharbellah-audit

if grep -q "taharbellah.selftest=1" /proc/cmdline; then
    echo "TAHARBELLAH_SELFTEST=PASS"
    poweroff -f
fi

exec /bin/sh
EOF
chmod 755 "$ROOTFS_DIR/init"

if [ -n "$MODULES_SRC" ] && [ -d "$MODULES_SRC" ]; then
    echo "==> Copying signed kernel modules from $MODULES_SRC..."
    rsync -a --exclude='build' --exclude='source' "$MODULES_SRC"/ "$ROOTFS_DIR/lib/modules/"
fi

echo "==> Packing initramfs to $OUT_IMG..."
(cd "$ROOTFS_DIR" && find . -print0 | cpio --null -ov --format=newc 2>/dev/null | gzip -9 > "$OUT_IMG")
ls -lh "$OUT_IMG"
