import 'package:flutter/material.dart';
import '../../core/ui/glyph.dart';

import '../../core/ui/app_colors.dart';
import '../../core/ui/widgets.dart';
import '../../data/models/service_catalog.dart';
import '../../data/models/service_request.dart';

String timeAgo(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'الآن';
  if (d.inMinutes < 60) return 'قبل ${d.inMinutes} د';
  if (d.inHours < 24) return 'قبل ${d.inHours} س';
  return 'قبل ${d.inDays} يوم';
}

const Map<String, String> _whenLabels = {
  'now': 'الآن',
  'today': 'اليوم',
  'tomorrow': 'غدًا',
  'week': 'هذا الأسبوع',
};

/// Shared card for both the customer's and the technician's request lists.
class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.request,
    required this.counterpart,
    required this.actions,
    this.footer,
  });

  final ServiceRequest request;

  /// Name of the other party (provider for customers, customer for providers).
  final String counterpart;
  final List<Widget> actions;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final st = r.effectiveStatus;
    final cs = Theme.of(context).colorScheme;
    final cat = ServiceCatalog.all.firstWhere(
      (c) => c.id == r.serviceId,
      orElse: () => ServiceCatalog.all.first,
    );
    final style = StatusStyle.of(st);
    final hint = Theme.of(context).hintColor;
    final showTimeline = const {
      RequestStatus.newReq,
      RequestStatus.accepted,
      RequestStatus.onTheWay,
      RequestStatus.arrived,
      RequestStatus.completed,
    }.contains(st);

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: style.color.withValues(alpha: .28)),
        boxShadow: [
          BoxShadow(
            color: style.color.withValues(alpha: .10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GradientBadge(
                gradient: AppColors.serviceGradient(r.serviceId),
                size: 48,
                radius: 15,
                child: AppGlyph('svc:${cat.id}', size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      counterpart.isEmpty ? cat.title : counterpart,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${cat.title} • ${_whenLabels[r.when] ?? r.when}'
                      '${r.createdAt == null ? '' : ' • ${timeAgo(r.createdAt)}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: hint, fontSize: 12),
                    ),
                  ],
                ),
              ),
              StatusPill(status: st, label: r.arabicStatusLabel),
            ],
          ),
          if (r.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(r.description, style: TextStyle(color: hint, height: 1.45)),
          ],
          if (showTimeline) ...[
            const SizedBox(height: 14),
            StatusTimeline(status: st),
          ],
          if (footer != null) ...[
            const SizedBox(height: 10),
            footer!,
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Small rounded action button used inside [RequestCard].
class CardAction extends StatelessWidget {
  const CardAction({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.filled = false,
    this.color,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool filled;
  final Color? color;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    final disabled = onTap == null || busy;
    return Opacity(
      opacity: onTap == null ? .5 : 1,
      child: Material(
        color: filled ? c : c.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: disabled ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: filled ? Colors.white : c,
                    ),
                  )
                else if (icon != null)
                  Icon(icon, size: 18, color: filled ? Colors.white : c),
                if (busy || icon != null) const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: filled ? Colors.white : c,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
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
