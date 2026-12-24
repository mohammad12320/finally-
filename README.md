# أنجز لي — مشروع Flutter

هذا المستودع يحتوي على مصدر تطبيق «أنجز لي» المبني باستخدام Flutter، مع Firebase وCloud Functions وقواعد Firestore وStorage.

> **مهم:** هذه الحزمة ليست جاهزة لإنتاج APK مباشرة. يلزم ربط مشروع Firebase وإنشاء `lib/firebase_options.dart`، وإنشاء/تهيئة ملفات المنصات الأصلية (`android/` و`ios/`) قبل تشغيل البناء. لا توجد مفاتيح Firebase أو ملفات توقيع سرية ضمن هذه الحزمة.

> للإعداد الكامل لـ Android والتوقيع وApp Check راجع `docs/ANDROID_RELEASE_SETUP.md`.

## 1) إعداد المشروع محلياً قبل البناء

1. ثبّت Flutter وFirebase CLI على جهاز تطوير.
2. اربط المشروع بمشروع Firebase الصحيح وسجّل الدخول:
   ```bash
   firebase login
   dart pub global activate flutterfire_cli
   flutter create --platforms=android,ios .
   flutterfire configure
   ```
3. تأكد من إنشاء `lib/firebase_options.dart`، وراجع ملفات Android وiOS التي أنشأتها الأدوات.
4. نفّذ:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   ```
5. ارفع ملفات الإعدادات المطلوبة إلى المستودع. لا ترفع كلمات المرور أو مفاتيح خاصة أو ملفات أسرار غير مخصصة للنشر.

## 2) ملفات إعداد المشروع والمنصات

- **إعداد Firebase المُولّد (`lib/firebase_options.dart`):** يجب توليده محلياً بواسطة `flutterfire configure` بعد ربط مشروع Firebase الخاص بك.
- **ملفات المنصات الأصلية (`android/` و`ios/`):** راجع واضبط `AndroidManifest.xml` (أذونات الموقع، ومفتاح Google Maps API، وإعدادات App Check وGoogle Sign-In)، و`Info.plist` (`NSLocationWhenInUseUsageDescription`)، وتوقيع إصدار Android (`key.properties` وملف keystore).
- لا تضع مفاتيح التوقيع أو كلمات المرور في Git. استخدم GitHub Actions Secrets أو وسيلة آمنة مماثلة، واضبط Gradle لقراءة بيانات التوقيع من بيئة البناء.
- لا تستخدم مفاتيح تجريبية أو إعدادات Debug في إصدار المتجر.

## 3) مسارات الإدارة والإشراف

- **واجهة التحقق الإداري:** تحمي قواعد الأمان الحقل `verified` في `providers/{uid}`، وتقيّد قراءة `reports` بالمسؤولين. لذلك يجب إما تحديث `verified: true` يدوياً من Firebase Console بعد مراجعة المستندات، أو بناء شاشة/أداة إدارية صغيرة لمراجعة الهويات والبلاغات. لا تمنح صلاحية Admin من تطبيق العميل.
- **تحديد معدل البلاغات ومكافحة الإساءة:** تسمح القواعد للمستخدمين المسجلين بإنشاء البلاغات وإرسال الرسائل (حتى 1,000 حرف). أضف حماية من الرسائل المزعجة وتحديد المعدل في Cloud Functions أو عبر طبقة خادمية موثوقة عندما يزداد الاستخدام.

## 4) جاهزية المتجر والمتطلبات القانونية

- أنشئ صفحات عامة لسياسة الخصوصية وحذف الحساب، واستضفها على روابط عامة، واربطها داخل التطبيق وملف المتجر.
- جهّز لقطات الشاشة، وأيقونة التطبيق، والصورة الترويجية (Feature Graphic)، وأكمل نموذج Data Safety بما يطابق استخدام Firestore وStorage وFCM فعلياً.
- اختبر حذف الحساب وتدفق البيانات قبل النشر، وتأكد أن صفحة حذف الحساب تشرح ما الذي يُحذف وما قد يلزم الاحتفاظ به قانونياً.

## 5) حالات طرفية برمجية ينبغي مراجعتها

- **إعادة المحاولة بعد الإلغاء/انتهاء الصلاحية:** في `lib/features/requests/my_requests_tab.dart`، بعد وصول الطلب إلى `cancelled` أو `declined` أو `expired`، أضف زرّاً مباشراً مثل «اطلب مجدداً» أو «ابحث عن مزوّد آخر» ليتمكن المستخدم من استكمال العملية.
- **إعادة المصادقة قبل حذف الحساب:** في `lib/features/profile/profile_tab.dart`، يعالج الكود حالياً خطأ Firebase عند طلب `currentUser?.delete()` لمصادقة حديثة. حسّن التجربة بإظهار تدفق تسجيل دخول سريع/إعادة مصادقة ثم إعادة محاولة الحذف.

## 6) بناء APK عبر GitHub Actions

بعد إكمال إعداد Firebase والمنصات الأصلية وإضافة الملفات اللازمة إلى المستودع:

1. افتح تبويب **Actions** في GitHub.
2. اختر **Build Android APK**.
3. اضغط **Run workflow**.
4. إذا نجح البناء، افتح التشغيل المكتمل ونزّل Artifact باسم `anjezli-apk`.

الـ workflow يتحقق أولاً من وجود `lib/firebase_options.dart` ومجلد `android/`. إذا كان أحدهما مفقوداً فسيتوقف برسالة واضحة بدلاً من إنتاج APK غير صالح.

## 7) ملاحظات تشغيل Firebase

- راجع `firestore.rules` و`storage.rules` قبل النشر، وانشرها على مشروع Firebase الصحيح فقط.
- راجع `firestore.indexes.json` وانشر الفهارس المطلوبة.
- وظائف الخادم موجودة في `functions/` وتحتاج تثبيت الحزم وبناء TypeScript ونشرها من مشروع Firebase المرتبط.
- لا تعتبر وجود ملفات القواعد أو Cloud Functions داخل المستودع دليلاً على أنها نُشرت فعلياً على Firebase.

---

# English implementation notes (provided requirements)

### 1. Project & Platform Setup Files

- **Generated Firebase Config (`lib/firebase_options.dart`):** Must be generated locally via `flutterfire configure` after linking your Firebase project.
- **Native Platform Files (`android/` & `ios/`):** `AndroidManifest.xml` (location permissions, Google Maps API key, App Check/Google Sign-In config), `Info.plist` (`NSLocationWhenInUseUsageDescription`), and release signing (`key.properties` + keystore).

### 2. Administrative & Moderation Workflows

- **Admin Verification UI:** Security rules protect `verified` on `providers/{uid}` and restrict `reports` reads to admins, so you either update `verified: true` manually in Firestore Console or build a small admin screen/tool to review uploaded IDs and reports.
- **Report Rate-Limiting / Abuse Controls:** Rules allow signed-in users to create reports and send messages (up to 1,000 chars), so adding basic spam/rate protection in Cloud Functions is helpful once user traffic grows.

### 3. Store & Legal Readiness

- **Public Privacy & Account Deletion Pages:** Hosted URLs required by store listings and linked inside the app/profile.
- **Store Assets & Data Safety Form:** Screenshots, app icon/feature graphic, and Data Safety declarations matching your Firestore/Storage/FCM usage.

### 4. Minor Code Edge Cases to Watch

- **Post-Cancellation / Post-Expiry Retry:** In `my_requests_tab.dart`, once a request becomes `cancelled`, `declined`, or `expired`, adding a direct "Request again / Find another provider" button gives the user an immediate recovery path.
- **Re-authentication on Account Deletion:** `profile_tab.dart` catches Firebase re-auth errors when `currentUser?.delete()` requires a recent login—wiring a quick sign-in prompt makes account deletion smoother in production.


## Manual provider subscriptions (implemented backend foundation)

- Customers use the app for free. Providers require an active, verified subscription to receive new requests.
- The monthly plan is stored at `subscriptionPlans/monthly`; an Admin can change its JOD price using the `updateMonthlyPlan` callable function. Do not hardcode a price in the app.
- Providers submit a payment reference and proof URL through `submitSubscriptionPayment`. The payment remains `pending_review`.
- An Admin reviews it using `reviewSubscriptionPayment`; approval creates a 30-day subscription and activates the provider. Rejection records the review decision.
- `expireProviderSubscriptions` expires subscriptions daily and removes provider discoverability. Existing requests and provider history are retained.
- Admin callable operations require a document at `admins/{uid}`. Create this document only through a trusted, out-of-band owner process; never expose admin creation in the client app.

### ما تمّت إضافته في هذه النسخة

| البند | الملفات |
|---|---|
| شاشة الاشتراك والدفع في Flutter | `lib/features/subscription/subscription_screen.dart`, `lib/data/repositories/subscription_repository.dart` (ومدخلها «اشتراكي» في `profile_tab.dart`) |
| رفع الإيصالات بقواعد حماية | `storage.rules` (مسار `paymentProofs/{uid}/`: رفع للمالك فقط، صور فقط، أقل من 5MB، بلا تعديل أو حذف، قراءة للمالك والمدير) |
| لوحة الإدارة | `admin_web/` (مدفوعات، مزوّدون وتوثيق، سعر الخطة، سجل العمليات) |
| مراجعة الإيصالات | تبويب «المدفوعات» ← `reviewSubscriptionPayment` |
| المدير الأول | `scripts/bootstrap-admin.js` |
| اختبارات | `tests/rules.test.js`, `tests/functions.test.js` |

تغييرات مهمة على الـ backend:
- `submitSubscriptionPayment` يستقبل `proofPath` (مسار Storage) بدل رابط التنزيل، لأن رابط التنزيل يحمل توكناً يجعل الصورة قابلة للقراءة لأي شخص يملكه. يتحقق من أن الملف موجود وتحت مجلد المزوّد نفسه، ويمنع أكثر من إيصال معلّق.
- التجديد المبكر يضيف 30 يوماً فوق المدة المتبقية بدل إهدارها.
- الرفض يتطلب سبباً، وكل عملية إدارية تُسجَّل في `auditLogs`.
- دالة جديدة `setProviderVerified`، و`updateMonthlyPlan` يقبل العملة (JOD/AED) وتعليمات الدفع.
- بحث العملاء يعرض فقط المزوّدين `searchable == true` (أي ذوو الاشتراك الفعّال). المزوّدون المسجلون قبل هذه النسخة بلا حقل `searchable` سيختفون حتى يشتركوا.

### خطوات النشر (بالترتيب)

```bash
# 0) مرة واحدة
npm i -g firebase-tools && firebase login
firebase use <project-id>
firebase target:apply hosting admin <hosting-site-name>   # موقع Hosting مخصص للإدارة

