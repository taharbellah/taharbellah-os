# TaharBellah OS 0.2 — بناء صورة Live ISO (Debian Minimal + GNOME بطابع macOS)

تم تجهيز سكربتات بناء صورة **ISO حيّة كاملة** تضم نواة **TaharBellah OS (`6.18.70-taharbellah`)** المحصّنة مع سطح مكتب **GNOME على Wayland** مهيأ بطابع **macOS** (`Dash to Dock` + `Blur my Shell` + `WhiteSur` + أزرار نوافذ على اليسار + خط `IBM Plex Sans Arabic`).

## 1. أمر البناء (على جهاز Linux بصلاحيات root)
> **ملاحظة:** نظراً لأن بيئة العمل الحالية تقيّد `sudo` على `apt-get` فقط دون `chroot`/`mount`، يجب تشغيل الأمر التالي على جهازك الحقيقي (Debian أو Ubuntu):

```bash
cd taharbellah-os
sudo ./scripts/build_live_iso.sh --rebuild-kernel
```

خيار `--rebuild-kernel` يقوم تلقائياً بدمج [desktop-gpu.fragment](file:///home/antigravity/taharbellah-os/configs/desktop-gpu.fragment) لإضافة:
- كروت الشاشة (`i915`, `xe`, `amdgpu`, `nouveau`)
- الصوت (`PipeWire` / `ALSA` / `HDA Intel`)
- تعريفات `Wi-Fi 6/6E/7` (`rtw89`, `ath10k`, `ath11k`, `mt7921e`) وEthernet
- متطلبات `iwd` (WPA2/WPA3/SAE: `CRYPTO_USER_API_AEAD`, `KEY_DH_OPERATIONS`)
- متطلبات `systemd` (`BPF_SYSCALL` + `CGROUP_BPF` مع بقاء `BPF_UNPRIV_DEFAULT_OFF=y` + `FANOTIFY`)

**خيارات إضافية للسكربت:**
- `--release bookworm` (الافتراضي `trixie` لأحدث GNOME)
- `--clean` (مسح بناء سابق والبدء من الصفر)
- `--iso-name <name.iso>` (تحديد اسم ملف ISO الناتج)

## 2. مكونات سطح المكتب والأمان داخل ISO
- **الواجهة:** GNOME minimal على **Wayland** (بدون تطبيقات غير ضرورية) + `Dash to Dock` (أسفل، شفاف، إخفاء ذكي) + `Blur my Shell` + ثيم وأيقونات `WhiteSur-Dark` + `button-layout='close,minimize,maximize:'`.
- **الوايفاي والخصوصية:** `NetworkManager` مع خلفية `iwd` + عشوائية عنوان `MAC` عند البحث والاتصال + `DNS-over-TLS` (Quad9) + تعطيل `LLMNR`/`mDNS` + جدار حماية `nftables` افتراضي (`policy drop`).
- **التخزين والتشفير:** جميع فئات التخزين (`NVMe`, `SATA/AHCI`, `SCSI`, `USB/UAS`, `MMC/SD`, `VirtIO`) + `btrfs`/`xfs`/`ext4`/`exfat`/`ntfs-3g` + `cryptsetup`/`LUKS2`.
- **الأمان والعزل:** `AppArmor` + `Landlock` + `Yama` + `Lockdown (confidentiality)` + `MODULE_SIG_FORCE` + `Flatpak` + `bubblewrap` + تعطيل تتبّع GNOME وخدمات الموقع.

## 3. تجربة صورة ISO في QEMU أو حرقها على USB
```bash
# اختبار في QEMU (مع KVM على Linux الحقيقي لسرعة عالية)
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -vga virtio -display gtk \
    -cdrom out/taharbellah-os-0.2-amd64.iso

# التحقق من سلامة الملف
sha256sum -c out/taharbellah-os-0.2-amd64.iso.sha256
```

## 4. تنبيه أمني بعد التجربة
- الجلسة الحيّة تستخدم دخولاً تلقائياً باسم المستخدم `tahar` بدون كلمة مرور (`sudo` بدون كلمة مرور داخل الجلسة الحيّة فقط لتسهيل التجربة). **عند التثبيت على القرص الدائم**، احذف `/etc/sudoers.d/90-tahar-live` وعيّن كلمة مرور قوية وفعّل تشفير القرص `LUKS2`.
