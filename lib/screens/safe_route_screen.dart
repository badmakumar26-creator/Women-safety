import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../utils/app_theme.dart';
import '../utils/location_helper.dart';
import '../utils/map_service.dart';
import '../widgets/map_widgets.dart';

class SafeRouteScreen extends StatefulWidget {
  const SafeRouteScreen({super.key});

  @override
  State<SafeRouteScreen> createState() => _SafeRouteScreenState();
}

class _SafeRouteScreenState extends State<SafeRouteScreen>
    with TickerProviderStateMixin {
  static const _myLocationText = 'Your current location';

  final _srcCtrl = TextEditingController();
  final _dstCtrl = TextEditingController();
  final _srcFocus = FocusNode();
  final _dstFocus = FocusNode();
  final MapController _map = MapController();
  late final MapAnimator _animator = MapAnimator(this, _map);
  bool _mapReady = false;

  LatLng? _src, _dst, _me;

  // autocomplete
  Timer? _debounce;
  bool _activeIsSource = false;
  bool _searching = false;
  bool _noResults = false;
  List<PlaceSuggestion> _suggestions = [];

  // routes
  bool _loading = false;
  String? _error;
  List<RouteResult> _routes = [];
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _loadMe();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _animator.dispose();
    _srcCtrl.dispose();
    _dstCtrl.dispose();
    _srcFocus.dispose();
    _dstFocus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Current location
  // ---------------------------------------------------------------------------
  Future<void> _loadMe() async {
    try {
      final p = await LocationHelper.getCurrentLocation();
      if (!mounted) return;
      _me = LatLng(p.latitude, p.longitude);
      if (_src == null && _srcCtrl.text.isEmpty) {
        _src = _me;
        _srcCtrl.text = _myLocationText;
      }
      setState(() {});
      _moveMap(_me!, 14.5);
    } catch (_) {
      // user can still type a starting point
    }
  }

  void _useMyLocation() {
    if (_me == null) {
      _loadMe();
      return;
    }
    _srcCtrl.text = _myLocationText;
    _src = _me;
    _clearSuggestions();
    FocusScope.of(context).unfocus();
    setState(() {});
    if (_dst != null) _findRoutes();
  }

  void _moveMap(LatLng p, double zoom) {
    if (!_mapReady) return;
    try {
      _animator.moveTo(p, zoom);
    } catch (_) {}
  }

  void _fitSelected() {
    if (!_mapReady || _routes.isEmpty) return;
    try {
      _map.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(_routes[_selected].points),
        padding: const EdgeInsets.all(44),
      ));
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Autocomplete
  // ---------------------------------------------------------------------------
  void _clearSuggestions() {
    _debounce?.cancel();
    _suggestions = [];
    _searching = false;
    _noResults = false;
  }

  void _onChanged(String value, bool isSource) {
    _activeIsSource = isSource;
    if (isSource) {
      _src = null;
    } else {
      _dst = null;
    }
    _debounce?.cancel();

    final q = value.trim();
    if (q.length < 3) {
      setState(() {
        _suggestions = [];
        _searching = false;
        _noResults = false;
      });
      return;
    }

    setState(() {
      _searching = true;
      _noResults = false;
    });

    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final results = await MapService.searchPlaces(q, near: _me);
      if (!mounted) return;
      final currentText = (isSource ? _srcCtrl : _dstCtrl).text.trim();
      if (_activeIsSource != isSource || currentText != q) return; // stale
      setState(() {
        _suggestions = results;
        _searching = false;
        _noResults = results.isEmpty;
      });
    });
  }

  void _pick(PlaceSuggestion s) {
    if (_activeIsSource) {
      _srcCtrl.text = s.title;
      _src = s.point;
    } else {
      _dstCtrl.text = s.title;
      _dst = s.point;
    }
    _clearSuggestions();
    setState(() {});

    if (_src != null && _dst != null) {
      FocusScope.of(context).unfocus();
      _findRoutes();
    } else if (_dst == null) {
      _dstFocus.requestFocus();
    } else {
      _srcFocus.requestFocus();
    }
  }

  void _swap() {
    final t = _srcCtrl.text;
    _srcCtrl.text = _dstCtrl.text;
    _dstCtrl.text = t;
    final p = _src;
    _src = _dst;
    _dst = p;
    _clearSuggestions();
    setState(() {});
    if (_src != null && _dst != null) _findRoutes();
  }

  /// Long-press on the map to choose an exact destination.
  void _pinDestination(LatLng p) {
    _dstCtrl.text = 'Pinned on map';
    _dst = p;
    _clearSuggestions();
    setState(() {});
    if (_src != null) _findRoutes();
  }

  // ---------------------------------------------------------------------------
  // Find routes + safety score
  // ---------------------------------------------------------------------------
  Future<void> _findRoutes() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _routes = [];
      _clearSuggestions();
    });

    try {
      if (_srcCtrl.text.trim().isEmpty) _src ??= _me;
      if (_src == null) {
        throw Exception('Choose the starting point from the list.');
      }
      if (_dst == null) {
        throw Exception('Choose the destination from the list, or long-press it on the map.');
      }

      final routes = await MapService.getRoutes(_src!, _dst!);

      // Safety scan: police / hospital / pharmacy along the routes
      List<EmergencyPlace> help = [];
      bool scanned = true;
      try {
        final all = routes.expand((r) => r.points).toList();
        help = await MapService.fetchAlong(all);
      } catch (_) {
        scanned = false;
      }

      if (scanned) {
        for (final r in routes) {
          MapService.scoreRoute(r, help);
        }
        routes.sort((a, b) => b.score.compareTo(a.score));
      } else {
        routes.sort((a, b) => a.durationMin.compareTo(b.durationMin));
        for (final r in routes) {
          r.notes = 'Safety data is unavailable right now. Showing routes by speed.';
        }
      }

      // Labels
      int fastest = 0;
      for (int i = 0; i < routes.length; i++) {
        if (routes[i].durationMin < routes[fastest].durationMin) fastest = i;
      }
      int alt = 1;
      for (int i = 0; i < routes.length; i++) {
        if (routes.length == 1) {
          routes[i].label = 'Only route found';
        } else if (scanned && i == 0) {
          routes[i].label = fastest == 0 ? 'Safest & Fastest' : 'Safest Route';
        } else if (i == fastest) {
          routes[i].label = 'Fastest Route';
        } else {
          routes[i].label = 'Alternative ${alt++}';
        }
      }

      if (!mounted) return;
      setState(() {
        _routes = routes;
        _selected = 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitSelected());
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _scoreColor(int s) {
    if (s >= 80) return AppColors.success;
    if (s >= 60) return AppColors.warning;
    return AppColors.danger;
  }

  Future<void> _navigate(RouteResult r) async {
    if (_src == null || _dst == null) return;
    // Pass 3 points of the chosen route so Google Maps does not pick another.
    final via = [1, 2, 3].map((q) {
      final p = r.points[(r.points.length - 1) * q ~/ 4];
      return [p.latitude, p.longitude];
    }).toList();
    final uri = Uri.parse(LocationHelper.directionsLink(
        _src!.latitude, _src!.longitude, _dst!.latitude, _dst!.longitude,
        via: via));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final showSuggestions = _searching || _suggestions.isNotEmpty || _noResults;

    return Scaffold(
      appBar: AppBar(title: const Text('Safe Route Finder')),
      body: Column(
        children: [
          _buildInputCard(),
          Expanded(
            child: showSuggestions ? _buildSuggestions() : _buildMapAndResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildInputCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                TextField(
                  controller: _srcCtrl,
                  focusNode: _srcFocus,
                  textInputAction: TextInputAction.next,
                  onTap: () => _activeIsSource = true,
                  onChanged: (v) => _onChanged(v, true),
                  decoration: InputDecoration(
                    hintText: 'Starting point',
                    isDense: true,
                    prefixIcon: const Icon(Icons.trip_origin,
                        color: AppColors.info, size: 20),
                    suffixIcon: IconButton(
                      tooltip: 'Use my current location',
                      icon: const Icon(Icons.my_location,
                          color: AppColors.info, size: 20),
                      onPressed: _useMyLocation,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _dstCtrl,
                  focusNode: _dstFocus,
                  textInputAction: TextInputAction.search,
                  onTap: () => _activeIsSource = false,
                  onChanged: (v) {
                    _onChanged(v, false);
                  },
                  onSubmitted: (_) {
                    if (_dst != null) _findRoutes();
                  },
                  decoration: InputDecoration(
                    hintText: 'Where do you want to go safely?',
                    isDense: true,
                    prefixIcon: const Icon(Icons.location_on,
                        color: AppColors.primary, size: 22),
                    suffixIcon: _dstCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () {
                              _dstCtrl.clear();
                              _dst = null;
                              _clearSuggestions();
                              setState(() {
                                _routes = [];
                                _error = null;
                              });
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Swap',
            icon: const Icon(Icons.swap_vert_rounded, color: AppColors.primary),
            onPressed: _swap,
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          if (_searching)
            const LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
          if (_noResults && !_searching)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Column(
                children: [
                  Icon(Icons.search_off, size: 40, color: AppColors.muted),
                  SizedBox(height: 8),
                  Text('No places found. Try a different name.',
                      style: TextStyle(color: AppColors.muted)),
                ],
              ),
            ),
          Expanded(
            child: ListView.separated(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: _suggestions.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: Colors.grey.shade200),
              itemBuilder: (_, i) {
                final s = _suggestions[i];
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(Icons.place, color: AppColors.primary),
                  ),
                  title: Text(s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: s.subtitle.isEmpty
                      ? null
                      : Text(s.subtitle,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => _pick(s),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapAndResults() {
    final hasPanel = _loading || _error != null || _routes.isNotEmpty;
    return Column(
      children: [
        Expanded(flex: 5, child: _buildMap()),
        if (hasPanel) Expanded(flex: 5, child: _buildPanel()),
        if (!hasPanel)
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, color: AppColors.primary),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Type a destination - we compare routes and rank them by how close they stay to police stations, hospitals & pharmacies.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMap() {
    final center = _me ?? const LatLng(20.5937, 78.9629);
    final polylines = <Polyline>[];
    for (int i = 0; i < _routes.length; i++) {
      if (i == _selected) continue;
      polylines.add(Polyline(
        points: _routes[i].points,
        strokeWidth: 5,
        color: Colors.grey.shade500.withOpacity(0.8),
      ));
    }
    if (_routes.isNotEmpty) {
      polylines.add(Polyline(
        points: _routes[_selected].points,
        strokeWidth: 6,
        color: AppColors.primary,
        borderStrokeWidth: 2,
        borderColor: Colors.white,
      ));
    }

    final markers = <Marker>[];
    if (_me != null) {
      markers.add(Marker(
          point: _me!, width: 60, height: 60, child: const PulseDot()));
    }
    if (_dst != null) {
      markers.add(Marker(
        point: _dst!,
        width: 44,
        height: 44,
        alignment: Alignment.topCenter,
        child: const Icon(Icons.location_on, color: AppColors.primary, size: 44),
      ));
    }

    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        interactionOptions: kMapInteraction,
        onLongPress: (_, p) => _pinDestination(p),
        initialCenter: center,
        initialZoom: _me != null ? 14.5 : 4,
        onMapReady: () {
          _mapReady = true;
          if (_me != null && _routes.isEmpty) _moveMap(_me!, 14.5);
        },
      ),
      children: [
        osmTiles(),
        PolylineLayer(polylines: polylines),
        MarkerLayer(markers: markers),
      ],
    );
  }

  Widget _buildPanel() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(color: Colors.black26, blurRadius: 14, offset: Offset(0, -3)),
        ],
      ),
      child: _loading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 14),
                  Text('Finding the safest routes...',
                      style: TextStyle(color: AppColors.muted)),
                ],
              ),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            color: AppColors.danger, size: 40),
                        const SizedBox(height: 10),
                        Text(_error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.ink)),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _findRoutes,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  itemCount: _routes.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    if (i == _routes.length) {
                      return const Text(
                        'Safety score is an estimate based on police stations, hospitals and pharmacies near each route. Always stay alert and use main roads at night.',
                        style: TextStyle(color: AppColors.muted, fontSize: 11.5),
                      );
                    }
                    return _routeCard(i);
                  },
                ),
    );
  }

  Widget _routeCard(int i) {
    final r = _routes[i];
    final selected = i == _selected;
    final hasScore = r.score >= 0;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        setState(() => _selected = i);
        _fitSelected();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade200,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(r.label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                if (hasScore)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _scoreColor(r.score).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.shield,
                            size: 14, color: _scoreColor(r.score)),
                        const SizedBox(width: 4),
                        Text('Safety ${r.score}/100',
                            style: TextStyle(
                                color: _scoreColor(r.score),
                                fontWeight: FontWeight.w800,
                                fontSize: 12)),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.route, size: 16, color: AppColors.muted),
                const SizedBox(width: 4),
                Text('${r.distanceKm.toStringAsFixed(1)} km',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 16),
                const Icon(Icons.timer_outlined,
                    size: 16, color: AppColors.muted),
                const SizedBox(width: 4),
                Text('${r.durationMin} min',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            if (r.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(r.notes,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ],
            if (selected) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(88, 46)),
                  onPressed: () => _navigate(r),
                  icon: const Icon(Icons.navigation_rounded),
                  label: const Text('Start in Google Maps'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
