# S7 PUBG SCRIM — بداية المشروع

هذه نسخة أولية (Prototype) من تطبيق اللاعبين باستخدام Flutter.

## الموجود حالياً
- واجهة داكنة بنفسجية.
- صفحات الرئيسية والبطولات والملف الشخصي.
- تبديل اللغة بين العربية والإنجليزية مع اتجاه RTL/LTR.
- بطاقة بطولة تجريبية وزر توضيحي.

## غير موصول بعد
- تسجيل الدخول والحسابات.
- قاعدة بيانات الإنترنت.
- تسجيل اللاعبين الفعلي في البطولات.
- لوحة تحكم الأدمن.
- AdMob والإعلانات.
- إصدار APK وWindows EXE.

## التشغيل
1. ثبّت Flutter SDK على كمبيوتر Windows.
2. فك ضغط المشروع.
3. افتح الطرفية داخل مجلد المشروع.
4. نفّذ:
   flutter pub get
   flutter run

## بناء Android APK
بعد إعداد Android SDK:
   flutter build apk --release

## بناء Windows EXE
على Windows بعد تفعيل Windows desktop في Flutter:
   flutter config --enable-windows-desktop
   flutter create --platforms=windows .
   flutter build windows --release

ملاحظة: نحتاج لاحقاً إعداد Firebase وربطه بالتطبيق ولوحة الأدمن. لا تنشر هذه النسخة على أنها جاهزة؛ بيانات البطولة حالياً تجريبية فقط.
