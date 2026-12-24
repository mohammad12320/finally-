import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/repositories/subscription_repository.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final _repo = SubscriptionRepository();
  final _refCtrl = TextEditingController();
  XFile? _picked;
  bool _busy = false;

  @override
  void dispose() {
    _refCtrl.dispose();
    super.dispose();
  }

  String _contentType(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return 'image/png';
    if (p.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pick() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1800, imageQuality: 85);
    if (f != null) setState(() => _picked = f);
  }

  Future<void> _submit() async {
    final ref = _refCtrl.text.trim();
    if (ref.length < 4) return _msg('أدخل رقم العملية أو مرجع التحويل (4 أحرف على الأقل)');
    if (_picked == null) return _msg('أرفق صورة إيصال الدفع');
    setState(() => _busy = true);
    try {
      await _repo.submitPayment(
        proof: File(_picked!.path),
        contentType: _contentType(_picked!.path),
        reference: ref,
      );
      if (!mounted) return;
      setState(() {
        _picked = null;
        _refCtrl.clear();
      });
      _msg('تم إرسال الإيصال للمراجعة');
    } on FirebaseFunctionsException catch (e) {
      _msg(e.code == 'already-exists' ? 'لديك إيصال قيد المراجعة بالفعل' : (e.message ?? 'تعذر إرسال الإيصال'));
    } catch (_) {
      _msg('تعذر رفع الإيصال، تحقق من الاتصال وحاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  String _statusLabel(String s) => switch (s) {
        'pending_review' => 'قيد المراجعة',
        'paid' => 'مقبول',
        'rejected' => 'مرفوض',
        _ => s,
      };

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('اشتراكي')),
        body: StreamBuilder<Map<String, dynamic>?>(
          stream: _repo.watchProvider(),
          builder: (context, provSnap) {
            final prov = provSnap.data;
            final status = (prov?['subscriptionStatus'] ?? 'none') as String;
            final ends = (prov?['subscriptionEndsAt'] as Timestamp?)?.toDate();
            final verified = prov?['verified'] == true;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatusCard(status: status, ends: ends, verified: verified),
                const SizedBox(height: 16),
                StreamBuilder<SubscriptionPlan?>(
                  stream: _repo.watchPlan(),
                  builder: (context, planSnap) {
                    final plan = planSnap.data;
                    if (plan == null || !plan.active) {
                      return const Card(
                        child: ListTile(
                          leading: Icon(Icons.info_outline),
                          title: Text('الاشتراك غير متاح حاليًا'),
                          subtitle: Text('لم يتم تحديد سعر الاشتراك بعد. حاول لاحقًا.'),
                        ),
                      );
                    }
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('الاشتراك الشهري: ${plan.price.toStringAsFixed(2)} ${plan.currency}',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            const Text('مدة الاشتراك 30 يومًا من تاريخ قبول الإيصال.'),
                            if (plan.paymentInstructions.isNotEmpty) ...[
                              const Divider(height: 24),
                              const Text('طريقة الدفع', style: TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              SelectableText(plan.paymentInstructions),
                            ],
                            const Divider(height: 24),
                            TextField(
                              controller: _refCtrl,
                              maxLength: 120,
                              decoration: const InputDecoration(
                                labelText: 'رقم العملية / مرجع التحويل',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : _pick,
                              icon: const Icon(Icons.attach_file),
                              label: Text(_picked == null ? 'إرفاق صورة الإيصال' : 'تغيير الصورة'),
                            ),
                            if (_picked != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(File(_picked!.path), height: 160, fit: BoxFit.cover),
                                ),
                              ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _busy ? null : _submit,
                              child: _busy
                                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Text('إرسال للمراجعة'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                Text('سجل المدفوعات', style: Theme.of(context).textTheme.titleMedium),
                StreamBuilder<List<PaymentRecord>>(
                  stream: _repo.watchPayments(),
                  builder: (context, snap) {
                    final items = snap.data ?? [];
                    if (items.isEmpty) {
                      return const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد مدفوعات بعد'));
                    }
                    return Column(
                      children: items
                          .map((p) => ListTile(
                                title: Text('${p.amount.toStringAsFixed(2)} ${p.currency} · ${_statusLabel(p.status)}'),
                                subtitle: Text([
                                  p.reference,
                                  if (p.status == 'rejected' && p.reviewNote.isNotEmpty) 'السبب: ${p.reviewNote}',
                                ].join('\n')),
                                isThreeLine: p.status == 'rejected' && p.reviewNote.isNotEmpty,
                              ))
                          .toList(),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status, required this.ends, required this.verified});
  final String status;
  final DateTime? ends;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final active = status == 'active' && ends != null && ends!.isAfter(DateTime.now());
    final String title;
    final String sub;
    if (active) {
      final left = ends!.difference(DateTime.now()).inDays;
      title = 'اشتراكك فعّال';
      sub = 'ينتهي في ${ends!.year}-${ends!.month.toString().padLeft(2, '0')}-${ends!.day.toString().padLeft(2, '0')} (متبقٍ $left يوم)'
          '${verified ? '' : '\nملفك بانتظار التحقق الإداري ولن يظهر للعملاء قبله.'}';
    } else if (status == 'expired') {
      title = 'انتهى اشتراكك';
      sub = 'لن يظهر ملفك للعملاء حتى تجدد الاشتراك.';
    } else {
      title = 'لا يوجد اشتراك فعّال';
      sub = 'اشترك لتظهر للعملاء وتستقبل الطلبات.';
    }
    return Card(
      color: active ? Colors.green.shade50 : Colors.orange.shade50,
      child: ListTile(
        leading: Icon(active ? Icons.verified : Icons.warning_amber_rounded,
            color: active ? Colors.green : Colors.orange),
        title: Text(title),
        subtitle: Text(sub),
      ),
    );
  }
}
