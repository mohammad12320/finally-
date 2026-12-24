import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'notification_service.dart';

/// Full sign-out: stops notifications for this account on this device and
/// clears the cached Google account so the next login shows the account chooser.
Future<void> signOutCompletely() async {
  await NotificationService.instance.clearToken();
  try {
    await GoogleSignIn().signOut();
  } catch (_) {}
  await FirebaseAuth.instance.signOut();
}
