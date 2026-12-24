import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../core/utils/friendly_error.dart';
import '../../data/models/service_request.dart';
import '../../data/repositories/request_repository.dart';
import '../maps/map_utils.dart';
import '../maps/request_tracking_screen.dart';

class RequestChatScreen extends StatefulWidget {
  final ServiceRequest request;

  const RequestChatScreen({super.key, required this.request});

  @override
  State<RequestChatScreen> createState() => _RequestChatScreenState();
}

class _RequestChatScreenState extends State<RequestChatScreen> {
  final RequestRepository _repo = RequestRepository();
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late ServiceRequest _req = widget.request;
  StreamSubscription<ServiceRequest?>? _reqSub;
  String? _otherPhone;
  Map<String, dynamic>? _address;
  int _lastCount = 0;
  bool _sending = false;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  bool get _isCustomer => _uid == _req.customerId;

  @override
  void initState() {
    super.initState();
    _loadOtherPhone();
    _loadAddress();
    // Keep the screen in sync if the status changes while the chat is open.
    _reqSub = _repo.watchRequest(widget.request.id).listen(
      (r) {
        if (r == null || !mounted) return;
        final wasLive = _req.isLive;
        setState(() => _req = r);
        if (!wasLive && r.isLive) {
          _loadOtherPhone();
          _loadAddress();
        }
      },
      onError: (Object _) {},
    );
  }

  @override
  void dispose() {
    _reqSub?.cancel();
    _msgCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadAddress() async {
    if (!_req.isLive) return;
    final address = await _repo.fetchAddress(_req.id);
    if (mounted) setState(() => _address = address);
  }

  Future<void> _loadOtherPhone() async {
    if (!_req.isLive) return;
    final phone = await _repo.fetchSharedPhone(_req.id, isProviderPhone: _isCustomer);
    if (mounted) setState(() => _otherPhone = phone);
  }

  void _openMap() {
    if (_req.isLive) {
      Navigator.of(context).push(
        SmoothPageRoute<void>(flat: true, builder: (_) => RequestTrackingScreen(request: _req)),
      );
      return;
    }
    final a = _address;
    if (a == null) return;
    final lat = (a['lat'] as num?)?.toDouble();
    final lng = (a['lng'] as num?)?.toDouble();
    if (lat != null && lng != null) {
      MapLinks.pin(lat, lng);
    } else {
      MapLinks.search('${a['address']}');
    }
  }

  Future<void> _send([String? preset]) async {
    final txt = (preset ?? _msgCtrl.text).trim();
    if (txt.isEmpty || _uid.isEmpty || _sending) return;
    if (preset == null) _msgCtrl.clear();
    setState(() => _sending = true);
    try {
      await _repo.sendMessage(requestId: _req.id, senderId: _uid, text: txt);
      Haptic.light();
    } catch (e) {
      if (preset == null) _msgCtrl.text = txt;
      if (mounted) showAppSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _report() async {
    final ctrl = TextEditingController();
    final targetId = _isCustomer ? _req.providerId : _req.customerId;
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الإبلاغ عن مشكلة'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'اكتب تفاصيل البلاغ...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().length < 3) {
                Navigator.pop(ctx, false);
                return;
              }
              try {
                await _repo.submitReport(
                  reporterId: _uid,
                  targetId: targetId,
                  requestId: _req.id,
                  reason: ctrl.text,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) Navigator.pop(ctx, false);
                if (mounted) showAppSnack(context, friendlyError(e), error: true);
              }
            },
            child: const Text('إرسال البلاغ'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (sent == true && mounted) showAppSnack(context, 'تم إرسال البلاغ، شكراً لك');
  }

  Future<void> _call() async {
    final phone = _otherPhone;
    if (phone == null || phone.isEmpty) return;
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!ok && mounted) showAppSnack(context, 'تعذّر فتح تطبيق الاتصال', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final otherName = _isCustomer ? _req.providerName : _req.customerName;
    final quick = _isCustomer
        ? const ['أنا بانتظارك', 'ممكن تتصل فيني؟', 'شكراً']
        : const ['في الطريق إليك', 'أحتاج تفاصيل أكثر', 'وصلت'];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(otherName),
          actions: [
            if (_otherPhone != null && _otherPhone!.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.call_rounded),
                tooltip: 'اتصال مباشر',
                onPressed: _call,
              ),
            IconButton(
              icon: const Icon(Icons.flag_outlined),
              tooltip: 'إبلاغ',
              onPressed: _report,
            ),
          ],
        ),
        body: Column(
          children: [
            if (_address != null)
              FadeSlideIn(
                offset: const Offset(0, -16),
                child: Pressable(
                  onTap: _openMap,
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: AppColors.aurora,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_rounded, color: Colors.white),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${_address!['address']}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Text(
                          'الخريطة',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        const Icon(Icons.chevron_left_rounded, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _repo.watchMessages(_req.id),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return EmptyState(
                      emoji: '📡',
                      title: 'تعذّر تحميل الرسائل',
                      subtitle: friendlyError(snap.error!),
                    );
                  }
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) {
                    return const EmptyState(
                      emoji: '💬',
                      title: 'ابدأ المحادثة',
                      subtitle: 'نسّق تفاصيل الخدمة مع الطرف الآخر.',
                    );
                  }
                  if (docs.length != _lastCount) {
                    _lastCount = docs.length;
                    _scrollToEnd();
                  }
                  return ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: docs.length,
                    itemBuilder: (context, i) {
                      final d = docs[i].data();
                      final isMe = d['senderId'] == _uid;
                      final bubble = Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * .76,
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: isMe ? AppColors.brand : null,
                          color: isMe ? null : (dark ? const Color(0xFF223940) : Colors.white),
                          borderRadius: BorderRadiusDirectional.only(
                            topStart: const Radius.circular(18),
                            topEnd: const Radius.circular(18),
                            bottomStart: Radius.circular(isMe ? 4 : 18),
                            bottomEnd: Radius.circular(isMe ? 18 : 4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: .06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          (d['text'] ?? '') as String,
                          style: TextStyle(
                            color: isMe ? Colors.white : cs.onSurface,
                            height: 1.4,
                          ),
                        ),
                      );
                      return Align(
                        alignment: isMe
                            ? AlignmentDirectional.centerStart
                            : AlignmentDirectional.centerEnd,
                        child: i == docs.length - 1
                            ? FadeSlideIn(offset: const Offset(0, 14), child: bubble)
                            : bubble,
                      );
                    },
                  );
                },
              ),
            ),
            if (_req.isChatOpen) ...[
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final q in quick)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ActionChip(label: Text(q), onPressed: () => _send(q)),
                      ),
                  ],
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _msgCtrl,
                          maxLength: 1000,
                          buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                              null,
                          decoration: const InputDecoration(hintText: 'اكتب رسالتك...'),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Pressable(
                        onTap: _sending ? null : _send,
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                            gradient: AppColors.brand,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.send_rounded, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else
              const SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('المحادثة مغلقة لهذه الحالة'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
