#!/usr/bin/env bash
set -euo pipefail

# Executed INSIDE the Debian chroot by scripts/build_live_iso.sh
export DEBIAN_FRONTEND=noninteractive

KVER="${1:-6.18.70-taharbellah}"
DEBIAN_RELEASE="${2:-trixie}"
LIVE_USER="${LIVE_USER:-tahar}"
LIVE_PASS="${TAHAR_LIVE_PASS:-}"

echo "==> [chroot] Configuring APT repositories ($DEBIAN_RELEASE + non-free-firmware)..."
cat > /etc/apt/sources.list <<EOF
deb http://deb.debian.org/debian ${DEBIAN_RELEASE} main contrib non-free-firmware
deb http://deb.debian.org/debian ${DEBIAN_RELEASE}-updates main contrib non-free-firmware
deb http://deb.debian.org/debian-security ${DEBIAN_RELEASE}-security main contrib non-free-firmware
EOF

apt-get update -qq

echo "==> [chroot] Configuring locale & timezone..."
apt-get install -y -qq locales tzdata
sed -i 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
sed -i 's/^# *\(ar_DZ.UTF-8 UTF-8\)/\1/' /etc/locale.gen || true
locale-gen
update-locale LANG=en_US.UTF-8

echo "==> [chroot] Installing base live-boot, systemd & security tooling..."
apt-get install -y -qq --no-install-recommends \
    systemd-sysv \
    live-boot \
    live-boot-initramfs-tools \
    initramfs-tools \
    udev \
    dbus-user-session \
    polkitd \
    sudo \
    ca-certificates \
    curl \
    git \
    unzip \
    sassc \
    libglib2.0-dev-bin \
    gettext \
    apparmor \
    apparmor-utils \
    apparmor-profiles \
    nftables \
    bubblewrap \
    flatpak \
    systemd-resolved \
    zram-tools \
    jq \
    extrepo \
    xdg-utils \
    plymouth \
    plymouth-themes

echo "==> [chroot] Installing ALL storage & encryption tools..."
apt-get install -y -qq --no-install-recommends \
    cryptsetup \
    lvm2 \
    btrfs-progs \
    xfsprogs \
    exfatprogs \
    ntfs-3g \
    dosfstools \
    parted \
    udisks2 \
    gvfs-backends

echo "==> [chroot] Installing Wi-Fi stack (NetworkManager + iwd) & firmware..."
apt-get install -y -qq --no-install-recommends \
    network-manager \
    network-manager-gnome \
    iwd \
    rfkill \
    firmware-linux-free \
    firmware-iwlwifi \
    firmware-realtek \
    firmware-atheros \
    firmware-brcm80211 \
    firmware-mediatek \
    firmware-amd-graphics \
    firmware-intel-graphics \
    firmware-nvidia-graphics \
    firmware-misc-nonfree

# Make NetworkManager use iwd explicitly; do not leave the backend implicit.
mkdir -p /etc/NetworkManager/conf.d
cat > /etc/NetworkManager/conf.d/wifi_backend.conf <<'EOF'
[device]
wifi.backend=iwd
EOF

# Enable compressed RAM swap for low-memory systems (2 GB target).
cat > /etc/default/zramswap <<'EOF'
ALGO=lz4
PERCENT=50
PRIORITY=100
EOF

# Ensure iwd manages Wi-Fi instead of wpa_supplicant
systemctl enable NetworkManager.service iwd.service nftables.service apparmor.service systemd-resolved.service zramswap.service
systemctl disable wpa_supplicant.service 2>/dev/null || true

