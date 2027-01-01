# TaharBellah OS (الطاهر بالله)

![TaharBellah OS — desktop and features](docs/images/taharbellah-os-overview.svg)

نظام تشغيل Linux مخصّص وخفيف ومحصّن أمنياً بواجهة **GNOME (Wayland)** بطابع **macOS**، ودعم الوايفاي (`iwd` + عشوائية `MAC`) وجميع فئات التخزين والتشفير (`LUKS2/dm-crypt`).


## الهوية البصرية والميزات

- شاشة إقلاع Plymouth تحمل اسم **TaharBellah OS — الطاهر بالله**.
- خلفية GNOME افتراضية تحمل هوية **TaharBellah OS — الطاهر بالله**، مضمنة في صورة النظام وليست رابطاً خارجياً.
- تقليل انتظار قائمة GRUB إلى ثانية واحدة، وضبط مهلة اكتشاف وسيط Live، وتعطيل خدمات انتظار الشبكة التي لا يحتاجها بدء سطح المكتب.
- سطح مكتب **GNOME على Wayland** مع WhiteSur Dark وDash to Dock وBlur my Shell.
- نواة Linux 6.18.70 مهيأة للأمان والعتاد المكتبي، مع دعم Bluetooth وWi-Fi ومتطلبات iwd التشفيرية.
- حماية AppArmor وnftables وLockdown وLUKS2، مع zRAM للأجهزة محدودة الذاكرة.
- **ArtCraft Launcher** مثبت مسبقاً من أحدث إصدار Stable رسمي متوافق مع Debian x86_64؛ يتم التحقق من SHA-256 قبل تثبيته. تطبيقات Craft نفسها تبقى اختيارية وتُثبّت عند الحاجة.

> صورة التعريف توضيحية لواجهة النظام والميزات المستهدفة؛ لا تمثل لقطة شاشة ملتقطة من جلسة تشغيل فعلية. يلزم بناء ISO جديد واختباره للتحقق من جميع التغييرات.

## ArtCraft Launcher

المصدر الرسمي: https://github.com/storytold/craft-launcher  
الإصدارات الرسمية: https://github.com/storytold/craft-launcher/releases

يقوم البناء بجلب أحدث إصدار Stable من واجهة GitHub Releases، واختيار حزمة Debian ذات معمارية x86_64 والتحقق من بصمتها الرقمية قبل التثبيت. لا تُثبّت مجموعة Craft كاملة تلقائياً لتقليل استهلاك مساحة القرص.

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

## المتصفح والبريد والذكاء الاصطناعي

التصميم التقني التفصيلي: [بنية الذكاء الاصطناعي والخصوصية](docs/AI_PRIVACY_ARCHITECTURE.md).

### المتصفح والبحث
- المتصفح الافتراضي المقترح: **LibreWolf** من مستودعه الرسمي، مع تعيين DuckDuckGo محرك البحث الافتراضي.
- DuckDuckGo لا يصدر حالياً متصفح Linux رسمياً؛ لذلك لا نستخدم حزمة غير رسمية تحمل اسمه.
- Firefox ESR ليس جزءاً من الاختيار الافتراضي المقترح؛ LibreWolf مبني على Firefox لكنه يركز على الخصوصية ويعطّل القياس عن بُعد.

### البريد الإلكتروني
- الاختصار الافتراضي يفتح Proton Mail عبر الويب: https://mail.proton.me
- تطبيق Proton Mail Linux متاح في مرحلة Beta، ولا يُفرض على كل تثبيت قبل اختبار توافقه مع Debian Trixie.
- Proton Mail Bridge خيار اختياري للمشتركين في خطة مدفوعة، ويعمل مع Thunderbird؛ لا يُثبت تلقائياً.

### مساعد TaharBellah AI — التصميم المقترح
- واجهة واحدة من قائمة GNOME للوصول إلى المساعد، والبحث، وتلخيص المستندات، وشرح الأخطاء، والمساعدة في إعداد النظام.
- الاتصال السحابي عبر API بمفتاح يملكه المستخدم، مع حفظه في GNOME Keyring وعدم تضمينه في ISO أو GitHub.
- دعم مزودات متوافقة مع OpenAI API، مع خيار تشغيل نموذج محلي عبر Ollama/llama.cpp على الأجهزة الأقوى.
- على جهاز 4GB RAM ثنائي النواة: الوضع السحابي هو الافتراضي؛ لا تُحمّل نماذج محلية كبيرة ولا تشغّل خدمة AI ثقيلة تلقائياً.
- أي إجراء يمس ملفات النظام أو الشبكة أو الحزم يمر عبر طبقة صلاحيات محددة ويطلب موافقة المستخدم؛ لا وصول مفتوح إلى root ولا قراءة تلقائية لكل ملفات المستخدم.
- لا تُرسل ملفات أو بيانات خاصة إلى مزود خارجي إلا بعد اختيار المستخدم وموافقته.

> هذا القسم يصف خارطة التنفيذ. لم يُدمج مساعد النظام بعد، ولا ينبغي اعتبار التوزيعة متصلة بالذكاء الاصطناعي حتى تنفيذ طبقة المساعد واختبارها.

