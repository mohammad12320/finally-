import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');

/// Converts any exception into a short Arabic message that is safe to show
/// to the user (never raw stack traces or SDK error text).
String friendlyError(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'network-request-failed':
        return 'لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.';
      case 'invalid-phone-number':
        return 'رقم الهاتف غير صحيح. اكتبه مع رمز الدولة، مثال: +9627XXXXXXXX';
      case 'too-many-requests':
        return 'محاولات كثيرة. انتظر قليلاً ثم أعد المحاولة.';
      case 'invalid-verification-code':
        return 'رمز التحقق غير صحيح.';
      case 'session-expired':
      case 'code-expired':
        return 'انتهت صلاحية الرمز. اطلب رمزاً جديداً.';
      case 'requires-recent-login':
        return 'لأسباب أمنية، سجّل الخروج ثم الدخول مجدداً وأعد المحاولة.';
      case 'credential-already-in-use':
        return 'هذا الحساب مرتبط بمستخدم آخر.';
      case 'user-disabled':
        return 'تم إيقاف هذا الحساب. تواصل مع الدعم.';
      case 'quota-exceeded':
        return 'تم تجاوز الحد المسموح لرسائل التحقق. حاول لاحقاً.';
      default:
        return 'تعذّر إكمال العملية. حاول مرة أخرى.';
    }
  }
  if (e is FirebaseFunctionsException) {
    switch (e.code) {
      case 'unauthenticated':
        return 'يرجى تسجيل الدخول أولاً.';
      case 'permission-denied':
        return 'ليست لديك صلاحية لهذه العملية.';
      case 'already-exists':
        return 'هذه العملية مسجّلة مسبقاً.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'الخدمة غير متاحة حالياً. تحقق من الاتصال وأعد المحاولة.';
      default:
        return 'تعذّر إكمال العملية. حاول مرة أخرى.';
    }
  }
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return 'ليست لديك صلاحية لهذه العملية.';
      case 'unavailable':
      case 'network-request-failed':
        return 'لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.';
      case 'not-found':
        return 'العنصر المطلوب غير موجود.';
      case 'unauthenticated':
        return 'يرجى تسجيل الدخول أولاً.';
      case 'canceled':
        return 'تم إلغاء العملية.';
      default:
        return 'حدث خطأ غير متوقع. حاول مرة أخرى.';
    }
  }
  // Exceptions we threw ourselves with an Arabic message.
  final text = e.toString();
  if (text.startsWith('Exception: ') && _arabic.hasMatch(text)) {
    return text.substring('Exception: '.length);
  }
  return 'حدث خطأ غير متوقع. حاول مرة أخرى.';
}