echo "==> [chroot] Installing minimal GNOME Wayland desktop (no bloatware)..."
apt-get install -y -qq --no-install-recommends \
    gnome-shell \
    gnome-keyring \
    libpam-gnome-keyring \
    gdm3 \
    gnome-session \
    gnome-terminal \
    nautilus \
    gnome-control-center \
    gnome-text-editor \
    gnome-calculator \
    gnome-system-monitor \
    gnome-tweaks \
    gnome-software \
    gnome-software-plugin-flatpak \
    gnome-shell-extension-dashtodock \
    gnome-shell-extension-prefs \
    xdg-desktop-portal \
    xdg-desktop-portal-gnome \
    pipewire \
    wireplumber \
    pipewire-pulse \
    bluez \
    cups \
    cups-filters \
    ipp-usb \
    system-config-printer \
    printer-driver-gutenprint \
    mesa-vulkan-drivers \
    libgl1-mesa-dri \
    fonts-ibm-plex \
    fonts-noto-core \
    dconf-cli \
    adwaita-icon-theme \
    gtk2-engines-murrine

# Bluetooth and printing units are enabled only AFTER their packages are installed.
systemctl enable bluetooth.service cups.service

echo "==> [chroot] Installing LibreWolf browser and setting it as default..."
if extrepo enable librewolf && extrepo update librewolf && apt-get update -qq && \
   apt-get install -y -qq --no-install-recommends librewolf; then
    xdg-settings set default-web-browser librewolf.desktop || true
else
    echo "WARN: LibreWolf installation failed; leaving browser fallback in place." >&2
fi

echo "==> [chroot] Adding Proton Mail launcher (privacy-focused web app)..."
mkdir -p /usr/share/applications
cat > /usr/share/applications/proton-mail.desktop <<'EOF'
[Desktop Entry]
Name=Proton Mail
Comment=Private and encrypted email
Exec=xdg-open https://mail.proton.me
Icon=mail-unread
Terminal=false
Type=Application
Categories=Network;Email;
StartupNotify=true
EOF

echo "==> [chroot] Installing ArtCraft Launcher (official stable Linux x86_64 DEB)..."
ARTCRAFT_TMP="$(mktemp -d)"
ARTCRAFT_RELEASE_JSON="$ARTCRAFT_TMP/release.json"
if curl -fsSL --retry 3 https://api.github.com/repos/storytold/craft-launcher/releases/latest -o "$ARTCRAFT_RELEASE_JSON"; then
    ARTCRAFT_ASSET_URL="$(jq -r '.assets[] | select(.name | endswith("-linux-x86_64.deb")) | .browser_download_url' "$ARTCRAFT_RELEASE_JSON" | head -n1)"
    ARTCRAFT_ASSET_DIGEST="$(jq -r '.assets[] | select(.name | endswith("-linux-x86_64.deb")) | .digest' "$ARTCRAFT_RELEASE_JSON" | head -n1)"
    ARTCRAFT_DEB="$ARTCRAFT_TMP/artcraft-launcher.deb"
    if [[ -n "$ARTCRAFT_ASSET_URL" && "$ARTCRAFT_ASSET_DIGEST" == sha256:* ]] && \
       curl -fSL --retry 3 "$ARTCRAFT_ASSET_URL" -o "$ARTCRAFT_DEB" && \
       printf '%s  %s\n' "${ARTCRAFT_ASSET_DIGEST#sha256:}" "$ARTCRAFT_DEB" | sha256sum -c -; then
        apt-get install -y -qq "$ARTCRAFT_DEB" || \
            echo "WARN: ArtCraft Launcher package installation failed; continuing without it." >&2
    else
        echo "WARN: ArtCraft Launcher asset or SHA-256 digest unavailable/invalid; skipping installation." >&2
    fi
else
    echo "WARN: Could not query ArtCraft Launcher releases; continuing without it." >&2
fi
rm -rf "$ARTCRAFT_TMP"

ARTCRAFT_BIN="$(command -v artcraft-launcher || true)"
if [[ -n "$ARTCRAFT_BIN" ]] && ! find /usr/share/applications -maxdepth 1 -iname '*artcraft*launcher*.desktop' -print -quit | grep -q .; then
    cat > /usr/share/applications/artcraft-launcher.desktop <<EOF
