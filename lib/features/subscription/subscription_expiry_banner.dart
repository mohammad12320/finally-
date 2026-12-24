import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/ui/motion.dart';
import 'subscription_screen.dart';

/// Tells a provider about their subscription before it surprises them:
/// not subscribed, expiring within 7 / 3 / 1 days, or already expired.
class SubscriptionExpiryBanner extends StatelessWidget {
  const SubscriptionExpiryBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('providers').doc(uid).snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data();
        if (data == null) return const SizedBox.shrink();
        final status = (data['subscriptionStatus'] ?? 'none') as String;
        final ends = (data['subscriptionEndsAt'] as Timestamp?)?.toDate();

        String? message;
        var urgent = false;
        var action = 'تجديد';
        if (status == 'expired') {
          message = 'انتهى اشتراكك ولم يعد حسابك ظاهراً للعملاء. جدّد لاستقبال الطلبات.';
          urgent = true;
        } else if (status == 'active' && ends != null) {
          final days = (ends.difference(DateTime.now()).inHours / 24).ceil();
          if (days <= 1) {
            message = 'ينتهي اشتراكك خلال يوم واحد أو أقل. جدّده الآن حتى لا يختفي حسابك.';
            urgent = true;
          } else if (days <= 3) {
            message = 'ينتهي اشتراكك خلال $days أيام. جدّده لتستمر في استقبال الطلبات.';
            urgent = true;
          } else if (days <= 7) {
            message = 'ينتهي اشتراكك خلال $days أيام.';
          }
        } else if (status != 'active') {
          message = 'فعّل اشتراكك ليظهر حسابك للعملاء ويصلك الطلبات.';
          action = 'اشترك';
        }
        if (message == null) return const SizedBox.shrink();

        final color = urgent ? const Color(0xFFD64545) : const Color(0xFFE3B341);
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: .5)),
          ),
          child: Row(
            children: [
              Icon(urgent ? Icons.warning_amber_rounded : Icons.info_outline, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(message, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  SmoothPageRoute<void>(builder: (_) => const SubscriptionScreen()),
                ),
                child: Text(action),
              ),
            ],
          ),
        );
      },
    );
  }
}
