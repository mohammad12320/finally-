import '../../core/services/locale_controller.dart';

class ServiceCategory {
  final String id;
  final String titleAr;
  final String titleEn;
  String get title => tr(titleAr, titleEn);
  final String emoji;
  final int basePrice;

  const ServiceCategory({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.emoji,
    required this.basePrice,
  });
}

class ServiceCatalog {
  static const List<ServiceCategory> all = [
    ServiceCategory(id: 'ac_tech', titleAr: 'فني تبريد وتكييف', titleEn: 'AC & cooling', emoji: '❄️', basePrice: 80),
    ServiceCategory(id: 'carpenter', titleAr: 'نجّار', titleEn: 'Carpenter', emoji: '🪚', basePrice: 100),
    ServiceCategory(id: 'blacksmith', titleAr: 'حدّاد', titleEn: 'Blacksmith', emoji: '⚒️', basePrice: 90),
    ServiceCategory(id: 'electrician', titleAr: 'فني كهرباء وصيانة', titleEn: 'Electrician', emoji: '🛠️', basePrice: 70),
    ServiceCategory(id: 'mechanic', titleAr: 'ميكانيكي', titleEn: 'Mechanic', emoji: '🚗', basePrice: 120),
    ServiceCategory(id: 'plumber', titleAr: 'سبّاك', titleEn: 'Plumber', emoji: '🚰', basePrice: 80),
    ServiceCategory(id: 'developer', titleAr: 'مبرمج', titleEn: 'Developer', emoji: '💻', basePrice: 250),
    ServiceCategory(id: 'tutor', titleAr: 'مدرّس خصوصي', titleEn: 'Private tutor', emoji: '📚', basePrice: 100),
  ];

  static String titleOf(String id) {
    return all.firstWhere((e) => e.id == id, orElse: () => all.first).title;
  }
}
