import 'package:flutter/material.dart';

/// Calm, low-saturation palette tuned for long viewing: a teal/navy core,
/// muted accents, and service colours that all share a similar lightness so
/// white text stays readable (>= 4.5:1 contrast) and no colour shouts.
class AppColors {
  AppColors._();

  static const Color navy = Color(0xFF12303F);
  static const Color teal = Color(0xFF0E7C86);
  static const Color tealDeep = Color(0xFF0A646C);
  static const Color mint = Color(0xFF5CCFB0);
  static const Color violet = Color(0xFF6B62B8);
  static const Color pink = Color(0xFFD9667A);
  static const Color orange = Color(0xFFD9863F);
  static const Color sun = Color(0xFFE3B341);
  static const Color sky = Color(0xFF4C9BD1);

  static const LinearGradient brand = LinearGradient(
    colors: [Color(0xFF12303F), Color(0xFF0E6F78), Color(0xFF1B9A94)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient sunrise = LinearGradient(
    colors: [Color(0xFFD9863F), Color(0xFFCF6A7A)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient aurora = LinearGradient(
    colors: [Color(0xFF6B62B8), Color(0xFF4C9BD1)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient fresh = LinearGradient(
    colors: [Color(0xFF1E8F80), Color(0xFF5CCFB0)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// Two-tone colours per service id (falls back to the brand teal).
  /// Every pair keeps >= 4.5:1 contrast with white text.
  static List<Color> serviceColors(String serviceId) {
    switch (serviceId) {
      case 'ac_tech':
        return const [Color(0xFF27789C), Color(0xFF1F6688)];
      case 'carpenter':
        return const [Color(0xFF9A6A3A), Color(0xFF7E5430)];
      case 'blacksmith':
        return const [Color(0xFF56677D), Color(0xFF435268)];
      case 'electrician':
        return const [Color(0xFF9C6A0C), Color(0xFF8A5D0B)];
      case 'mechanic':
        return const [Color(0xFFB04A44), Color(0xFF923A36)];
      case 'plumber':
        return const [Color(0xFF2D6AAE), Color(0xFF22548E)];
      case 'developer':
        return const [Color(0xFF6458AE), Color(0xFF4F4590)];
      case 'tutor':
        return const [Color(0xFF278070), Color(0xFF1F7566)];
      default:
        return const [Color(0xFF1B7F86), Color(0xFF146A70)];
    }
  }

  static LinearGradient serviceGradient(String serviceId) {
    final c = serviceColors(serviceId);
    return LinearGradient(
      colors: c,
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
    );
  }
}
