import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../core/utils/friendly_error.dart';
import '../../data/models/service_request.dart';
import '../../data/repositories/provider_repository.dart';
import '../../data/repositories/request_repository.dart';
import '../chat/request_chat_screen.dart';
import '../maps/live_tracking_service.dart';
import '../maps/request_tracking_screen.dart';
import '../requests/request_actions.dart';
import '../requests/request_card.dart';
import '../subscription/subscription_expiry_banner.dart';

class ProviderInboxTab extends StatefulWidget {
  const ProviderInboxTab({super.key});

  @override
  State<ProviderInboxTab> createState() => _ProviderInboxTabState();
}

class _ProviderInboxTabState extends State<ProviderInboxTab> {
  final RequestRepository _reqRepo = RequestRepository();
  final ProviderRepository _provRepo = ProviderRepository();
  final Set<String> _busy = <String>{};
  final Set<String> _resumeTried = <String>{};

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _run(String id, Future<void> Function() job) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await job();
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _accept(ServiceRequest r) {
    return _run(r.id, () async {
      final contact = await FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection('private')
          .doc('contact')
          .get();
      final phone = (contact.data()?['phone'] ?? '') as String;
      await _reqRepo.acceptRequest(requestId: r.id, providerPhone: phone);
      Haptic.success();
      if (mounted) showAppSnack(context, 'تم قبول الطلب');
    });
  }

  Future<void> _decline(ServiceRequest r) {
    return _run(r.id, () => _reqRepo.updateStatus(r.id, RequestStatus.declined));
  }

  Future<void> _advance(ServiceRequest r) {
    return _run(r.id, () async {
      await RequestActions.advance(context, r);
    });
  }

  Future<void> _toggleAvailability(bool v) async {
    try {
      await _provRepo.setAvailability(_uid, v);
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), error: true);
    }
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

  /// After an app restart, continue sharing the location for a trip in progress.
  void _resumeTracking(List<ServiceRequest> list) {
    for (final r in list) {
      if (r.effectiveStatus == RequestStatus.onTheWay &&
          !LiveTrackingService.instance.isTracking(r.id) &&
          _resumeTried.add(r.id)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          LiveTrackingService.instance.start(r.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الطلبات الواردة'),
        actions: [
          ValueListenableBuilder<String?>(
            valueListenable: LiveTrackingService.instance.active,
            builder: (context, id, _) => id == null
                ? const SizedBox.shrink()
                : const Tooltip(
                    message: 'يتم مشاركة موقعك مع العميل',
                    child: PulseDot(color: AppColors.violet, size: 8),
                  ),
          ),
          StreamBuilder<bool>(
            stream: _provRepo.watchAvailability(_uid),
            builder: (context, snap) {
              final avail = snap.data ?? true;
              return Row(
                children: [
                  Text(
                    avail ? 'متاح' : 'غير متاح',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: avail ? const Color(0xFF3AA37F) : Theme.of(context).hintColor,
                    ),
                  ),
                  Switch(value: avail, onChanged: _toggleAvailability),
                ],
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          const SubscriptionExpiryBanner(),
          Expanded(child: StreamBuilder<List<ServiceRequest>>(
        stream: _reqRepo.watchProviderInbox(_uid),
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
              emoji: '📭',
              title: 'لا توجد طلبات واردة حاليًا',
              subtitle: 'ابقَ متاحاً وسيصلك إشعار فور وصول طلب جديد.',
            );
          }
          _resumeTracking(list);

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (context, i) {
              final r = list[i];
              final st = r.effectiveStatus;
              final busy = _busy.contains(r.id);
              final step = RequestActions.nextStep(st);

              return FadeSlideIn.staggered(
                key: ValueKey(r.id),
                index: i,
                child: RequestCard(
                  request: r,
                  counterpart: r.customerName,
                  actions: [
                    if (st == RequestStatus.newReq) ...[
                      CardAction(
                        label: 'قبول',
                        icon: Icons.check_rounded,
                        filled: true,
                        busy: busy,
                        onTap: () => _accept(r),
                      ),
                      CardAction(
                        label: 'رفض',
                        icon: Icons.close_rounded,
                        color: const Color(0xFFD2574F),
                        onTap: busy ? null : () => _decline(r),
                      ),
                    ],
                    if (step != null)
                      CardAction(
                        label: step.label,
                        icon: step.icon,
                        filled: true,
                        color: step.next == RequestStatus.completed
                            ? const Color(0xFF3AA37F)
                            : null,
                        busy: busy,
                        onTap: () => _advance(r),
                      ),
                    if (r.isLive)
                      CardAction(
                        label: 'الخريطة',
                        icon: Icons.map_rounded,
                        color: AppColors.violet,
                        onTap: () => _openMap(r),
                      ),
                    if (r.isChatOpen)
                      CardAction(
                        label: 'المحادثة',
                        icon: Icons.chat_bubble_rounded,
                        onTap: () => _openChat(r),
                      ),
                  ],
                ),
              );
            },
          );
        },
      )),
        ],
      ),
    );
  }
}
