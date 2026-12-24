# ابدأ من هنا — تشغيل أنجز لي على GitHub (بدون كمبيوتر)

كل شيء يُبنى على GitHub Actions. أنت تحتاج فقط: حساب GitHub + مشروع Firebase.

## 1) إعداد Firebase (مرة واحدة)
1. أنشئ مشروعاً في https://console.firebase.google.com
2. **Authentication → Sign-in method**: فعّل **Google** و **Phone** و **Email/Password** (الأخير لحساب الأدمن).
3. **Firestore Database**: أنشئ قاعدة بيانات (Production mode). **Storage**: فعّله.
4. **Project settings → Your apps → Add app → Android**
   - Package name بالضبط: `com.anjezli.anjezli_app`
   - بعد التسجيل نزّل **google-services.json**.
5. (للوحة الأدمن) أضف أيضاً **Web app** وانسخ إعدادها (firebaseConfig).
6. خطة **Blaze** مطلوبة لتشغيل Cloud Functions (الإشعارات والاشتراكات). لها حصة مجانية.

## 2) بناء الـ APK
1. أنشئ مستودعاً جديداً على GitHub وارفع **كل محتويات** هذا المجلد (Upload files).
2. ارفع ملف `google-services.json` إلى المجلد `firebase/` داخل المستودع (الاسم: `firebase/google-services.json`).
3. **Actions → Build Android APK → Run workflow**.
4. بعد ~10 دقائق: ادخل **Releases** (يمين الصفحة الرئيسية) وحمّل ملف `.apk`، أو من صفحة التشغيل → Artifacts.

> الـ APK الأول يُوقَّع بمفتاح مؤقت. تسجيل الدخول بـ Google يحتاج بصمة **SHA-1** مسجّلة في Firebase:
> افتح صفحة التشغيل → **Summary** → انسخ SHA1 → Firebase → Project settings → Android app → **Add fingerprint**.
> ثم نزّل google-services.json الجديد واستبدله وأعد البناء.

### مفتاح توقيع دائم (مهم قبل النشر على Google Play)
1. **Actions → Generate release keystore → Run workflow**.
2. نزّل الـ artifact باسم `keystore-secrets` وانسخ القيم الأربع إلى **Settings → Secrets and variables → Actions → New repository secret** بنفس الأسماء، ثم احذف الـ artifact.
3. أضف بصمة SHA-1 الجديدة (من Summary) إلى Firebase. احتفظ بنسخة احتياطية خاصة من الملف.

## 3) حساب الأدمن + لوحة الإدارة
1. في Firebase → **Project settings → Service accounts → Generate new private key** (يُنزَّل ملف JSON). امنح هذا الحساب أدوار: *Firebase Admin* و *Cloud Functions Admin* و *Service Account User*.
2. أضف Secrets في GitHub:
   - `FIREBASE_SERVICE_ACCOUNT_JSON` = محتوى ملف JSON كاملاً
   - `FIREBASE_PROJECT_ID` = معرّف المشروع
   - `ADMIN_WEB_CONFIG_JSON` = إعداد Web app بصيغة JSON، مثال:
     `{"apiKey":"...","authDomain":"...","projectId":"...","storageBucket":"...","messagingSenderId":"...","appId":"..."}`
3. **Actions → Deploy Firebase → Run workflow** (ينشر القواعد والـ Functions واللوحة). الرابط في Summary: `https://PROJECT_ID.web.app`
4. في Firebase → Authentication → Users → **Add user** (بريدك + كلمة مرور قوية).
5. **Actions → Create first admin → Run workflow** وضع بريدك.
6. ادخل لوحة الإدارة بنفس البريد. من تبويب **الخطة والسعر** حدّد سعر الاشتراك وفعّل الخطة.

## 4) قبل النشر العام
- أضف بريد الدعم كمتغيّر GitHub: **Settings → Secrets and variables → Actions → Variables → New repository variable** باسم `SUPPORT_EMAIL` ثم أعد البناء. وراجع نص الشروط والخصوصية مع مختص قانوني.
- **Crashlytics**: من Firebase Console → Crashlytics → Enable، حتى تصلك تقارير الأعطال.
- **App Check**: بعد تسجيل التطبيق (Play Integrity) وتجربته، أضف متغيّر GitHub باسم `ENFORCE_APP_CHECK` بقيمة `true` ثم شغّل Deploy Firebase. لا تفعّله قبل ذلك وإلا ستفشل استدعاءات الدوال.
- فعّل **App Check** في Firebase (Play Integrity) بعد تسجيل التطبيق.
- جرّب على جهازين: عميل ومقدّم خدمة (تسجيل، توثيق من اللوحة، اشتراك، طلب، قبول، محادثة، تقييم).

## ماذا تغيّر في هذه النسخة؟
راجع `CHANGELOG.md`.

## تحسينات الجاهزية والحظر
راجع `docs/RELEASE_READINESS_AR.md` لقائمة التحسينات والاختبارات وحدود هذه الحزمة، و`docs/PRODUCTION_RUNBOOK_AR.md` لإجراءات النشر والاستجابة للحوادث.
