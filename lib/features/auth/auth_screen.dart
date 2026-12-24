import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/locale_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/friendly_error.dart';
import '../legal/legal_screen.dart';
import '../../core/ui/quick_settings_sheet.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _agreed = false;
  bool _loading = false;
  String? _verificationId;
  static const String _termsVersion = '1.0';

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _recordConsent(User user) async {
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final existing = await ref.get();
    final consent = existing.data()?['consent'];
    final sameVersion = consent is Map && consent['termsVersion'] == _termsVersion;
    await ref.set({
      // Keep the original acceptance date when the same terms version was accepted.
      if (!sameVersion)
        'consent': {
          'termsVersion': _termsVersion,
          'acceptedAt': FieldValue.serverTimestamp(),
        },
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _signInGoogle() async {
    if (!_agreed) {
      _showMsg(tr('يرجى الموافقة على شروط الاستخدام أولاً', 'Please accept the terms of use first'));
      return;
    }
    setState(() => _loading = true);
    // Grabbed early: this screen may be gone by the time a later step fails.
    final messenger = ScaffoldMessenger.of(context);
    void report(String m) => messenger.showSnackBar(
        SnackBar(content: Text(m), duration: const Duration(seconds: 20)));
    try {
      final googleSignIn = GoogleSignIn(
        // client_type: 3 من google-services.json
        serverClientId: '114693419080-6064fi9776bq6a3grc3nh2dcuval7v9l.apps.googleusercontent.com',
      );

      final gUser = await googleSignIn.signIn();
      if (gUser == null) return; // المستخدم ألغى العملية

      final gAuth = await gUser.authentication;

      if (gAuth.idToken == null) {
        _showMsg(tr(
          'فشل الحصول على رمز Google. تأكد من إعدادات Firebase.',
          'Failed to get Google idToken. Check Firebase setup.',
        ));
        return;
      }

      final cred = GoogleAuthProvider.credential(
        accessToken: gAuth.accessToken,
        idToken: gAuth.idToken,
      );

      final result = await FirebaseAuth.instance.signInWithCredential(cred);
      final user = result.user;
      if (user != null) {
        try {
          await _recordConsent(user);
        } catch (e) {
          debugPrint('CONSENT ERROR: $e');
          report('Firestore: $e');
        }
      }
      try {
        await NotificationService.instance.syncToken();
      } catch (e) {
        debugPrint('TOKEN ERROR: $e');
        report('Notifications: $e');
      }
    } catch (e, st) {
      debugPrint('GOOGLE SIGN-IN ERROR: $e');
      debugPrintStack(stackTrace: st);
      report('Google: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendPhoneCode() async {
    if (!_agreed) {
      _showMsg(tr('يرجى الموافقة على شروط الاستخدام أولاً', 'Please accept the terms of use first'));
      return;
    }
    final phone = _phoneCtrl.text.trim();
    if (!phone.startsWith('+') || phone.length < 8) {
      _showMsg(tr('أدخل الرقم بالصيغة الدولية، مثال: +9627XXXXXXXX', 'Use the international format, e.g. +9627XXXXXXXX'));
      return;
    }
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (cred) async {
          try {
            final result = await FirebaseAuth.instance.signInWithCredential(cred);
            if (result.user != null) await _recordConsent(result.user!);
            await NotificationService.instance.syncToken();
          } catch (e) {
            _showMsg(friendlyError(e));
          } finally {
            if (mounted) setState(() => _loading = false);
          }
        },
        verificationFailed: (e) {
          if (mounted) setState(() => _loading = false);
          _showMsg(friendlyError(e));
        },
        codeSent: (vId, _) {
          if (mounted) {
            setState(() {
              _verificationId = vId;
              _loading = false;
            });
          }
        },
        codeAutoRetrievalTimeout: (vId) {
          _verificationId = vId;
          if (mounted) setState(() => _loading = false);
        },
      );
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _showMsg(friendlyError(e));
    }
  }

  Future<void> _verifyCode() async {
    if (_verificationId == null) return;
    setState(() => _loading = true);
    try {
      final cred = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: _codeCtrl.text.trim(),
      );
      final result = await FirebaseAuth.instance.signInWithCredential(cred);
      if (result.user != null) await _recordConsent(result.user!);
      await NotificationService.instance.syncToken();
    } catch (e) {
      _showMsg(tr('رمز التحقق غير صحيح', 'Incorrect verification code'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMsg(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Widget _link(String label, Widget Function() page) => InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page())),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.primary,
                  decoration: TextDecoration.underline)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Localizations.localeOf(context); // rebuild when the language changes
    return Directionality(
      textDirection: LocaleController.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: Stack(children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
              children: [
                FadeSlideIn(child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  decoration: BoxDecoration(
                    gradient: AppColors.brand,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: .35), blurRadius: 26, offset: const Offset(0, 12))],
                  ),
                  child: Column(children: [
                    Floaty(child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(Icons.home_repair_service_rounded, size: 28, color: Colors.white),
                    )),
                    const SizedBox(height: 14),
                    Text(tr('أنجز لي', 'Anjezli'), style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 5),
                    Text(tr('خدمتك أقرب مما تتخيّل', 'Your service is closer than you think'), style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 18),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      _Benefit(icon: Icons.verified_user_outlined, label: tr('خدمات موثوقة', 'Trusted services')),
                      SizedBox(width: 16),
                      _Benefit(icon: Icons.bolt_rounded, label: tr('طلب سريع', 'Fast requests')),
                    ]),
                  ]),
                )),
                const SizedBox(height: 16),
                Text(tr('أهلاً فيك من جديد', 'Welcome back'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 5),
                Text(tr('سجّل دخولك واطلب الخدمة اللي تحتاجها بكل سهولة', 'Sign in and request the service you need'),
                  style: TextStyle(color: colors.onSurfaceVariant, height: 1.5)),
                const SizedBox(height: 18),
                FadeSlideIn.staggered(index: 2, child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Icon(Icons.login_rounded, color: colors.primary),
                        const SizedBox(width: 8),
                        Text(tr('تسجيل الدخول', 'Sign in'), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      ]),
                      const SizedBox(height: 14),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: _agreed,
                        onChanged: _loading ? null : (v) => setState(() => _agreed = v ?? false),
                        title: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(tr('أوافق على ', 'I accept the '), style: const TextStyle(fontSize: 12)),
                            _link(tr('شروط الاستخدام', 'Terms of Use'), LegalScreen.terms),
                            Text(tr(' و', ' and '), style: const TextStyle(fontSize: 12)),
                            _link(tr('سياسة الخصوصية', 'Privacy Policy'), LegalScreen.privacy),
                          ],
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      const SizedBox(height: 4),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                        onPressed: _loading ? null : _signInGoogle,
                        icon: const Icon(Icons.g_mobiledata_rounded, size: 27),
                        label: Text(tr('المتابعة باستخدام Google', 'Continue with Google'), style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      if (AppConfig.phoneLogin) ...[
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 15),
                        child: Row(children: [Expanded(child: Divider()), Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12), child: Text(tr('أو برقم الهاتف', 'or with your phone')),
                        ), Expanded(child: Divider())]),
                      ),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: tr('رقم الهاتف مع رمز الدولة', 'Phone number with country code'),
                          hintText: '+962 7X XXX XXXX',
                          prefixIcon: Icon(Icons.phone_iphone_rounded),
                        ),
                      ),
                      if (_verificationId != null) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _codeCtrl,
                          keyboardType: TextInputType.number,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: tr('رمز التحقق المرسل برسالة SMS', 'Code sent by SMS'),
                            prefixIcon: Icon(Icons.password_rounded),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: _loading ? null : _verificationId == null ? _sendPhoneCode : _verifyCode,
                        icon: Icon(_verificationId == null ? Icons.sms_outlined : Icons.check_circle_outline),
                        label: Text(_verificationId == null ? tr('إرسال رمز التحقق', 'Send code') : tr('تأكيد الرمز', 'Verify code')),
                      ),
                      ],
                    ]),
                  ),
                )),
                const SizedBox(height: 14),
                const SizedBox(height: 12),
                Text(tr('بمتابعتك، نساعدك في الوصول إلى مقدم الخدمة المناسب.', 'Continue and we will help you find the right provider.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant)),
              ],
            ),
            PositionedDirectional(
              top: 30,
              end: 30,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton.filledTonal(
                  tooltip: tr('اللغة', 'Language'),
                  onPressed: () => showLanguageSheet(context),
                  icon: const Icon(Icons.language),
                ),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  tooltip: tr('المظهر', 'Theme'),
                  onPressed: () => showThemeSheet(context),
                  icon: const Icon(Icons.brightness_6_outlined),
                ),
              ]),
            ),
            if (_loading)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: .10),
                  child: Center(child: Card(child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text(tr('لحظات من فضلك…', 'One moment…')),
                    ]),
                  ))),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Benefit({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 16, color: Colors.white),
    const SizedBox(width: 5),
    Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
  ]);
}
