import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/ui/glyph.dart';
import 'package:latlong2/latlong.dart';

import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../core/utils/friendly_error.dart';
import '../../data/models/service_catalog.dart';
import '../../data/repositories/provider_repository.dart';
import '../../data/repositories/request_repository.dart';
import '../maps/location_picker_screen.dart';

class CreateRequestScreen extends StatefulWidget {
  final ProviderItem provider;

  const CreateRequestScreen({super.key, required this.provider});

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _repo = RequestRepository();
  LatLng? _picked;
  String _when = 'now';
  bool _sending = false;

  static const _whenOptions = <String, String>{
    'now': 'الآن',
    'today': 'اليوم',
    'tomorrow': 'غدًا',
    'week': 'هذا الأسبوع',
  };

  @override
  void dispose() {
    _descCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickOnMap() async {
    Haptic.tap();
    final res = await Navigator.of(context).push<PickedLocation>(
      SmoothPageRoute<PickedLocation>(
        flat: true,
        builder: (_) => LocationPickerScreen(initial: _picked),
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _picked = LatLng(res.lat, res.lng);
      final addr = res.address;
      if (addr != null && addr.trim().length >= 5) {
        _addressCtrl.text = addr;
      }
    });
  }

  Widget _reviewRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: Text(label, style: TextStyle(color: Theme.of(context).hintColor)),
            ),
            Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700))),
          ],
        ),
      );

  /// Shows a summary so the customer can check the request before sending it.
  Future<void> _review() async {
    if (_sending) return;
    if (_addressCtrl.text.trim().length < 5) {
      showAppSnack(context, 'اكتب عنوان تنفيذ الخدمة أو حدّده على الخريطة', error: true);
      return;
    }
    final desc = _descCtrl.text.trim();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مراجعة الطلب',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                _reviewRow('المقدّم', widget.provider.name),
                _reviewRow('الموعد', _whenOptions[_when] ?? ''),
                _reviewRow('العنوان', _addressCtrl.text.trim()),
                if (desc.isNotEmpty) _reviewRow('الوصف', desc),
                const SizedBox(height: 16),
                GradientButton(
                  label: 'تأكيد وإرسال',
                  icon: Icons.check_rounded,
                  onPressed: () => Navigator.pop(ctx, true),
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('تعديل'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true && mounted) await _submit();
  }

  Future<void> _submit() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    if (_addressCtrl.text.trim().length < 5) {
      showAppSnack(context, 'اكتب عنوان تنفيذ الخدمة أو حدّده على الخريطة', error: true);
      return;
    }

    setState(() => _sending = true);
    try {
      final db = FirebaseFirestore.instance;
      final userDoc = await db.collection('users').doc(uid).get();
      final contactDoc =
          await db.collection('users').doc(uid).collection('private').doc('contact').get();

      final customerName = (userDoc.data()?['name'] ?? 'عميل') as String;
      final customerPhone = (contactDoc.data()?['phone'] ?? '') as String;

      await _repo.createRequest(
        customerId: uid,
        customerName: customerName,
        customerPhone: customerPhone,
        providerId: widget.provider.id,
        providerName: widget.provider.name,
        serviceId: widget.provider.service,
        when: _when,
        description: _descCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        lat: _picked?.latitude,
        lng: _picked?.longitude,
      );

      if (!mounted) return;
      Confetti.burst(context);
      showAppSnack(context, 'تم إرسال الطلب بنجاح');
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, 'تعذّر إرسال الطلب. ${friendlyError(e)}', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final cs = Theme.of(context).colorScheme;
    final cat = ServiceCatalog.all.firstWhere(
      (c) => c.id == p.service,
      orElse: () => ServiceCatalog.all.first,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تفاصيل الطلب')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            FadeSlideIn(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: AppColors.serviceGradient(p.service),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .25),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: AppGlyph('svc:${cat.id}', size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            p.distanceKm == null
                                ? '${cat.title} • ${p.city}'
                                : '${cat.title} • ${p.city} • ${p.distanceKm!.toStringAsFixed(1)} كم',
                            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FadeSlideIn.staggered(
              index: 1,
              child: const Text('متى تحتاج الخدمة؟',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            const SizedBox(height: 10),
            FadeSlideIn.staggered(
              index: 2,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in _whenOptions.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: _when == e.key,
                      showCheckmark: false,
                      onSelected: (_) {
                        Haptic.tap();
                        setState(() => _when = e.key);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FadeSlideIn.staggered(
              index: 3,
              child: TextField(
                controller: _descCtrl,
                maxLines: 3,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'وصف المشكلة أو المطلوب',
                  hintText: 'مثال: تسريب ماء تحت المغسلة...',
                ),
              ),
            ),
            const SizedBox(height: 8),
            FadeSlideIn.staggered(
              index: 4,
              child: Pressable(
                onTap: _sending ? null : _pickOnMap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _picked == null
                        ? cs.primary.withValues(alpha: .08)
                        : AppColors.mint.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _picked == null
                          ? cs.primary.withValues(alpha: .35)
                          : AppColors.teal,
                      width: 1.4,
                    ),
                  ),
                  child: Row(
                    children: [
                      GradientBadge(
                        gradient: _picked == null ? AppColors.sunrise : AppColors.fresh,
                        size: 46,
                        radius: 14,
                        child: Icon(
                          _picked == null ? Icons.map_rounded : Icons.check_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _picked == null ? 'حدّد موقعك على الخريطة' : 'تم تحديد الموقع',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _picked == null
                                  ? 'موصى به: يتيح للفني الوصول إليك وتتبّعه مباشرة'
                                  : 'اضغط لتغيير النقطة',
                              style: TextStyle(
                                color: Theme.of(context).hintColor,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_left_rounded, color: cs.primary),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FadeSlideIn.staggered(
              index: 5,
              child: TextField(
                controller: _addressCtrl,
                maxLength: 300,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'العنوان (مطلوب)',
                  hintText: 'المنطقة، الشارع، المبنى، رقم الشقة',
                  helperText: 'يظهر للفني بعد قبول الطلب فقط',
                ),
              ),
            ),
            const SizedBox(height: 12),
            FadeSlideIn.staggered(
              index: 6,
              child: GradientButton(
                label: 'تأكيد وإرسال الطلب',
                icon: Icons.send_rounded,
                busy: _sending,
                onPressed: _review,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
