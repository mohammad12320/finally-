# إعداد Android للإصدار — خطوات المالك

الأوامر تُنفَّذ على جهازك (يلزم Flutter وJDK 17 وFirebase CLI). الخطوات التي تحتاج حساباتك مذكورة صراحةً كـ «في الكونسول».

## 1) إنشاء مشروع Android وGradle
```bash
bash scripts/setup_android.sh
```
ينشئ `android/` (إن لم يكن موجوداً) ثم يضيف: أذونات الإنترنت والموقع والإشعارات، اسم التطبيق «أنجز لي»، placeholder لمفتاح الخرائط، إضافة Google Services، `minSdk 23`، وتوقيع الإصدار من `android/key.properties`. أكّد أن `flutter pub get` ثم `flutter build apk --debug` يعملان، ثم ارفع مجلد `android/` إلى Git.

## 2) الربط بمشروع Firebase الحقيقي
```bash
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --android-package-name=com.anjezli.anjezli_app
```
يولّد `lib/firebase_options.dart` ويضع `android/app/google-services.json`. الملف الأخير مُستثنى من Git؛ لـ CI خزّنه كسر `GOOGLE_SERVICES_JSON_BASE64` (`base64 -w0 android/app/google-services.json`).

## 3) مفتاح توقيع الإصدار (Upload key)
```bash
bash scripts/generate_release_keystore.sh
```
يُنشأ المفتاح على جهازك فقط ويُكتب `android/key.properties` (مُستثنى من Git). **احتفظ بنسخة احتياطية من `android/app/upload-keystore.jks` وكلمة المرور في مدير كلمات مرور.** السكربت يطبع بصمتي SHA-1 وSHA-256.

أسرار GitHub المطلوبة: `ANDROID_KEYSTORE_BASE64`، `ANDROID_KEYSTORE_PASSWORD`، `ANDROID_KEY_ALIAS`، `ANDROID_KEY_PASSWORD`، `GOOGLE_SERVICES_JSON_BASE64`.
متغيّر GitHub (Settings → Secrets and variables → Actions → **Variables**) باسم `SUPPORT_EMAIL` يظهر كبريد الدعم داخل التطبيق.

## 4) Google Sign-In وبصمات SHA (في الكونسول)
Firebase Console ← Project settings ← Your apps ← Android، أضف بصمات SHA-1 وSHA-256 لكل مما يلي:
1. مفتاح الـ debug الثابت (`admin_web/ci/debug.keystore`) إن كنت تبني نسخاً تجريبية.
2. مفتاح الرفع (Upload key) من الخطوة 3.
3. **مفتاح توقيع التطبيق من Google Play** (Play Console ← Setup ← App signing) بعد أول رفع. بدونه يفشل تسجيل الدخول في النسخة المنزّلة من المتجر.

ثم فعّل Google في Authentication ← Sign-in method، ونزّل `google-services.json` جديداً بعد كل إضافة بصمة وحدّث السر.

## 5) App Check للإنتاج (في الكونسول)
الكود في `lib/main.dart` يستخدم Play Integrity في الإصدار وDebug provider في وضع التطوير.
1. Firebase Console ← App Check ← سجّل تطبيق Android بمزوّد **Play Integrity**، وفعّل Play Integrity API في Google Cloud.
2. اربط التطبيق بـ Play Console، وأضف بصمة SHA-256 لمفتاح توقيع Play.
3. أثناء التطوير سجّل رمز debug من سجل التشغيل (`AppCheck debug token`) في App Check ← Manage debug tokens.
4. **لا تفعّل Enforce على Firestore/Storage/Functions** قبل أن ترى في App Check ← Metrics أن الطلبات الموثّقة تقارب 100%. APK المنزّل يدوياً (خارج Google Play) لن يجتاز Play Integrity، فسيتوقف عن العمل عند التفعيل.

## 6) الأذونات والإشعارات
- الموقع: مُضاف في المانيفست، ويُطلب وقت التشغيل فقط عند ضغط المستخدم.
- الإشعارات: `POST_NOTIFICATIONS` مُضاف لأندرويد 13+، والتطبيق يطلبه عند البدء.
- أضف في Play Console روابط سياسة الخصوصية وحذف الحساب ونموذج Data Safety.

## 7) البناء
محلياً:
```bash
flutter pub get && flutter analyze && flutter test
flutter build apk --release        # للتجربة
flutter build appbundle --release  # لرفع Google Play
```
أو من GitHub Actions ← **Build Android Release** (يفشل إن غابت الأسرار أو كان الـ APK موقّعاً بمفتاح debug، ويرفع APK وAAB كـ Artifact).
