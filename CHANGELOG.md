# سجل التغييرات

## 1.0.2 — 2026-12-08 — إصلاحات المراجعة الشاملة
- **حذف الحساب:** يطلب إعادة التحقق (Google أو رمز SMS) عند `requires-recent-login` ثم يكمل الحذف.
- **الحساب الموقوف:** شاشة واضحة بدل خطأ عام، مع بريد الدعم وزر خروج.
- **الإشعارات:** تظهر والتطبيق مفتوح (SnackBar مع زر «عرض»)؛ طلب الإذن بعد الدخول وإكمال الملف وليس عند أول فتح؛ حذف رمز الجهاز عند الخروج/الحذف حتى لا يستقبل إشعارات المستخدم السابق.
- **تسجيل الخروج:** يمسح اختيار حساب Google ليظهر اختيار الحساب في المرة التالية.
- **الموافقة على الشروط:** لا يُعاد كتابة تاريخ القبول عند كل دخول.
- **رسائل الخطأ:** إزالة النص الإنجليزي الخام من ربط الهاتف؛ التحقق من صيغة الرقم الدولية في الدخول.
- **Crashlytics:** تقارير الأعطال (معطّلة في وضع التطوير).
- **App Check:** فرضه في الدوال اختياري بمتغيّر `ENFORCE_APP_CHECK` حتى لا ينكسر شيء قبل إعداده.
- **البناء:** فشل `flutter analyze` (أخطاء) أو `flutter test` يوقف بناء الـ APK؛ بريد الدعم من متغيّر `SUPPORT_EMAIL`؛ حذف مفتاح الخرائط غير المستخدم؛ اختبارات جديدة.

## 1.0.1 — 2026-12-07 — إصلاحات شاملة بعد المراجعة
**أخطاء كانت تمنع العمل**
- قواعد Firestore: كانت قراءة رقم الهاتف المشترك والمحادثة تفشل دائماً لأن `resource` داخل المجموعات الفرعية هو المستند الفرعي لا الطلب. أصبحت القواعد تقرأ الطلب صراحةً.
- قواعد Firestore: إنشاء الطلب مع `shared/customerPhone` في batch واحد كان يُرفض (يلزم `getAfter`). تم الإصلاح مع اختبار.
- حفظ ملف المزوّد: إعادة الحفظ كانت تحاول تصفير التقييم و`verified` فتُرفض بعد أول تقييم. التعديل يحدّث الحقول المسموحة فقط.
- مزوّد جديد كان يستطيع كتابة `subscriptionStatus/searchable` عند الإنشاء لتجاوز الاشتراك. صار ممنوعاً.
- الـ APK القديم كان يحوي إعدادات Firebase نائبة وبلا صلاحيات الموقع: workflow جديد يولّد `firebase_options.dart` من `google-services.json` ويضيف الصلاحيات.

**الأمان**
- التحقق من حقول الطلب والرسائل والبلاغات (أطوال، قيم مسموحة، `createdAt` = وقت الخادم).
- البلاغات: لا تعديل من العميل، تُعالَج عبر function `resolveReport` مع سجل تدقيق.
- التقييم يُتحقق منه في الخادم (عدد صحيح 1–5).
- `onUserDeleted` يحذف كل طلبات المستخدم (وليس أول 200).
- `expireRequests` يرسل الإشعارات بعد الـ commit.

**لوحة الأدمن**
- تبويب نظرة عامة (عدّادات)، تبويب البلاغات، بحث وفلترة وترقيم للمزوّدين، استعادة كلمة المرور.

**الواجهة**
- رسائل أخطاء عربية مفهومة بدل النصوص الخام، شاشة خطأ عامة عربية، شاشة بدء مبسّطة.
- صفحتا شروط الاستخدام وسياسة الخصوصية (من شاشة الدخول وصفحة الحساب).
- أيقونة تطبيق جديدة، حذف الملف القديم `assets/index.html` والاعتماد غير المستخدم `google_maps_flutter`.

**البناء والنشر**
- workflows: بناء APK (مفتاح مؤقت عند غياب المفاتيح + Release)، توليد مفتاح دائم، نشر Firebase، إنشاء أول أدمن.
- `README_AR_START_HERE.md` دليل خطوة بخطوة.

