import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Re-authenticates the current user (needed before sensitive actions such as
/// deleting the account). Returns true on success, false if the user cancelled.
Future<bool> reauthenticate(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return false;
  final ids = user.providerData.map((p) => p.providerId).toSet();

  if (ids.contains('google.com')) {
    final g = await GoogleSignIn().signIn();
    if (g == null) return false;
    final a = await g.authentication;
    await user.reauthenticateWithCredential(
      GoogleAuthProvider.credential(accessToken: a.accessToken, idToken: a.idToken),
    );
    return true;
  }

  final phone = user.phoneNumber;
  if (ids.contains('phone') && phone != null) {
    final done = Completer<PhoneAuthCredential?>();
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (cred) {
        if (!done.isCompleted) done.complete(cred);
      },
      verificationFailed: (e) {
        if (!done.isCompleted) done.completeError(e);
      },
      codeSent: (id, _) async {
        if (!context.mounted) {
          if (!done.isCompleted) done.complete(null);
          return;
        }
        final code = await _askCode(context);
        if (done.isCompleted) return;
        if (code == null || code.isEmpty) {
          done.complete(null);
        } else {
          done.complete(PhoneAuthProvider.credential(verificationId: id, smsCode: code));
        }
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    final cred = await done.future.timeout(const Duration(minutes: 3), onTimeout: () => null);
    if (cred == null) return false;
    await user.reauthenticateWithCredential(cred);
    return true;
  }
  return false;
}

Future<String?> _askCode(BuildContext context) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('تأكيد هويتك'),
      content: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(labelText: 'رمز SMS المرسل إلى رقمك'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('تأكيد')),
      ],
    ),
  );
}
