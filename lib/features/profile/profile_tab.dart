import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/locale_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../auth/complete_profile_screen.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/theme_controller.dart';
import '../../core/ui/quick_settings_sheet.dart';
import '../subscription/subscription_screen.dart';
import '../../core/services/session.dart';
import '../../core/utils/friendly_error.dart';
import '../../core/utils/reauth.dart';
import '../legal/legal_screen.dart';


class LinkPhoneTile extends StatefulWidget {
  const LinkPhoneTile({super.key});

  @override
  State<LinkPhoneTile> createState() => _LinkPhoneTileState();
}

class _LinkPhoneTileState extends State<LinkPhoneTile> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _verificationId;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _startLink() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final phone = _phone.text.trim();
    if (!phone.startsWith('+') || phone.length < 8) {
      _message(tr('أدخل الرقم بالصيغة الدولية، مثال: +9627XXXXXXXX', 'Use the international format, e.g. +9627XXXXXXXX'));
      return;
    }
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (credential) async {
          try {
            await user.linkWithCredential(credential);
            await FirebaseFirestore.instance.collection('users').doc(user.uid)
                .collection('private').doc('contact').set({'phone': phone}, SetOptions(merge: true));
            _message(tr('تم ربط رقم الهاتف بحسابك الحالي.', 'Phone number linked to your account.'));
          } on FirebaseAuthException catch (e) {
            _message(e.code == 'credential-already-in-use'
                ? tr('هذا الرقم مرتبط بحساب آخر. لا يمكن دمج الحسابين تلقائياً.', 'This number belongs to another account. Accounts cannot be merged automatically.')
                : friendlyError(e));
          } finally {
            if (mounted) setState(() => _busy = false);
          }
        },
        verificationFailed: (e) {
          if (mounted) setState(() => _busy = false);
          _message(friendlyError(e));
        },
        codeSent: (id, _) {
          if (!mounted) return;
          setState(() {
            _verificationId = id;
            _busy = false;
          });
          _message(tr('أدخل رمز SMS لإكمال ربط الرقم.', 'Enter the SMS code to finish linking.'));
        },
        codeAutoRetrievalTimeout: (id) {
          _verificationId = id;
          if (mounted) setState(() => _busy = false);
        },
      );
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _message(friendlyError(e));
    }
  }

  Future<void> _confirmLink() async {
    final user = FirebaseAuth.instance.currentUser;
    final id = _verificationId;
    if (user == null || id == null) return;
    setState(() => _busy = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: id,
        smsCode: _code.text.trim(),
      );
      await user.linkWithCredential(credential);
      await FirebaseFirestore.instance.collection('users').doc(user.uid)
          .collection('private').doc('contact').set(
            {'phone': _phone.text.trim()}, SetOptions(merge: true));
      if (mounted) {
        setState(() {
          _verificationId = null;
          _code.clear();
        });
      }
      _message(tr('تم ربط رقم الهاتف بحساب Google الحالي بنجاح.', 'Phone number linked to your Google account.'));
    } on FirebaseAuthException catch (e) {
      _message(e.code == 'credential-already-in-use'
          ? tr('هذا الرقم مرتبط بحساب آخر. يلزم إجراء دمج حسابات آمن قبل المتابعة.', 'This number belongs to another account. A secure account merge is required.')
          : friendlyError(e));
    } catch (e) {
      _message(friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('ربط رقم الهاتف بحسابك', 'Link your phone number'), style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(tr('اربط رقمك بحساب Google الحالي حتى تستخدمه كوسيلة استرداد/دخول بديلة دون إنشاء UID جديد.', 'Link your number as another way to sign in and recover your account.')),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: tr('رقم الهاتف مع رمز الدولة', 'Phone number with country code')),
        ),
        if (_verificationId != null)
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr('رمز SMS', 'SMS code')),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy ? null : (_verificationId == null ? _startLink : _confirmLink),
          child: Text(_busy ? tr('يرجى الانتظار...', 'Please wait...') : (_verificationId == null ? tr('إرسال رمز وربط الهاتف', 'Send code and link phone') : tr('تأكيد وربط الهاتف', 'Confirm and link phone'))),
        ),
      ]),
    ),
  );
}


