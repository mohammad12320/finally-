# الوضع المجاني (خطة Firebase Spark بدون بطاقة)

## ما يعمل مجاناً
| الجزء | الحالة |
|---|---|
| تسجيل الدخول بـ Google | مجاني |
| قاعدة البيانات Firestore (1GB، 50K قراءة و20K كتابة يومياً) | مجاني |
| الطلبات، المحادثة، التقييم، التتبع المباشر | مجاني |
| الخرائط (OpenStreetMap) | مجاني |
| الاستضافة Hosting | مجاني (لكن لوحة الإدارة تحتاج Functions) |
| App Check, Crashlytics, الإشعارات FCM (الاستقبال) | مجاني |

## ما يحتاج خطة Blaze (بطاقة دفع)
| الجزء | السبب | البديل المجاني |
|---|---|---|
| Cloud Functions | غير متاحة بخطة Spark | إجراءات يدوية (أدناه) |
| تسجيل الدخول بالهاتف (SMS) | يُحاسَب على كل رسالة | استخدم Google فقط |
| Cloud Storage (صور الهوية وإيصالات الدفع) | غير متاح بخطة Spark | توثيق يدوي خارج التطبيق |
| الإشعارات الفورية عند الطلبات | تُرسَل من Functions | التطبيق يُحدَّث لحظياً وهو مفتوح |
| لوحة الإدارة `admin_web` | تستدعي Functions | الإدارة من Firebase Console |
| انتهاء الاشتراكات اليومي، حذف الحساب التلقائي | Functions مجدولة | يدوياً |

## تفعيل مقدم خدمة يدوياً (مجاناً)
مقدم الخدمة لا يظهر للعملاء ولا يستقبل طلبات حتى تضبط وثيقته في Firestore Console.
1. Firebase Console ← Firestore Database ← مجموعة `providers` ← وثيقة المزود (رقمها = uid).
2. اضبط الحقول: `verified = true`, `searchable = true`, `subscriptionStatus = "active"` (Boolean/String حسب الظاهر).
3. تحقق من هويته خارج التطبيق (واتساب/لقاء) قبل التفعيل.
4. لإيقافه: `searchable = false`.

## تشغيل ميزات مدفوعة لاحقاً
في GitHub ← Settings ← Secrets and variables ← Actions ← Variables أضف `true` للمتغيرات المناسبة:
`PHONE_LOGIN`, `STORAGE_UPLOADS`, `CLOUD_FUNCTIONS`, و`BLAZE_ENABLED` (لنشر Functions/Storage/Hosting).