# 1) الاختبارات على الـ Emulator (قبل أي نشر)
(cd functions && npm install && npm run build)
(cd tests && npm install)
firebase emulators:exec --only firestore,storage "npm --prefix tests run test:rules"
firebase emulators:exec --only auth,firestore,storage,functions "npm --prefix tests run test:functions"

# 2) النشر
firebase deploy --only firestore:rules,firestore:indexes,storage,functions

# 3) المدير الأول (من جهازك فقط، بعد إنشاء مستخدمه في Authentication)
(cd scripts && npm install)
gcloud auth application-default login
node scripts/bootstrap-admin.js --project <project-id> --email you@example.com

# 4) لوحة الإدارة: ضع إعدادات الويب في admin_web/firebase-config.js ثم
firebase deploy --only hosting:admin
```

ثم ادخل اللوحة ← «الخطة والسعر» وحدّد السعر وتعليمات الدفع وفعّل الخطة. الخطة تُنشأ غير مفعّلة عمداً.

ملاحظات:
- قاعدة Storage للمدير تستخدم `firestore.exists`، وهذا يتطلب منح دور «Firebase Rules Firestore Service Agent» لحساب خدمة Storage Rules إن ظهر خطأ صلاحيات (يوجد نفس الاعتماد في قاعدة `verification/`).
- لم يُضَف App Check على الدوال بعد. فعّله قبل الإطلاق.
- سياسة الاسترداد والنزاعات وتسوية المدفوعات، ومراجعة سياسة مدفوعات Google Play/App Store، ما زالت قراراً تجارياً وقانونياً وليست كوداً.


## توثيق الصيانة والتسليم
- `docs/IMPLEMENTATION_STATUS.md`: القرارات، التعديلات، ومتطلبات الإعداد الخارجي.
- `docs/HANDOVER_CHECKLIST.md`: قائمة تسليم المشروع لمطور جديد.
- `CHANGELOG.md`: سجل التعديلات حسب الإصدار.

## الدفعة الثانية: الحسابات والموقع والموافقات
- Google هو مسار الدخول الأساسي، والهاتف بديل.
- من صفحة الحساب يمكن ربط Google أو الهاتف بالحساب الحالي لتفادي UID إضافي عندما تكون بيانات الاعتماد غير مرتبطة مسبقاً.
- عند `credential-already-in-use` لا يتم دمج الحسابات تلقائياً؛ راجع `docs/IMPLEMENTATION_STATUS.md`.
- موقع العميل اختياري ويُطلب بإجراء واضح، ولا توجد إحداثيات مدينة افتراضية. عند عدم توفر موقع لا يتم تنفيذ بحث جغرافي بموقع تخميني.
- موافقة الشروط وإصدارها وتاريخها تحفظ بعد نجاح تسجيل الدخول.