## 2026-12-06
- اعتماد Google كوسيلة الدخول الأساسية مع إبقاء الهاتف بديلاً.
- تحسين معالجة أخطاء Firebase Phone Authentication.
- حفظ موقع العميل اختيارياً في ملفه الشخصي.
- فصل App Check Debug عن إعدادات Release.
- تحسين تحقق GitHub Actions من إعداد Firebase وإضافة أذونات الموقع ومفتاح الخرائط.
- إضافة مستندات حالة التنفيذ والتسليم والصيانة.

## 2026-12-06 — Phase 2
- Persist terms consent version and timestamp after successful authentication.
- Add bidirectional provider linking for Google and phone credentials on the account screen.
- Remove hard-coded Irbid coordinates from the home screen.
- Load a previously saved user location or request GPS only after an explicit user action.
- Keep customer coordinates in the private owner-only user document; do not use fallback coordinates when location is unavailable.

## UI refresh — Modern Minimal
- Introduced a navy/teal Material 3 visual system with light and dark themes; the app follows the device appearance setting (`ThemeMode.system`).
- Refreshed the home screen with a welcome header, location status/action, service search, and category-first service cards.
- Refreshed provider discovery with clearer availability, distance, rating, selection, and filter presentation.
- Updated bottom navigation labels/icons while preserving the existing customer/provider destinations.
- No Firestore collections, document fields, service IDs, repository queries, authentication flows, subscription logic, or payment functions were intentionally changed.

## 2026-12-07 — Production polish
- Location is now optional for browsing: tapping a category always opens the provider list. Without a location, providers are shown sorted by rating with no distance; with a location, radius search and distance sorting work as before.
- `ProviderItem.distanceKm` is now nullable; `ProviderRepository.nearby` accepts nullable coordinates.
- Fixed low text contrast on the home hero card in dark mode (fixed navy→teal gradient).
- Added Cairo font via `google_fonts` (downloads on first use; falls back to the system font offline).
- Replaced colloquial wording with standard Arabic; removed raw exception text from the location error message.

## 2026-12-07 — Android release tooling
- Added `scripts/setup_android.sh` + `scripts/patch_android.py` (creates/patches the Android project: permissions, label, Maps key placeholder, Google Services, minSdk 23, release signing from `key.properties`).
- Added `scripts/generate_release_keystore.sh` (local upload keystore, prints SHA-1/SHA-256).
- Rewrote `.github/workflows/build-apk.yml`: signed release APK + AAB, fails on missing secrets or debug-signed APK.
- Added `docs/ANDROID_RELEASE_SETUP.md`.

## Release readiness hardening — 2026-12-07
- Added server-side account ban/unban callable with admin checks, Firebase Auth disable/refresh-token revocation, provider search deactivation, and audit logging.
- Added account moderation tab to the admin web panel.
- Tightened Firestore/Storage access checks for banned accounts and added an Emulator rules regression test.
- Expanded account deletion cleanup to remove verification/payment proof files and redact payment reference/path fields while retaining a minimal financial ledger.
- Removed the fixed 10,000 customer-request cleanup ceiling.
- Added Arabic release readiness and production incident runbooks plus GitHub quality-check workflow.
- Validation remains pending in a configured Flutter/Firebase environment; see docs/RELEASE_READINESS_AR.md.

## 2026-12-07 — Premium palette refinement
- Refined the brand system to deep teal + mint with restrained violet for premium/featured accents.
- Matched the admin web palette and dark surfaces to the mobile app.
- Kept Firebase behavior and business workflows unchanged.

## 2026-12-07 — Admin pagination and product handover
- Paginated the admin accounts list in batches of 100 instead of a fixed first-200 result set.
- Added an Arabic product-improvements and release-validation plan that distinguishes implemented features from future work and external setup requirements.

## 2026-12-08
- Node 22 للدوال وGitHub Actions (وJava 21 لاختبارات القواعد).
- عنوان مطلوب وموقع اختياري مع الطلب، يظهران للفني بعد القبول فقط.
- إصلاح خطأ TypeScript في دالة audit.
