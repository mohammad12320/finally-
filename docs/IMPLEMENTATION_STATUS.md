# أنجز لي — حالة التنفيذ والتسليم

آخر تحديث: 2026-12-06

## قرارات المنتج
- Google هو مسار الدخول الأساسي.
- Phone Authentication يبقى مسار دخول احتياطياً.
- لكل حساب Firebase UID ثابت.
- يمكن ربط Google أو الهاتف بالحساب الحالي من صفحة الحساب باستخدام Firebase `linkWithCredential`.
- إذا كانت بيانات الاعتماد مرتبطة مسبقاً بـ UID آخر، لا يتم دمج الحسابين تلقائياً؛ تظهر رسالة واضحة. يلزم إجراء دمج خادمي موثوق بعد إثبات ملكية الحسابين إذا أُريد نقل البيانات.
- موقع العميل اختياري، ولا يطلب التطبيق إذناً تلقائياً عند فتح الصفحة الرئيسية.
- موقع العميل المخزن في `users/{uid}` غير متاح إلا لصاحب الحساب وفق Firestore Rules.
- موقع مقدم الخدمة هو موقع تقديم الخدمة في `providers/{uid}` ويستخدم للبحث الجغرافي.

## تعديلات الدفعة الثانية
- `lib/features/auth/auth_screen.dart`: حفظ إصدار الشروط وتاريخ الموافقة بعد نجاح المصادقة، وتسجيل آخر دخول.
- `lib/features/profile/profile_tab.dart`: إضافة ربط رقم الهاتف بحساب Google الحالي، وربط Google بحساب الهاتف الحالي.
- `lib/features/home/home_tab.dart`: إزالة إحداثيات إربد الثابتة. يتم تحميل موقع سبق أن وافق المستخدم على حفظه، أو طلب GPS عند ضغطه على تحديث الموقع/اختيار خدمة. عند رفض الإذن لا ينفذ البحث بإحداثيات بديلة.
- لا تُخزّن إحداثيات العميل في سجل مقدم الخدمة. تظل في مستند المستخدم الخاص.
- `docs/HANDOVER_CHECKLIST.md` و`CHANGELOG.md` محدثان.

## قيود يجب معرفتها
- Phone sign-in من شاشة الدخول قد ينشئ حساباً مستقلاً إذا لم يكن المستخدم مسجلاً بحسابه السابق. بعد الدخول، يمكنه ربط Google من صفحة الحساب. وبالعكس، مستخدم Google يستطيع ربط الهاتف من صفحة الحساب.
- إذا كانت Google أو الهاتف مرتبطة مسبقاً بحساب آخر، يمنع Firebase الربط. لا يجوز دمج الحسابات على أساس البريد أو الهاتف فقط. يجب بناء عملية دمج خادمية بعد إثبات الدخول إلى الحسابين، مع ترحيل بيانات Firestore وStorage والطلبات والمدفوعات بشكل ذري/قابل للاستئناف.
- موافقة الشروط تحفظ بإصدار ثابت `1.0`. يجب تحديث هذا الإصدار عند تعديل الشروط وربط رابط الشروط وسياسة الخصوصية بواجهات عامة قبل الإطلاق.
- لا يوجد تحويل عنوان/مدينة مكتوبة إلى إحداثيات ضمن هذه الدفعة. إذا رفض العميل GPS، لا يعرض التطبيق نتائج مسافة خاطئة؛ يلزم إضافة اختيار موقع على الخريطة أو Geocoding كميزة مستقلة.
- أذونات Android/iOS وإعدادات Firebase وOAuth وApp Check الخارجية ما زالت تتطلب إعداداً في حسابات المالك.

## اختبارات غير منفذة
لم تتوفر بيئة Flutter/Android SDK أو Firebase حقيقي ضمن جلسة التعديل. يجب تنفيذ `flutter pub get`, `flutter analyze`, `flutter test` واختبارات Firebase Emulator ثم اختبار الأجهزة الفعلية قبل النشر.

## UI refresh (December 2026)
- Applied a Modern Minimal navy/teal Material 3 theme.
- Added light and dark themes that follow the operating-system appearance setting.
- Reworked the home screen to prioritize service categories, with search and explicit location status/action.
- Reworked provider list presentation without changing provider repository calls or request navigation.
- Updated navigation labels and iconography.
- Validation limitation: Flutter/Dart SDK was not available in the editing environment, so `flutter pub get`, `flutter analyze`, widget tests, and APK builds were not run. Run these in a configured Flutter environment before release.
