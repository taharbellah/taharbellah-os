# TaharBellah OS (الطاهر بالله)

نظام تشغيل Linux مخصّص وخفيف ومحصّن أمنياً بواجهة **GNOME (Wayland)** بطابع **macOS**، ودعم الوايفاي (`iwd` + عشوائية `MAC`) وجميع فئات التخزين والتشفير (`LUKS2/dm-crypt`).

## محتويات المشروع
- `configs/taharbellah_6.18.config`: إعدادات نواة **Linux 6.18.70 LTS** المخففة والمحصّنة (`LOCK_DOWN_KERNEL_FORCE_CONFIDENTIALITY`, `MODULE_SIG_FORCE`, `AppArmor`, `Landlock`, `Yama`, `Seccomp`, تعطيل `IO_URING` و`DEBUG_FS` و`DEVMEM`).
- `configs/desktop-gpu.fragment`: إضافات العتاد الحقيقي (كروت Intel/AMD/NVIDIA، الصوت PipeWire، تعريفات Wi-Fi 6/6E/7، متطلبات `iwd` WPA3، و`systemd` BPF).
- `scripts/configure_kernel.sh`: توليد وضبط ملف `.config` للنواة من الصفر.
- `scripts/build_initramfs.sh`: بناء نسخة **v0.1** المصغّرة (BusyBox + `taharbellah-audit`، بحجم إجمالي ~14MB).
- `scripts/run_qemu.sh`: تشغيل نسخة v0.1 واختبارها داخل QEMU.
- `scripts/build_live_iso.sh`: بناء صورة **Live ISO هجينة (UEFI + BIOS)** بقاعدة **Debian Minimal** + نواة TaharBellah + GNOME + `Dash to Dock` + `Blur my Shell` + `WhiteSur-Dark`.
- `scripts/chroot_provision.sh`: تجهيز النظام والحزم والثيمات داخل بيئة `chroot`.
- `assets/rootfs-overlay/`: إعدادات الأمان والخصوصية وجدار الحماية `nftables` ومظهر GNOME/macOS وخط `IBM Plex Sans Arabic`.
- `docs/GNOME_MACOS_DESKTOP_BLUEPRINT.md`: شرح تفصيلي للخيارات والمكونات.

## كيف تبني ملف الـ ISO وتجرّبه على جهازك (Linux / Ubuntu / Debian)

### 1. تنزيل المشروع
```bash
git clone https://github.com/taharbellah/taharbellah-os.git
cd taharbellah-os
```

### 2. بناء صورة الـ ISO
*(السكربت يحمّل نواة Linux 6.18.70 LTS تلقائياً إذا لم تكن موجودة، ثم يبني النواة ويجمع ملف ISO)*
```bash
sudo ./scripts/build_live_iso.sh --rebuild-kernel
```
ستجد الملف الجاهز هنا:
- `out/taharbellah-os-0.2-amd64.iso`
- `out/taharbellah-os-0.2-amd64.iso.sha256`

### 3. تجربة النظام بأمان (بدون المساس بنظامك الحالي)
**في QEMU:**
```bash
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -vga virtio -display gtk \
    -cdrom out/taharbellah-os-0.2-amd64.iso
```
**في VirtualBox:**
- أنشئ جهازاً جديداً: `Linux / Debian (64-bit)`، ذاكرة `4096 MB`، وأضف ملف `taharbellah-os-0.2-amd64.iso` في محرك الأقراص الضوئية.

**على فلاشة USB حقيقية:**
- احرق ملف `.iso` باستخدام **BalenaEtcher** أو **Ventoy** (أو **Rufus** على Windows) وأقلع من الفلاشة.

## تنبيه أمني
الجلسة الحيّة تستخدم دخولاً تلقائياً باسم `tahar` بدون كلمة مرور (`sudo` مفتوح داخل الجلسة الحيّة فقط للتجربة). عند التثبيت الدائم، احذف `/etc/sudoers.d/90-tahar-live` وعيّن كلمة مرور قوية وفعّل تشفير القرص `LUKS2`.