class LinkGoogleTile extends StatefulWidget {
  const LinkGoogleTile({super.key});

  @override
  State<LinkGoogleTile> createState() => _LinkGoogleTileState();
}

class _LinkGoogleTileState extends State<LinkGoogleTile> {
  bool _busy = false;

  Future<void> _linkGoogle() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return;
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await user.linkWithCredential(credential);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('تم ربط Google بحسابك الحالي بنجاح.', 'Google linked to your account.'))),
        );
      }
    } on FirebaseAuthException catch (e) {
      final message = e.code == 'credential-already-in-use'
          ? tr('حساب Google مرتبط بحساب آخر. لا يمكن دمج الحسابين تلقائياً.', 'That Google account belongs to another user. Accounts cannot be merged automatically.')
          : e.code == 'provider-already-linked'
              ? tr('حساب Google مرتبط مسبقاً.', 'Google is already linked.')
              : friendlyError(e);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.account_circle_outlined),
      title: Text(tr('ربط حساب Google', 'Link Google account')),
      subtitle: Text(tr('إذا أنشأت حسابك برقم الهاتف، اربط Google به للاحتفاظ بنفس UID.', 'If you signed up by phone, link Google to keep the same account.')),
      trailing: _busy
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.link),
      onTap: _busy ? null : _linkGoogle,
    ),
  );
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  Future<void> _deleteAccount(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف الحساب نهائيًا', 'Delete account permanently')),
        content: Text(tr('سيتم حذف بياناتك وطلباتك وملف المزوّد بشكل نهائي. هل أنت متأكد؟', 'Your data, requests and provider profile will be permanently deleted. Are you sure?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('حذف الحساب', 'Delete account')),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    void showError(Object e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await NotificationService.instance.clearToken();
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') return showError(e);
      // Sensitive action: ask the user to confirm their identity, then retry.
      if (!context.mounted) return;
      try {
        final ok = await reauthenticate(context);
        if (!ok) return;
        await FirebaseAuth.instance.currentUser?.delete();
      } catch (e2) {
        showError(e2);
      }
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild when the language changes
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      appBar: AppBar(title: Text(tr('حسابي', 'Account'))),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, snap) {
          final data = snap.data?.data() ?? {};
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text((data['name'] ?? tr('مستخدم', 'User')) as String),
                subtitle: Text((data['city'] ?? '') as String),
              ),
              const Divider(),
              const LinkPhoneTile(),
              const SizedBox(height: 8),
              const LinkGoogleTile(),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.edit),
                title: Text(tr('تحديث الملف أو التسجيل كمزوّد', 'Edit profile or become a provider')),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CompleteProfileScreen(onCompleted: () => Navigator.pop(context)),
                  ),
                ),
              ),
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance.collection('providers').doc(uid).snapshots(),
                builder: (context, provSnap) {
                  if (!AppConfig.cloudFunctions || provSnap.data?.exists != true) {
                    return const SizedBox.shrink();
                  }
                  return ListTile(
                    leading: const Icon(Icons.workspace_premium),
                    title: Text(tr('اشتراكي', 'My subscription')),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(tr('اللغة', 'Language')),
                subtitle: Text(tr('العربية', 'English')),
                onTap: () => showLanguageSheet(context),
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.mode,
                builder: (context, mode, _) => ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: Text(tr('المظهر', 'Theme')),
                  subtitle: Text(mode == ThemeMode.dark
                      ? tr('ليلي', 'Dark')
                      : mode == ThemeMode.light
                          ? tr('نهاري', 'Light')
                          : tr('حسب إعدادات الجهاز', 'Use device setting')),
                  onTap: () => showThemeSheet(context),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(tr('شروط الاستخدام', 'Terms of Use')),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen.terms())),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(tr('سياسة الخصوصية', 'Privacy Policy')),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen.privacy())),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(tr('تسجيل الخروج', 'Sign out')),
                onTap: signOutCompletely,
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: Text(tr('حذف حسابي نهائيًا', 'Delete my account'), style: TextStyle(color: Colors.red)),
                onTap: () => _deleteAccount(context),
              ),
            ],
          );
        },
      ),
    );
  }
}