[Desktop Entry]
Name=ArtCraft Launcher
Comment=Install and manage the Craft application suite
Exec=$ARTCRAFT_BIN
Icon=applications-graphics
Terminal=false
Type=Application
Categories=Graphics;Utility;
StartupNotify=true
EOF
fi

echo "==> [chroot] Configuring TaharBellah Plymouth boot branding..."
PLYMOUTH_THEME_DIR="/usr/share/plymouth/themes/taharbellah"
mkdir -p "$PLYMOUTH_THEME_DIR" /etc/plymouth
# Decode the compact PNG asset copied from assets/rootfs-overlay into the live rootfs.
if [ -f "$PLYMOUTH_THEME_DIR/tb-logo.png.base64" ]; then
    base64 -d "$PLYMOUTH_THEME_DIR/tb-logo.png.base64" > "$PLYMOUTH_THEME_DIR/tb-logo.png"
    rm -f "$PLYMOUTH_THEME_DIR/tb-logo.png.base64"
fi
if [ ! -s "$PLYMOUTH_THEME_DIR/tb-logo.png" ]; then
    echo "ERROR: TaharBellah TB boot logo is missing or invalid." >&2
    exit 1
fi
cat > "$PLYMOUTH_THEME_DIR/taharbellah.plymouth" <<'EOF'
[Plymouth Theme]
Name=TaharBellah OS
Description=TaharBellah OS — الطاهر بالله
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/taharbellah
ScriptFile=/usr/share/plymouth/themes/taharbellah/taharbellah.script
EOF
cat > "$PLYMOUTH_THEME_DIR/taharbellah.script" <<'EOF'
Window.SetBackgroundTopColor(0.015, 0.075, 0.14);
Window.SetBackgroundBottomColor(0.005, 0.025, 0.065);

# Center the official TB mark above the distribution name.
logo_image = Image("tb-logo.png");
logo_width = Window.GetWidth() * 0.30;
logo_height = logo_width * logo_image.GetHeight() / logo_image.GetWidth();
logo_image = logo_image.Scale(logo_width, logo_height);
logo_sprite = Sprite(logo_image);
logo_sprite.SetX(Window.GetWidth() / 2 - logo_image.GetWidth() / 2);
logo_sprite.SetY(Window.GetHeight() * 0.21 - logo_image.GetHeight() / 2);

title_image = Image.Text("TaharBellah OS", 0.10, 0.88, 0.96);
title_sprite = Sprite(title_image);
title_sprite.SetX(Window.GetWidth() / 2 - title_image.GetWidth() / 2);
title_sprite.SetY(Window.GetHeight() * 0.42 - title_image.GetHeight() / 2);

arabic_image = Image.Text("الطاهر بالله", 0.92, 0.96, 1.0);
arabic_sprite = Sprite(arabic_image);
arabic_sprite.SetX(Window.GetWidth() / 2 - arabic_image.GetWidth() / 2);
arabic_sprite.SetY(Window.GetHeight() * 0.52 - arabic_image.GetHeight() / 2);

subtitle_image = Image.Text("Linux • GNOME • Security", 0.60, 0.78, 0.86);
subtitle_sprite = Sprite(subtitle_image);
subtitle_sprite.SetX(Window.GetWidth() / 2 - subtitle_image.GetWidth() / 2);
subtitle_sprite.SetY(Window.GetHeight() * 0.62 - subtitle_image.GetHeight() / 2);
EOF
cat > /etc/plymouth/plymouthd.conf <<'EOF'
[Daemon]
Theme=taharbellah
ShowDelay=0
DeviceTimeout=8
EOF

# Try installing user-theme & Blur my Shell via apt; fallback cleanly if missing
apt-get install -y -qq --no-install-recommends gnome-shell-extension-user-theme || \
    apt-get install -y -qq --no-install-recommends gnome-shell-extensions || true

