import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../auth/complete_profile_screen.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/theme_controller.dart';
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
      _message('أدخل الرقم بالصيغة الدولية، مثال: +9627XXXXXXXX');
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
            _message('تم ربط رقم الهاتف بحسابك الحالي.');
          } on FirebaseAuthException catch (e) {
            _message(e.code == 'credential-already-in-use'
                ? 'هذا الرقم مرتبط بحساب آخر. لا يمكن دمج الحسابين تلقائياً.'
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
          _message('أدخل رمز SMS لإكمال ربط الرقم.');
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
      _message('تم ربط رقم الهاتف بحساب Google الحالي بنجاح.');
    } on FirebaseAuthException catch (e) {
      _message(e.code == 'credential-already-in-use'
          ? 'هذا الرقم مرتبط بحساب آخر. يلزم إجراء دمج حسابات آمن قبل المتابعة.'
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
        const Text('ربط رقم الهاتف بحسابك', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('اربط رقمك بحساب Google الحالي حتى تستخدمه كوسيلة استرداد/دخول بديلة دون إنشاء UID جديد.'),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(labelText: 'رقم الهاتف مع رمز الدولة'),
        ),
        if (_verificationId != null)
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'رمز SMS'),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy ? null : (_verificationId == null ? _startLink : _confirmLink),
          child: Text(_busy ? 'يرجى الانتظار...' : (_verificationId == null ? 'إرسال رمز وربط الهاتف' : 'تأكيد وربط الهاتف')),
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
          const SnackBar(content: Text('تم ربط Google بحسابك الحالي بنجاح.')),
        );
      }
    } on FirebaseAuthException catch (e) {
      final message = e.code == 'credential-already-in-use'
          ? 'حساب Google مرتبط بحساب آخر. لا يمكن دمج الحسابين تلقائياً.'
          : e.code == 'provider-already-linked'
              ? 'حساب Google مرتبط مسبقاً.'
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
      title: const Text('ربط حساب Google'),
      subtitle: const Text('إذا أنشأت حسابك برقم الهاتف، اربط Google به للاحتفاظ بنفس UID.'),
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
        title: const Text('حذف الحساب نهائيًا'),
        content: const Text('سيتم حذف بياناتك وطلباتك وملف المزوّد بشكل نهائي. هل أنت متأكد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف الحساب'),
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

  void _chooseTheme(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        Widget option(String label, IconData icon, ThemeMode value) => ListTile(
              leading: Icon(icon),
              title: Text(label),
              trailing: ThemeController.mode.value == value ? const Icon(Icons.check) : null,
              onTap: () {
                ThemeController.set(value);
                Navigator.pop(sheetContext);
              },
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            option('نهاري', Icons.light_mode, ThemeMode.light),
            option('ليلي', Icons.dark_mode, ThemeMode.dark),
            option('حسب إعدادات الجهاز', Icons.phone_android, ThemeMode.system),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, snap) {
          final data = snap.data?.data() ?? {};
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text((data['name'] ?? 'مستخدم') as String),
                subtitle: Text((data['city'] ?? '') as String),
              ),
              const Divider(),
              const LinkPhoneTile(),
              const SizedBox(height: 8),
              const LinkGoogleTile(),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('تحديث الملف أو التسجيل كمزوّد'),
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
                    title: const Text('اشتراكي'),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                    ),
                  );
                },
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.mode,
                builder: (context, mode, _) => ListTile(
                  leading: Icon(mode == ThemeMode.dark ? Icons.dark_mode : Icons.light_mode),
                  title: const Text('المظهر'),
                  subtitle: Text(mode == ThemeMode.dark
                      ? 'ليلي'
                      : mode == ThemeMode.light
                          ? 'نهاري'
                          : 'حسب إعدادات الجهاز'),
                  onTap: () => _chooseTheme(context),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('شروط الاستخدام'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen.terms())),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('سياسة الخصوصية'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen.privacy())),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('تسجيل الخروج'),
                onTap: signOutCompletely,
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: const Text('حذف حسابي نهائيًا', style: TextStyle(color: Colors.red)),
                onTap: () => _deleteAccount(context),
              ),
            ],
          );
        },
      ),
    );
  }
}
