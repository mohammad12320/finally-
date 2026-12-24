import 'package:flutter/material.dart';

/// بريد الدعم الذي يظهر في صفحات الشروط والخصوصية.
/// يُمرَّر وقت البناء عبر متغيّر GitHub باسم SUPPORT_EMAIL (Settings > Variables).
/// إن كان فارغاً يُخفى السطر.
const String kSupportEmail = String.fromEnvironment('SUPPORT_EMAIL');

class _Section {
  final String title;
  final String body;
  const _Section(this.title, this.body);
}

class LegalScreen extends StatelessWidget {
  final String title;
  final List<_Section> _sections;

  const LegalScreen._(this.title, this._sections);

  factory LegalScreen.terms() => const LegalScreen._('شروط الاستخدام', _terms);
  factory LegalScreen.privacy() => const LegalScreen._('سياسة الخصوصية', _privacy);

  static const List<_Section> _terms = [
    _Section('1. عن التطبيق',
        'أنجز لي منصة تربط العملاء بمقدّمي الخدمات المنزلية والمهنية. نحن وسيط تقني، والاتفاق على الخدمة والسعر يتم بين العميل ومقدّم الخدمة مباشرة.'),
    _Section('2. الحساب',
        'أنت مسؤول عن صحة بياناتك وعن أي نشاط يتم عبر حسابك. يجب أن يكون عمرك 18 سنة على الأقل لاستخدام التطبيق.'),
    _Section('3. مقدّمو الخدمة',
        'يخضع مقدّم الخدمة لمراجعة وثائقه من إدارة التطبيق قبل ظهوره للعملاء، ويحتاج إلى اشتراك فعّال ليستقبل الطلبات. التوثيق لا يُعدّ ضماناً لجودة الخدمة.'),
    _Section('4. الطلبات والمحادثة',
        'تنتهي مهلة الطلب الجديد إذا لم يرد عليه المزوّد. يُمنع استخدام المحادثة للإساءة أو الاحتيال أو مشاركة محتوى مخالف، ويحق للإدارة إيقاف الحساب عند المخالفة.'),
    _Section('5. الاشتراكات والمدفوعات',
        'اشتراك مقدّم الخدمة شهري ويُفعّل بعد مراجعة إيصال الدفع من الإدارة. الاشتراك غير قابل للاسترداد بعد التفعيل إلا بقرار من الإدارة.'),
    _Section('6. المسؤولية',
        'لا نتحمل مسؤولية الأضرار الناتجة عن تنفيذ الخدمة أو عدم تنفيذها. ننصحك بالاتفاق على التفاصيل والسعر قبل بدء العمل.'),
    _Section('7. التعديل والإيقاف',
        'قد نحدّث هذه الشروط من وقت لآخر، وسنطلب موافقتك عند أي تغيير جوهري. يمكنك حذف حسابك في أي وقت من صفحة حسابي.'),
  ];

  static const List<_Section> _privacy = [
    _Section('البيانات التي نجمعها',
        'الاسم، رقم الهاتف، المدينة، وموقعك عند السماح به. لمقدّمي الخدمة: صورة الهوية أو الرخصة وموقع تقديم الخدمة وإيصالات الدفع.'),
    _Section('كيف نستخدمها',
        'لعرض مقدّمي الخدمة القريبين منك، وتنفيذ طلباتك، وإرسال الإشعارات، وتوثيق المزوّدين، ومراجعة الاشتراكات ومنع الاحتيال.'),
    _Section('الموقع',
        'الموقع اختياري للعميل ولا نطلبه تلقائياً. يُحفظ موقعك في ملفك الخاص ولا يظهر لأي مستخدم آخر. موقع مقدّم الخدمة هو موقع تقديم الخدمة ويظهر للبحث.'),
    _Section('رقم الهاتف',
        'لا يُشارك رقمك مع الطرف الآخر إلا بعد قبول الطلب، ولغرض تنفيذ هذا الطلب فقط.'),
    _Section('وثائق الهوية والإيصالات',
        'تُحفظ في مساحة خاصة ولا يطّلع عليها إلا أنت وفريق الإدارة المخوّل.'),
    _Section('حذف البيانات',
        'عند حذف حسابك من صفحة حسابي نحذف بياناتك وطلباتك وملف المزوّد. قد نحتفظ بسجلات الدفع للمدة التي يفرضها القانون.'),
    _Section('الأمان',
        'نستخدم خدمات Google Firebase مع قواعد وصول صارمة. لا نبيع بياناتك لأي جهة.'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            for (final s in _sections) ...[
              const SizedBox(height: 16),
              Text(s.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(s.body, style: TextStyle(height: 1.7, color: colors.onSurfaceVariant)),
            ],
            if (kSupportEmail.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text('للتواصل: $kSupportEmail', style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 22),
            Text('آخر تحديث: ديسمبر 2026',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
