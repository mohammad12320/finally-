import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/utils/geohash.dart';
import '../../data/models/service_catalog.dart';
import '../../core/utils/friendly_error.dart';

class CompleteProfileScreen extends StatefulWidget {
  final VoidCallback onCompleted;

  const CompleteProfileScreen({super.key, required this.onCompleted});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();

  bool _isProvider = false;
  String _selectedService = 'plumber';
  double? _lat;
  double? _lon;
  bool _locating = false;
  File? _verificationDoc;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _bioCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _detectLocation() async {
    setState(() => _locating = true);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        throw Exception('يرجى تفعيل صلاحية الموقع من الإعدادات');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lon = pos.longitude;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر تحديد الموقع. ${friendlyError(e)}')),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickDocument() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (picked != null) {
      setState(() => _verificationDoc = File(picked.path));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    if (_isProvider && (_lat == null || _lon == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى تحديد موقع تقديم الخدمة أولاً')),
      );
      return;
    }

    if (AppConfig.storageUploads && _isProvider && _verificationDoc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إرفاق صورة الهوية أو الرخصة للتوثيق')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final db = FirebaseFirestore.instance;

      String? docUrl;
      if (AppConfig.storageUploads && _isProvider && _verificationDoc != null) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('verification/$uid/id_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await ref.putFile(_verificationDoc!, SettableMetadata(contentType: 'image/jpeg'));
        docUrl = await ref.getDownloadURL();
      }

      final batch = db.batch();
      final userRef = db.collection('users').doc(uid);
      final userData = <String, dynamic>{
        'name': _nameCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'role': _isProvider ? 'provider' : 'client',
        'updatedAt': FieldValue.serverTimestamp(),
      };
      // Location is optional for customers and requested only after an
      // explicit tap. Providers need a service-area location to be listed.
      if (_lat != null && _lon != null) {
        userData['location'] = GeoPoint(_lat!, _lon!);
        userData['geohash'] = GeoHash.encode(_lat!, _lon!, precision: 9);
        userData['locationUpdatedAt'] = FieldValue.serverTimestamp();
      }
      batch.set(userRef, userData, SetOptions(merge: true));

      final privateRef = userRef.collection('private').doc('contact');
      batch.set(privateRef, {
        'phone': _phoneCtrl.text.trim(),
      }, SetOptions(merge: true));

      if (_isProvider) {
        final geohash = GeoHash.encode(_lat!, _lon!, precision: 9);
        final provRef = db.collection('providers').doc(uid);
        final existing = await provRef.get();
        if (existing.exists) {
          // Editing an existing provider: never touch verified / rating /
          // subscription fields (Firestore rules forbid it).
          final update = <String, dynamic>{
            'name': _nameCtrl.text.trim(),
            'service': _selectedService,
            'city': _cityCtrl.text.trim(),
            'bio': _bioCtrl.text.trim(),
            'location': GeoPoint(_lat!, _lon!),
            'geohash': geohash,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          if (docUrl != null) update['verificationDocUrl'] = docUrl;
          batch.update(provRef, update);
        } else {
          batch.set(provRef, {
            'name': _nameCtrl.text.trim(),
            'service': _selectedService,
            'city': _cityCtrl.text.trim(),
            'bio': _bioCtrl.text.trim(),
            'available': true,
            'verified': false,
            'verificationDocUrl': docUrl,
            'ratingSum': 0,
            'ratingCount': 0,
            'location': GeoPoint(_lat!, _lon!),
            'geohash': geohash,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      }

      await batch.commit();
      if (!mounted) return;
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر حفظ البيانات. ${friendlyError(e)}')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static const Map<String, IconData> _serviceIcons = {
    'ac_tech': Icons.ac_unit,
    'carpenter': Icons.carpenter,
    'blacksmith': Icons.hardware,
    'electrician': Icons.electrical_services,
    'mechanic': Icons.car_repair,
    'plumber': Icons.plumbing,
    'developer': Icons.code,
    'tutor': Icons.menu_book,
  };

  Widget _section(BuildContext context, String title, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(hint, style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إنشاء حسابك')),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text(
                'كيف تريد استخدام أنجز لي؟',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _RoleCard(
                      icon: Icons.search,
                      title: 'أبحث عن خدمة',
                      subtitle: 'اطلب فنياً موثّقاً',
                      selected: !_isProvider,
                      onTap: () => setState(() => _isProvider = false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _RoleCard(
                      icon: Icons.handyman,
                      title: 'أقدّم خدمة',
                      subtitle: 'استقبل طلبات العملاء',
                      selected: _isProvider,
                      onTap: () {
                        setState(() => _isProvider = true);
                        if (_lat == null) _detectLocation();
                      },
                    ),
                  ),
                ],
              ),
              _section(context, 'بياناتك'),
              TextFormField(
                controller: _nameCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'الاسم الكامل', prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل الاسم' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'رقم الهاتف', prefixIcon: Icon(Icons.phone_outlined)),
                validator: (v) => (v == null || v.trim().length < 8) ? 'أدخل رقم هاتف صحيح' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cityCtrl,
                decoration: const InputDecoration(labelText: 'المدينة', prefixIcon: Icon(Icons.location_city_outlined)),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل المدينة' : null,
              ),
              if (_isProvider) ...[
                _section(context, 'ما هو اختصاصك؟', hint: 'اختر الخدمة التي تقدّمها'),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    for (final s in ServiceCatalog.all)
                      _SpecialtyTile(
                        icon: _serviceIcons[s.id] ?? Icons.build,
                        label: s.title,
                        selected: _selectedService == s.id,
                        onTap: () => setState(() => _selectedService = s.id),
                      ),
                  ],
                ),
                _section(context, 'عن خبرتك'),
                TextFormField(
                  controller: _bioCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'نبذة مختصرة',
                    hintText: 'مثال: خبرة 8 سنوات في صيانة التمديدات الصحية',
                  ),
                  validator: (v) => (_isProvider && (v == null || v.trim().isEmpty)) ? 'أدخل نبذة مختصرة' : null,
                ),
                _section(context, 'التوثيق', hint: 'يظهر حسابك للعملاء بعد التحقق منه'),
                if (AppConfig.storageUploads)
                  OutlinedButton.icon(
                    onPressed: _pickDocument,
                    icon: Icon(_verificationDoc == null ? Icons.badge_outlined : Icons.check_circle),
                    label: Text(
                      _verificationDoc == null ? 'إرفاق صورة الهوية أو الرخصة' : 'تم إرفاق المستند',
                    ),
                  )
                else
                  const Text(
                    'سيتواصل معك فريقنا لتوثيق حسابك قبل ظهورك للعملاء.',
                    style: TextStyle(height: 1.5),
                  ),
              ],
              _section(
                context,
                _isProvider ? 'موقع عملك' : 'موقعك (اختياري)',
                hint: _isProvider
                    ? 'يستخدمه التطبيق ليصلك العملاء القريبون منك'
                    : 'يمكنك تحديده لاحقاً عند طلب الخدمة',
              ),
              OutlinedButton.icon(
                onPressed: _locating ? null : _detectLocation,
                icon: _locating
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(_lat == null ? Icons.my_location : Icons.check_circle),
                label: Text(_lat == null ? 'تحديد موقعي الحالي' : 'تم تحديد الموقع'),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_isProvider ? 'سجّل كمقدّم خدمة' : 'ابدأ'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        decoration: BoxDecoration(
          color: selected ? cs.primary.withValues(alpha: .10) : cs.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? cs.primary : cs.outlineVariant, width: selected ? 2 : 1),
        ),
        child: Column(
          children: [
            Icon(icon, size: 30, color: selected ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(height: 10),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecialtyTile extends StatelessWidget {
  const _SpecialtyTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? cs.primary.withValues(alpha: .12) : cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? cs.primary : cs.outlineVariant, width: selected ? 2 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 26, color: selected ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}
