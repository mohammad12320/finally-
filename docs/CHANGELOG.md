# Changelog

## 2026-12 — OpenStreetMap + free mode + calm colours
- Maps moved from Google Maps to OpenStreetMap (flutter_map): no API key, no billing.
- Feature switches (PHONE_LOGIN, STORAGE_UPLOADS, CLOUD_FUNCTIONS) default OFF for the free Firebase plan.
- Deploy workflow publishes Firestore rules only unless BLAZE_ENABLED=true.
- Calmer, unified colour palette (all service tiles keep >= 4.5:1 contrast with white text).

## 2026-12 — Soft Metro identity
- Home: live tile that flips between messages, bold flat-colour service tiles (wide + square), tilt-on-press, turnstile entrance.
- Turnstile page transitions (map screens use a flat transition).

## 2026-12 — Maps + live tracking + UI motion
- Google Maps: location picker, providers map, live provider tracking (see MAPS_SETUP_AR.md).
- New Firestore rules + tests for `requests/{id}/tracking/provider`.
- New UI system: gradients per service, animated floating nav bar, smooth page transitions, skeleton loaders, confetti, haptics.
- Error handling added to accept/decline/cancel/rating/chat actions.



## 2026-12-09 — اكتشاف مقدمي الخدمة القريبين
- طلب إذن الموقع عند أول دخول إلى الصفحة الرئيسية مع إبقاء التطبيق قابلاً للاستخدام عند الرفض.
- عرض أقرب مقدمي الخدمة الموثقين من جميع التصنيفات اعتماداً على GeoHash والمسافة المحسوبة.
- إضافة فتح الاتجاهات إلى Google Maps لكل مقدم خدمة.
- إضافة فهرس Firestore للاستعلام الجغرافي العام.
- إيقاف بناء APK إذا كانت أسرار توقيع الإصدار الدائمة ناقصة أو غير صالحة.
