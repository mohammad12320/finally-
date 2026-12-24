import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/locale_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../data/models/service_request.dart';
import '../../data/repositories/request_repository.dart';

class MainShell extends StatefulWidget {
  final Widget homeTab;
  final Widget myRequestsTab;
  final Widget providerInboxTab;
  final Widget profileTab;

  const MainShell({
    super.key,
    required this.homeTab,
    required this.myRequestsTab,
    required this.providerInboxTab,
    required this.profileTab,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final _reqRepo = RequestRepository();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return widget.homeTab;

    Localizations.localeOf(context); // rebuild when the language changes

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('providers').doc(uid).snapshots(),
      builder: (context, provSnap) {
        final isProvider = provSnap.hasData && provSnap.data!.exists;
        final pages = <Widget>[
          widget.homeTab,
          widget.myRequestsTab,
          if (isProvider) widget.providerInboxTab,
          widget.profileTab,
        ];
        final safeIndex = _index >= pages.length ? 0 : _index;

        return Directionality(
          textDirection: LocaleController.isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            body: _TabTransition(
              index: safeIndex,
              child: IndexedStack(index: safeIndex, children: pages),
            ),
            bottomNavigationBar: StreamBuilder<List<ServiceRequest>>(
              stream: isProvider ? _reqRepo.watchProviderInbox(uid) : const Stream.empty(),
              builder: (context, reqSnap) {
                final newCount = (reqSnap.data ?? [])
                    .where((r) => r.effectiveStatus == RequestStatus.newReq)
                    .length;
                final items = <_NavItem>[
                  _NavItem(
                    icon: Icons.grid_view_outlined,
                    selectedIcon: Icons.grid_view_rounded,
                    label: tr('الخدمات', 'Services'),
                    colors: [AppColors.teal, AppColors.mint],
                  ),
                  _NavItem(
                    icon: Icons.receipt_long_outlined,
                    selectedIcon: Icons.receipt_long_rounded,
                    label: tr('طلباتي', 'Requests'),
                    colors: [AppColors.violet, AppColors.sky],
                  ),
                  if (isProvider)
                    _NavItem(
                      icon: Icons.work_outline_rounded,
                      selectedIcon: Icons.work_rounded,
                      label: tr('الواردة', 'Inbox'),
                      colors: const [AppColors.orange, AppColors.pink],
                      badge: newCount,
                    ),
                  _NavItem(
                    icon: Icons.person_outline_rounded,
                    selectedIcon: Icons.person_rounded,
                    label: tr('حسابي', 'Account'),
                    colors: [AppColors.sky, AppColors.violet],
                  ),
                ];
                return _FancyNavBar(
                  items: items,
                  selected: safeIndex,
                  onSelected: (i) {
                    if (i != safeIndex) Haptic.tap();
                    setState(() => _index = i);
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final List<Color> colors;
  final int badge;

  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.colors,
    this.badge = 0,
  });
}

/// Floating bottom bar: the selected item grows into a coloured pill.
class _FancyNavBar extends StatelessWidget {
  const _FancyNavBar({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<_NavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: dark ? Colors.white10 : const Color(0xFFE3ECEA)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .35 : .10),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                flex: i == selected ? 5 : 3,
                child: _NavButton(
                  item: items[i],
                  selected: i == selected,
                  onTap: () => onSelected(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    Widget icon = Icon(
      selected ? item.selectedIcon : item.icon,
      color: selected ? Colors.white : hint,
      size: 24,
    );
    if (item.badge > 0) {
      icon = Badge(label: Text('${item.badge}'), child: icon);
    }
    return Pressable(
      onTap: onTap,
      haptic: false,
      scale: .92,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        height: 52,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  colors: item.colors,
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                )
              : null,
          borderRadius: BorderRadius.circular(22),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: item.colors.first.withValues(alpha: .4),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              child: selected
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(start: 6),
                      child: Text(
                        item.label,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades/slides the visible tab in whenever the selected tab changes, while
/// the [IndexedStack] underneath keeps every tab's state alive.
class _TabTransition extends StatefulWidget {
  const _TabTransition({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_TabTransition> createState() => _TabTransitionState();
}

class _TabTransitionState extends State<_TabTransition> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    value: 1,
  );
  late final Animation<double> _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(covariant _TabTransition old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, .03), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
