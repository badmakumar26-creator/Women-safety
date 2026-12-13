import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../utils/app_theme.dart';

/// No map rotation: stops the map spinning when pinching.
const kMapInteraction =
    InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate);

TileLayer osmTiles() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.womensafety.app',
    );

/// Glides the camera instead of jumping.
class MapAnimator {
  MapAnimator(TickerProvider vsync, this.map)
      : _c = AnimationController(
            vsync: vsync, duration: const Duration(milliseconds: 700));

  final MapController map;
  final AnimationController _c;
  VoidCallback? _tick;

  void moveTo(LatLng target, double zoom) {
    _c.stop();
    if (_tick != null) _c.removeListener(_tick!);
    final from = map.camera.center;
    final fromZoom = map.camera.zoom;
    _tick = () {
      final t = Curves.easeInOutCubic.transform(_c.value);
      try {
      map.move(
        LatLng(from.latitude + (target.latitude - from.latitude) * t,
            from.longitude + (target.longitude - from.longitude) * t),
        fromZoom + (zoom - fromZoom) * t,
      );
      } catch (_) {}
    };
    _c.addListener(_tick!);
    _c.forward(from: 0);
  }

  void dispose() => _c.dispose();
}

/// "You are here" dot with a soft pulse.
class PulseDot extends StatefulWidget {
  const PulseDot({super.key});
  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 20 + 36 * _c.value,
            height: 20 + 36 * _c.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.info.withOpacity(0.3 * (1 - _c.value)),
            ),
          ),
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: AppColors.info,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
            ),
          ),
        ],
      ),
    );
  }
}
