import 'package:flutter/material.dart';
import '../../core/ui/glyph.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

/// Default camera target when nothing else is known (Dubai).
const LatLng kDefaultMapCenter = LatLng(25.2048, 55.2708);

/// OpenStreetMap standard tiles (free, no API key). See docs/MAPS_SETUP_AR.md
/// for the usage policy and how to switch to another tile server.
const String kTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const String kTileUserAgent = 'com.anjezli.anjezli_app';

/// Base map layer; tiles are recoloured automatically in dark mode.
TileLayer osmTileLayer({required bool dark}) {
  return TileLayer(
    urlTemplate: kTileUrl,
    userAgentPackageName: kTileUserAgent,
    maxNativeZoom: 19,
    tileBuilder: dark ? darkModeTileBuilder : null,
  );
}

/// Attribution is required by the OpenStreetMap licence (ODbL).
Widget osmAttribution() {
  return RichAttributionWidget(
    alignment: AttributionAlignment.bottomLeft,
    showFlutterMapAttribution: false,
    attributions: [
      TextSourceAttribution(
        '© OpenStreetMap contributors',
        onTap: () => launchUrl(
          Uri.parse('https://www.openstreetmap.org/copyright'),
          mode: LaunchMode.externalApplication,
        ),
      ),
    ],
  );
}

class MapLinks {
  MapLinks._();

  /// Opens turn-by-turn directions in the installed maps app (or browser).
  static Future<bool> directions(double lat, double lng) {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$lat,$lng',
      'travelmode': 'driving',
    });
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Searches a free-text address.
  static Future<bool> search(String query) {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Shows a point on the map.
  static Future<bool> pin(double lat, double lng) {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$lat,$lng',
    });
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Smallest box containing every point (null when [points] is empty).
LatLngBounds? boundsOf(Iterable<LatLng> points) {
  final list = points.toList();
  if (list.isEmpty) return null;
  return LatLngBounds.fromPoints(list);
}

/// Moves the camera so all [points] are visible. Call it only once the map is
/// ready (inside `MapOptions.onMapReady` or later). Never throws.
void fitMapTo(
  MapController controller,
  List<LatLng> points, {
  double padding = 90,
  EdgeInsets? insets,
  double singlePointZoom = 15.5,
}) {
  if (points.isEmpty) return;
  try {
    final first = points.first;
    final same = points.every(
      (p) => p.latitude == first.latitude && p.longitude == first.longitude,
    );
    if (points.length == 1 || same) {
      controller.move(first, singlePointZoom);
      return;
    }
    controller.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: insets ?? EdgeInsets.all(padding),
        maxZoom: 17,
      ),
    );
  } catch (_) {
    // Controller not attached yet or map disposed: ignore.
  }
}

bool isValidPoint(double lat, double lng) {
  if (lat.isNaN || lng.isNaN) return false;
  if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return false;
  // (0,0) is the "unset" placeholder used by older profiles.
  return !(lat == 0 && lng == 0);
}

/// Smoothly glides the camera to a new centre/zoom (flutter_map has no built in
/// animation). Create it in a State that uses [TickerProviderStateMixin].
class MapAnimator {
  MapAnimator(this._vsync);

  final TickerProvider _vsync;
  AnimationController? _controller;

  void animateTo(MapController map, LatLng dest, {double? zoom}) {
    _controller?.dispose();
    final MapCamera cam;
    try {
      cam = map.camera;
    } catch (_) {
      return;
    }
    final startLat = cam.center.latitude;
    final startLng = cam.center.longitude;
    final startZoom = cam.zoom;
    final endZoom = zoom ?? startZoom;

    final c = AnimationController(
      vsync: _vsync,
      duration: const Duration(milliseconds: 650),
    );
    _controller = c;
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOutCubic);
    c.addListener(() {
      final t = curve.value;
      try {
        map.move(
          LatLng(
            startLat + (dest.latitude - startLat) * t,
            startLng + (dest.longitude - startLng) * t,
          ),
          startZoom + (endZoom - startZoom) * t,
        );
      } catch (_) {
        c.stop();
      }
    });
    c.forward();
  }

  void dispose() {
    _controller?.dispose();
    _controller = null;
  }
}

/// Round pin used on the map: coloured disc with an emoji and a small tip.
class PinMarker extends StatelessWidget {
  const PinMarker({
    super.key,
    required this.color,
    required this.label,
    this.selected = false,
    this.dimmed = false,
  });

  final Color color;
  final String label;
  final bool selected;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final size = selected ? 46.0 : 38.0;
    return Opacity(
      opacity: dimmed ? .6 : 1,
      child: AnimatedScale(
        scale: selected ? 1.12 : 1,
        duration: const Duration(milliseconds: 220),
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child:
                  AppGlyph(label, size: selected ? 22 : 18, color: Colors.white),
            ),
            Icon(Icons.arrow_drop_down_rounded, color: color, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Blue "you are here" dot.
class MyLocationDot extends StatelessWidget {
  const MyLocationDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2F80ED),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2F80ED).withValues(alpha: .45),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}
