import 'dart:async';
import '../services/locale_controller.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'glyph.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'motion.dart';

/// Wraps [child] so it tilts toward the finger on press (Metro-style tile feel).
class TiltTile extends StatefulWidget {
  const TiltTile({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<TiltTile> createState() => _TiltTileState();
}

class _TiltTileState extends State<TiltTile> {
  Offset _tilt = Offset.zero;
  bool _down = false;

  void _press(TapDownDetails d) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final s = box.size;
    final dx = ((d.localPosition.dx / s.width) - .5) * 2;
    final dy = ((d.localPosition.dy / s.height) - .5) * 2;
    setState(() {
      _tilt = Offset(dx.clamp(-1.0, 1.0), dy.clamp(-1.0, 1.0));
      _down = true;
    });
  }

  void _release() {
    if (_down && mounted) setState(() => _down = false);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? _press : null,
      onTapCancel: enabled ? _release : null,
      onTapUp: enabled ? (_) => _release() : null,
      onTap: enabled
          ? () {
              Haptic.tap();
              widget.onTap!();
            }
          : null,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: _down ? 1 : 0),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: widget.child,
        builder: (context, t, child) {
          final m = Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(-_tilt.dy * .16 * t)
            ..rotateY(_tilt.dx * .16 * t)
            ..scale(1.0 - .04 * t, 1.0 - .04 * t, 1.0);
          return Transform(
              alignment: Alignment.center, transform: m, child: child);
        },
      ),
    );
  }
}

/// Turnstile-style entrance: the tile swings in from its edge, staggered.
class TileEntrance extends StatefulWidget {
  const TileEntrance({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<TileEntrance> createState() => _TileEntranceState();
}

class _TileEntranceState extends State<TileEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final Animation<double> _a =
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: 70 * math.min(widget.index, 9)),
        () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (context, child) {
        final t = _a.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.centerRight,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0011)
              ..rotateY((1 - t) * .75)
              ..setTranslationRaw(0.0, 18.0 * (1 - t), 0.0),
            child: child,
          ),
        );
      },
    );
  }
}

/// Bold flat-colour service tile (soft Metro look). [wide] tiles span the row.
class ServiceTile extends StatelessWidget {
  const ServiceTile({
    super.key,
    required this.serviceId,
    required this.title,
    required this.emoji,
    required this.onTap,
    this.wide = false,
    this.index = 0,
  });

  final String serviceId;
  final String title;
  final String emoji;
  final VoidCallback onTap;
  final bool wide;
  final int index;

  String get _photoPath => 'assets/images/services/$serviceId.jpg';

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Set<String>>(
      future: _ServicePhotos.load(),
      builder: (context, snap) =>
          _buildTile(context, snap.data?.contains(_photoPath) ?? false),
    );
  }

  Widget _buildTile(BuildContext context, bool hasPhoto) {
    final cols = AppColors.serviceColors(serviceId);
    final a = cols.first;
    final b = cols.last;
    final height = wide ? 104.0 : 148.0;

    return TileEntrance(
      index: index,
      child: TiltTile(
        onTap: onTap,
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [a, b],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: b.withValues(alpha: .38),
                blurRadius: 18,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Stack(
            children: [
              if (hasPhoto) ...[
                Positioned.fill(
                  child: Image.asset(_photoPath, fit: BoxFit.cover, cacheWidth: 800),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x1A000000), Color(0xB8000000)],
                      ),
                    ),
                  ),
                ),
              ],
              // Huge faded emoji as a watermark (hidden when a photo exists).
              if (!hasPhoto)
              Positioned(
                left: -14,
                bottom: -26,
                child: Transform.rotate(
                  angle: -.2,
                  child: AppGlyph(
                    'svc:$serviceId',
                    size: wide ? 104 : 112,
                    color: Colors.white.withValues(alpha: .20),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: wide
                    ? Row(
                        children: [
                          hasPhoto ? const SizedBox.shrink() : AppGlyph('svc:$serviceId', size: 38, color: Colors.white),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tr('اطلب الآن', 'Order now'),
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_back_rounded,
                              color: Colors.white70),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          hasPhoto ? const SizedBox.shrink() : AppGlyph('svc:$serviceId', size: 36, color: Colors.white),
                          const Spacer(),
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Finds which service photos exist in assets/images/services/ (cached).
class _ServicePhotos {
  static Future<Set<String>>? _future;

  static Future<Set<String>> load() => _future ??=
      AssetManifest.loadFromAssetBundle(rootBundle)
          .then((m) => m.listAssets().toSet())
          .catchError((Object _) => <String>{});
}

/// One message of a [LiveTile].
class LiveFace {
  final String emoji;
  final String title;
  final String subtitle;
  const LiveFace(
      {required this.emoji, required this.title, required this.subtitle});
}

/// Tile that flips between several messages every few seconds.
class LiveTile extends StatefulWidget {
  const LiveTile({
    super.key,
    required this.faces,
    required this.onTap,
    this.gradient = AppColors.brand,
    this.interval = const Duration(seconds: 4),
  });

  final List<LiveFace> faces;
  final VoidCallback onTap;
  final Gradient gradient;
  final Duration interval;

  @override
  State<LiveTile> createState() => _LiveTileState();
}

class _LiveTileState extends State<LiveTile> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted && widget.faces.length > 1) {
        setState(() => _i = (_i + 1) % widget.faces.length);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _flip(Widget child, Animation<double> anim) {
    final rot = Tween<double>(begin: math.pi / 2, end: 0).animate(
      CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: rot,
      child: child,
      builder: (context, c) => Opacity(
        opacity: anim.value.clamp(0.0, 1.0),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0018)
            ..rotateX(rot.value),
          child: c,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.faces.isEmpty) return const SizedBox.shrink();
    final face = widget.faces[_i % widget.faces.length];
    return TiltTile(
      onTap: widget.onTap,
      child: Container(
        height: 96,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: AppColors.teal.withValues(alpha: .35),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 650),
          transitionBuilder: _flip,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.center,
            children: [...previous, if (current != null) current],
          ),
          child: Row(
            key: ValueKey<int>(_i),
            children: [
              AppGlyph(face.emoji, size: 38, color: Colors.white),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      face.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      face.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12.5, height: 1.35),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_back_rounded, color: Colors.white70),
            ],
          ),
        ),
      ),
    );
  }
}
