import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/app_theme.dart';
import '../utils/location_helper.dart';
import '../widgets/map_widgets.dart';

class LiveLocationScreen extends StatefulWidget {
  const LiveLocationScreen({super.key});

  @override
  State<LiveLocationScreen> createState() => _LiveLocationScreenState();
}

class _LiveLocationScreenState extends State<LiveLocationScreen>
    with TickerProviderStateMixin {
  final MapController _map = MapController();
  late final MapAnimator _animator = MapAnimator(this, _map);
  StreamSubscription<Position>? _sub;

  // Only the marker and card rebuild on GPS updates, not the whole map.
  final ValueNotifier<Position?> _pos = ValueNotifier(null);
  bool _mapReady = false;
  bool _follow = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      await LocationHelper.ensureReady();
      // 1. Show the map at once with the last saved fix.
      final last = await LocationHelper.lastKnown();
      if (!mounted) return;
      if (last != null) _update(last);
      // 2. Then listen for live updates.
      await _sub?.cancel();
      _sub = LocationHelper.watchLocation().listen(_update, onError: (_) {
        if (mounted) setState(() => _error = 'Location signal lost.');
      });
      if (_pos.value == null) {
        final now = await LocationHelper.getCurrentLocation();
        if (mounted) _update(now);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _update(Position p) {
    if (!mounted) return;
    final first = _pos.value == null;
    // Ignore weak GPS jumps once we already have a fix.
    if (!first && p.accuracy > 60) return;
    _pos.value = p;
    if (first) {
      setState(() {});
    } else if (_follow && _mapReady) {
      _animator.moveTo(LatLng(p.latitude, p.longitude), _map.camera.zoom);
    }
  }

  Future<void> _share() async {
    final p = _pos.value;
    if (p == null) return;
    final link = LocationHelper.googleMapsLink(p.latitude, p.longitude);
    final uri = Uri(
      scheme: 'sms',
      queryParameters: {'body': 'Emergency! My location right now: $link'},
    );
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _animator.dispose();
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _pos.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Live Location')),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: p != null
            ? _mapView(p)
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_error == null) ...const [
                        SizedBox(width: 80, height: 80, child: PulseDot()),
                        SizedBox(height: 12),
                        Text('Finding your location…'),
                      ] else ...[
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                            onPressed: _start, child: const Text('Try again')),
                        TextButton(
                          onPressed: Geolocator.openLocationSettings,
                          child: const Text('Open location settings'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _mapView(Position first) {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: LatLng(first.latitude, first.longitude),
                  initialZoom: 16.5,
                  interactionOptions: kMapInteraction,
                  onMapReady: () => _mapReady = true,
                  onPositionChanged: (_, byUser) {
                    if (byUser && _follow) setState(() => _follow = false);
                  },
                ),
                children: [
                  osmTiles(),
                  ValueListenableBuilder<Position?>(
                    valueListenable: _pos,
                    builder: (_, p, __) => MarkerLayer(markers: [
                      Marker(
                        point: LatLng(p!.latitude, p.longitude),
                        width: 60,
                        height: 60,
                        child: const PulseDot(),
                      ),
                    ]),
                  ),
                ],
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: FloatingActionButton(
                  backgroundColor: Colors.white,
                  foregroundColor: _follow ? AppColors.info : AppColors.muted,
                  onPressed: () {
                    setState(() => _follow = true);
                    final p = _pos.value!;
                    _animator.moveTo(LatLng(p.latitude, p.longitude), 16.5);
                  },
                  child: const Icon(Icons.my_location),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<Position?>(
                  valueListenable: _pos,
                  builder: (_, p, __) => Text(
                    'Accurate to about ${p!.accuracy.round()} m',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _share,
                    icon: const Icon(Icons.share),
                    label: const Text('Share my location'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