if ! apt-get install -y -qq --no-install-recommends gnome-shell-extension-blur-my-shell; then
    echo "==> [chroot] Installing Blur my Shell from upstream GitHub..."
    TMP_BMS="$(mktemp -d)"
    if git clone --depth 1 https://github.com/aunetx/blur-my-shell.git "$TMP_BMS/bms"; then
        make -C "$TMP_BMS/bms" build install PREFIX=/usr 2>/dev/null || \
        (mkdir -p /usr/share/gnome-shell/extensions/blur-my-shell@aunetx && \
         cp -a "$TMP_BMS/bms/src/"* /usr/share/gnome-shell/extensions/blur-my-shell@aunetx/)
    else
        echo "WARN: Could not install Blur my Shell automatically; install it later via Extension Manager." >&2
    fi
    rm -rf "$TMP_BMS"
fi

echo "==> [chroot] Installing WhiteSur macOS GTK theme & icon theme..."
mkdir -p /usr/share/themes /usr/share/icons
TMP_WS="$(mktemp -d)"
if git clone --depth 1 https://github.com/vinceliuice/WhiteSur-gtk-theme.git "$TMP_WS/gtk"; then
    env SUDO_USER=root USER=root HOME=/root \
        "$TMP_WS/gtk/install.sh" -d /usr/share/themes -t default -c Dark -N glassy --round || \
    env SUDO_USER=root USER=root HOME=/root \
        "$TMP_WS/gtk/install.sh" -d /usr/share/themes -c Dark || \
    echo "WARN: WhiteSur GTK theme install failed; continuing with default theme." >&2
else
    echo "WARN: Could not clone WhiteSur GTK theme; continuing with default theme." >&2
fi
if git clone --depth 1 https://github.com/vinceliuice/WhiteSur-icon-theme.git "$TMP_WS/icons"; then
    env SUDO_USER=root USER=root HOME=/root \
        "$TMP_WS/icons/install.sh" -d /usr/share/icons -b || \
    echo "WARN: WhiteSur icon theme install failed; continuing with default icons." >&2
else
    echo "WARN: Could not clone WhiteSur icon theme; continuing with default icons." >&2
fi
rm -rf "$TMP_WS"

echo "==> [chroot] Configuring GDM3 for Wayland + Live session autologin..."
mkdir -p /etc/gdm3
cat > /etc/gdm3/daemon.conf <<EOF
[daemon]
WaylandEnable=true
AutomaticLoginEnable=true
AutomaticLogin=${LIVE_USER}

[security]

[xdmcp]

[chooser]

[debug]
EOF

echo "==> [chroot] Creating live user '${LIVE_USER}'..."
if ! id -u "$LIVE_USER" >/dev/null 2>&1; then
    useradd -m -s /bin/bash -G sudo,netdev,audio,video,plugdev "$LIVE_USER"
fi
if [ -n "$LIVE_PASS" ]; then
    echo "${LIVE_USER}:${LIVE_PASS}" | chpasswd
else
    # Allow passwordless sudo only inside the ephemeral live session; lock password until set by user
    passwd -l "$LIVE_USER" >/dev/null 2>&1 || true
    echo "${LIVE_USER} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/90-${LIVE_USER}-live"
    chmod 440 "/etc/sudoers.d/90-${LIVE_USER}-live"
fi

echo "==> [chroot] Updating dconf database & Flatpak remote..."
dconf update
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true

echo "==> [chroot] Linking resolv.conf to systemd-resolved stub..."
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf

echo "==> [chroot] Configuring initramfs-tools for live-boot + storage + Wi-Fi..."
cat >> /etc/initramfs-tools/modules <<'EOF'
overlay
squashfs
loop
nvme
ahci
usb_storage
uas
mmc_block
dm_crypt
EOF

echo "==> [chroot] Running depmod & building initramfs for ${KVER}..."
depmod -a "$KVER"
update-initramfs -c -k "$KVER"

echo "==> [chroot] Cleaning APT caches & temporary files to minimize ISO size..."
# Do not run autoremove in the image chroot: it can remove packages needed by live hardware.
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

echo "==> [chroot] Provisioning complete!"
