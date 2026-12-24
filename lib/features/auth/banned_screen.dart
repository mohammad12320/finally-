import 'package:flutter/material.dart';
import '../../core/services/session.dart';
import '../legal/legal_screen.dart';

/// Shown when the account is suspended (or access is refused by the server).
class BannedScreen extends StatelessWidget {
  const BannedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.block, size: 64, color: Theme.of(context).colorScheme.error),
                const SizedBox(height: 16),
                const Text('الحساب غير متاح',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                const Text(
                  'تم إيقاف هذا الحساب أو تعذّر السماح له بالوصول. إذا كنت تعتقد أن ذلك خطأ فتواصل مع الدعم.',
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.7),
                ),
                if (kSupportEmail.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SelectableText(kSupportEmail,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: signOutCompletely,
                  icon: const Icon(Icons.logout),
                  label: const Text('تسجيل الخروج'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
