import 'package:flutter/material.dart';
import 'glyph.dart';

import '../../data/models/service_request.dart';
import 'app_colors.dart';
import 'motion.dart';

/// Colour/icon pair for each request status.
class StatusStyle {
  final Color color;
  final IconData icon;
  const StatusStyle(this.color, this.icon);

  static StatusStyle of(RequestStatus s) {
    switch (s) {
      case RequestStatus.newReq:
        return const StatusStyle(AppColors.orange, Icons.hourglass_top_rounded);
      case RequestStatus.accepted:
        return const StatusStyle(AppColors.teal, Icons.check_circle_rounded);
      case RequestStatus.declined:
        return const StatusStyle(Color(0xFFD2574F), Icons.cancel_rounded);
      case RequestStatus.onTheWay:
        return const StatusStyle(
            AppColors.violet, Icons.directions_car_rounded);
      case RequestStatus.arrived:
        return const StatusStyle(AppColors.sky, Icons.place_rounded);
      case RequestStatus.completed:
        return const StatusStyle(Color(0xFF3AA37F), Icons.verified_rounded);
      case RequestStatus.cancelled:
        return const StatusStyle(Color(0xFF8A97A6), Icons.block_rounded);
      case RequestStatus.expired:
        return const StatusStyle(Color(0xFF8A97A6), Icons.timer_off_rounded);
    }
  }
}

/// Rounded status chip with an icon.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, required this.label});
  final RequestStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final st = StatusStyle.of(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: st.color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(st.icon, size: 15, color: st.color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
                color: st.color, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Horizontal progress through the life of a request.
class StatusTimeline extends StatelessWidget {
  const StatusTimeline({super.key, required this.status});
  final RequestStatus status;

  static const _steps = <RequestStatus>[
    RequestStatus.newReq,
    RequestStatus.accepted,
    RequestStatus.onTheWay,
    RequestStatus.arrived,
    RequestStatus.completed,
  ];
  static const _labels = ['أُرسل', 'مقبول', 'بالطريق', 'وصل', 'تم'];

  @override
  Widget build(BuildContext context) {
    final idx = _steps.indexOf(status);
    if (idx < 0) return const SizedBox.shrink();
    final off = Theme.of(context).brightness == Brightness.dark
        ? Colors.white24
        : const Color(0xFFD9E3E1);
    return Column(
      children: [
        Row(
          children: List.generate(_steps.length * 2 - 1, (i) {
            if (i.isOdd) {
              final done = (i ~/ 2) < idx;
              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 500),
                  height: 4,
                  decoration: BoxDecoration(
                    color: done ? AppColors.teal : off,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }
            final n = i ~/ 2;
            final done = n <= idx;
            final current = n == idx;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              width: current ? 20 : 14,
              height: current ? 20 : 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? AppColors.teal : off,
                boxShadow: current
                    ? [
                        BoxShadow(
                          color: AppColors.teal.withValues(alpha: .45),
                          blurRadius: 10,
                        )
                      ]
                    : null,
              ),
              child: done
                  ? Icon(Icons.check_rounded,
                      size: current ? 13 : 10, color: Colors.white)
                  : null,
            );
          }),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < _labels.length; i++)
              Text(
                _labels[i],
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: i == idx ? FontWeight.w800 : FontWeight.w500,
                  color:
                      i <= idx ? AppColors.teal : Theme.of(context).hintColor,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Friendly empty state with a floating emoji.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.emoji,
    required this.title,
    this.subtitle,
    this.action,
  });
  final String emoji;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: FadeSlideIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Floaty(
                  child: AppGlyph(emoji,
                      size: 64, color: Theme.of(context).colorScheme.primary)),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Theme.of(context).hintColor, height: 1.5),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded gradient icon tile.
class GradientBadge extends StatelessWidget {
  const GradientBadge({
    super.key,
    required this.gradient,
    required this.child,
    this.size = 52,
    this.radius = 16,
  });
  final Gradient gradient;
  final Widget child;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: (gradient is LinearGradient
                    ? (gradient as LinearGradient).colors.first
                    : AppColors.teal)
                .withValues(alpha: .35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Gradient call-to-action button with press animation and a busy state.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gradient = AppColors.brand,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Gradient gradient;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: onPressed == null ? .5 : 1,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.teal.withValues(alpha: .35),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: busy
                ? const SizedBox(
                    key: ValueKey('busy'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white),
                  )
                : Row(
                    key: const ValueKey('label'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

void showAppSnack(BuildContext context, String message, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(
            error
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: error ? const Color(0xFFFF8A8A) : AppColors.mint,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}
