import 'package:flutter/material.dart';

const Map<String, IconData> _serviceIcons = {
  'ac_tech': Icons.ac_unit,
  'carpenter': Icons.carpenter,
  'blacksmith': Icons.hardware,
  'electrician': Icons.electrical_services,
  'mechanic': Icons.car_repair,
  'plumber': Icons.plumbing,
  'developer': Icons.code,
  'tutor': Icons.menu_book,
};

/// Icon for a service category id.
IconData serviceIcon(String id) =>
    _serviceIcons[id] ?? Icons.build_circle_outlined;

// Emoji (without the U+FE0F variation selector) -> professional icon.
const Map<String, IconData> _glyphIcons = {
  '📡': Icons.sensors,
  '💬': Icons.chat_bubble_outline,
  '🗺': Icons.map_outlined,
  '📭': Icons.inbox_outlined,
  '🔍': Icons.search,
  '🧰': Icons.handyman,
  '📍': Icons.location_on,
  '🛠': Icons.handyman,
  '🏠': Icons.home_rounded,
};

/// Shows an icon instead of an emoji.
/// - 'svc:<serviceId>' shows that service's icon.
/// - a known emoji is mapped to an icon.
/// - anything else falls back to plain text.
class AppGlyph extends StatelessWidget {
  const AppGlyph(this.glyph, {super.key, this.size = 24, this.color});

  final String glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (glyph.startsWith('svc:')) {
      return Icon(serviceIcon(glyph.substring(4)), size: size, color: color);
    }
    final icon = _glyphIcons[glyph.replaceAll('\uFE0F', '')];
    if (icon != null) return Icon(icon, size: size, color: color);
    return Text(glyph, style: TextStyle(fontSize: size, color: color));
  }
}
