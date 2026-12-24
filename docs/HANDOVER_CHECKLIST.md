# قائمة تسليم وصيانة المشروع

- [ ] استلام صلاحيات GitHub وFirebase وGoogle Cloud من المالك.
- [ ] قراءة README وdocs/IMPLEMENTATION_STATUS.md وCHANGELOG.md.
- [ ] تشغيل `flutter pub get`, `flutter analyze`, `flutter test`.
- [ ] اختبار Google sign-in وحفظ consent وlastLoginAt.
- [ ] اختبار Phone sign-in ثم ربط Google من صفحة الحساب.
- [ ] اختبار Google sign-in ثم ربط الهاتف من صفحة الحساب.
- [ ] اختبار credential-already-in-use والتأكد من عدم دمج UID تلقائياً.
- [ ] اختبار أن مستخدماً لا يستطيع قراءة `users/{anotherUid}` أو بياناته الخاصة.
- [ ] اختبار GPS: موافقة، رفض، رفض دائم، GPS مغلق، وموقع محفوظ.
- [ ] التأكد من عدم وجود إحداثيات افتراضية ثابتة أو بحث بموقع تخميني.
- [ ] اختبار نتائج geohash والمسافة مع مواقع معروفة في أكثر من مدينة.
- [ ] مراجعة Firestore وStorage Rules وCloud Functions قبل النشر.
- [ ] إعداد Firebase App Check للإنتاج.
- [ ] التأكد من النسخ الاحتياطي وخطة الاستعادة.
- [ ] تحديث CHANGELOG عند كل إصدار.

## UI refresh verification
- [ ] Run `flutter pub get` and `flutter analyze`.
- [ ] Run `flutter test` and the existing Firestore/functions tests.
- [ ] Verify light and dark themes on physical Android devices.
- [ ] Verify Arabic RTL, category search, location permission denial/grant, provider sorting/filtering, selecting a provider, and creating a request.
- [ ] Verify customer and provider navigation and subscription/payment flows remain unchanged.
