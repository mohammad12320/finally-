import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../core/utils/friendly_error.dart';
import '../../data/models/service_request.dart';
import '../../data/repositories/request_repository.dart';
import '../chat/request_chat_screen.dart';
import '../maps/request_tracking_screen.dart';
import 'request_card.dart';

class MyRequestsTab extends StatefulWidget {
  const MyRequestsTab({super.key});

  @override
  State<MyRequestsTab> createState() => _MyRequestsTabState();
}

class _MyRequestsTabState extends State<MyRequestsTab> {
  final _repo = RequestRepository();
  final Set<String> _busy = <String>{};
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _openMap(ServiceRequest r) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(flat: true, builder: (_) => RequestTrackingScreen(request: r)),
    );
  }

  void _openChat(ServiceRequest r) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(builder: (_) => RequestChatScreen(request: r)),
    );
  }

  Future<void> _cancel(ServiceRequest r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الطلب؟'),
        content: const Text('سيتم إبلاغ مقدّم الخدمة بإلغاء الطلب.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD2574F)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، ألغِ الطلب'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add(r.id));
    try {
      await _repo.updateStatus(r.id, RequestStatus.cancelled);
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Future<void> _showRatingDialog(ServiceRequest req) async {
    int stars = 5;
    final reviewCtrl = TextEditingController();
    bool sending = false;

    const faces = [
      Icons.sentiment_very_dissatisfied,
      Icons.sentiment_dissatisfied,
      Icons.sentiment_neutral,
      Icons.sentiment_satisfied,
      Icons.sentiment_very_satisfied,
    ];
    const words = ['سيّئ', 'مقبول', 'جيد', 'ممتاز', 'رائع جداً!'];

    final sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('قيّم الخدمة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  faces[stars - 1],
                  key: ValueKey(stars),
                  size: 54,
                  color: AppColors.sun,
                ),
              ),
              Text(words[stars - 1], style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final val = i + 1;
                  return IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: AnimatedScale(
                      scale: val <= stars ? 1.15 : 1,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        val <= stars ? Icons.star_rounded : Icons.star_border_rounded,
                        color: AppColors.sun,
                        size: 32,
                      ),
                    ),
                    onPressed: () {
                      Haptic.tap();
                      setLocal(() => stars = val);
                    },
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reviewCtrl,
                maxLength: 300,
                decoration: const InputDecoration(hintText: 'اكتب تعليقًا اختياريًا...'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx, false),
              child: const Text('لاحقاً'),
            ),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      setLocal(() => sending = true);
                      try {
                        await _repo.rateRequest(
                          requestId: req.id,
                          rating: stars,
                          review: reviewCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setLocal(() => sending = false);
                        if (mounted) showAppSnack(context, friendlyError(e), error: true);
                      }
                    },
              child: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('إرسال التقييم'),
            ),
          ],
        ),
      ),
    );
    reviewCtrl.dispose();
    if (sent == true && mounted) {
      Confetti.burst(context);
      showAppSnack(context, 'شكراً لتقييمك');
    }
  }

  Widget? _expiryFooter(ServiceRequest r) {
    if (r.effectiveStatus != RequestStatus.newReq || r.expiresAt == null) return null;
    final left = r.expiresAt!.difference(DateTime.now());
    if (left.isNegative) return null;
    final mins = left.inMinutes + 1;
    return Row(
      children: [
        const PulseDot(color: AppColors.orange, size: 6),
        Text(
          'بانتظار رد الفني — تنتهي المهلة خلال $mins د',
          style: const TextStyle(
            color: AppColors.orange,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('طلباتي')),
      body: StreamBuilder<List<ServiceRequest>>(
        stream: _repo.watchCustomerRequests(uid),
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(
              emoji: '📡',
              title: 'تعذّر تحميل الطلبات',
              subtitle: friendlyError(snap.error!),
            );
          }
          if (!snap.hasData) return const SkeletonList(count: 4, height: 150);
          final list = snap.data!;
          if (list.isEmpty) {
            return const EmptyState(
              emoji: '🧰',
              title: 'لم ترسل أي طلب بعد',
              subtitle: 'اختر خدمة من الرئيسية واطلب أقرب فني إليك.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (context, i) {
              final r = list[i];
              final st = r.effectiveStatus;
              final busy = _busy.contains(r.id);
              final trackable = st == RequestStatus.accepted ||
                  st == RequestStatus.onTheWay ||
                  st == RequestStatus.arrived;

              return FadeSlideIn.staggered(
                key: ValueKey(r.id),
                index: i,
                child: RequestCard(
                  request: r,
                  counterpart: r.providerName,
                  footer: _expiryFooter(r),
                  actions: [
                    if (trackable)
                      CardAction(
                        label: st == RequestStatus.onTheWay ? 'تتبّع الفني مباشرة' : 'الخريطة',
                        icon: Icons.map_rounded,
                        filled: true,
                        color: AppColors.violet,
                        onTap: () => _openMap(r),
                      ),
                    if (r.isChatOpen)
                      CardAction(
                        label: 'المحادثة والاتصال',
                        icon: Icons.chat_bubble_rounded,
                        onTap: () => _openChat(r),
                      ),
                    if (st == RequestStatus.newReq || st == RequestStatus.accepted)
                      CardAction(
                        label: 'إلغاء',
                        icon: Icons.close_rounded,
                        color: const Color(0xFFD2574F),
                        busy: busy,
                        onTap: () => _cancel(r),
                      ),
                    if (st == RequestStatus.completed && r.rating == null)
                      CardAction(
                        label: 'قيّم الخدمة',
                        icon: Icons.star_rounded,
                        filled: true,
                        color: AppColors.orange,
                        onTap: () => _showRatingDialog(r),
                      ),
                    if (st == RequestStatus.completed && r.rating != null)
                      CardAction(
                        label: 'تقييمك ${r.rating}★',
                        icon: Icons.check_circle_rounded,
                        color: const Color(0xFF3AA37F),
                        onTap: null,
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
