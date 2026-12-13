import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../utils/alert_helper.dart';
import '../utils/app_theme.dart';
import '../utils/location_helper.dart';
import '../utils/map_service.dart';
import '../widgets/map_widgets.dart';

class EmergencyServicesScreen extends StatefulWidget {
  const EmergencyServicesScreen({super.key});

  @override
  State<EmergencyServicesScreen> createState() =>
      _EmergencyServicesScreenState();
}

class _EmergencyServicesScreenState extends State<EmergencyServicesScreen>
    with TickerProviderStateMixin {
  static const _filters = <String, String?>{
    'All': null,
    'Police': 'Police Station',
    'Hospital': 'Hospital',
    'Pharmacy': 'Pharmacy',
  };

  final MapController _map = MapController();
  late final MapAnimator _animator = MapAnimator(this, _map);
  bool _mapReady = false;

  bool _loading = true;
  String? _error;
  List<EmergencyPlace> _places = [];
  LatLng? _me;
  int _radiusKm = 5;
  String _filter = 'All';
  EmergencyPlace? _selected;

  @override
  void dispose() {
    _animator.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _mapReady = false;
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
    });

    try {
      final pos = await LocationHelper.getCurrentLocation();
      _me = LatLng(pos.latitude, pos.longitude);

      List<EmergencyPlace> found = [];
      for (final km in [5, 10, 20]) {
        _radiusKm = km;
        found = await MapService.fetchNearby(_me!, radiusMeters: km * 1000);
        // Widen the search until all three kinds of help are found.
        if (found.map((p) => p.type).toSet().length == 3) break;
      }
      found.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      if (mounted) setState(() => _places = found);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<EmergencyPlace> get _filtered {
    final type = _filters[_filter];
    return type == null
        ? _places
        : _places.where((p) => p.type == type).toList();
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'Police Station':
        return Icons.local_police_rounded;
      case 'Hospital':
        return Icons.local_hospital_rounded;
      default:
        return Icons.local_pharmacy_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'Police Station':
        return AppColors.info;
      case 'Hospital':
        return AppColors.danger;
      default:
        return const Color(0xFF00897B);
    }
  }

  /// Number to dial for a place (null => no call button)
  String? _dialFor(EmergencyPlace p) {
    if (p.phone != null) return p.phone;
    if (p.type == 'Police Station') return '100';
    if (p.type == 'Hospital') return '108';
    return null;
  }

  void _select(EmergencyPlace p, {bool moveMap = true}) {
    setState(() => _selected = p);
    if (moveMap && _mapReady) {
      try {
        _animator.moveTo(LatLng(p.latitude, p.longitude), 16);
      } catch (_) {}
    }
  }

  Future<void> _directions(EmergencyPlace p) async {
    if (_me == null) return;
    final uri = Uri.parse(LocationHelper.directionsLink(
        _me!.latitude, _me!.longitude, p.latitude, p.longitude));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Help'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: Column(
        children: [
          _hotlines(),
          Expanded(
            child: _loading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: AppColors.primary),
                        SizedBox(height: 16),
                        Text('Finding help around you...',
                            style: TextStyle(color: AppColors.muted)),
                      ],
                    ),
                  )
                : _error != null
                    ? _errorView()
                    : _content(),
          ),
        ],
      ),
    );
  }

  Widget _hotlines() {
    const items = [
      ['112', 'Emergency'],
      ['100', 'Police'],
      ['108', 'Ambulance'],
      ['1091', 'Women Helpline'],
    ];
    return Container(
      color: Colors.white,
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) => ActionChip(
          backgroundColor: AppColors.primaryLight,
          side: BorderSide.none,
          avatar: const Icon(Icons.call, size: 16, color: AppColors.primary),
          label: Text('${items[i][0]} - ${items[i][1]}',
              style: const TextStyle(
                  color: AppColors.primaryDark, fontWeight: FontWeight.w700)),
          onPressed: () => AlertHelper.callNumber(items[i][0]),
        ),
      ),
    );
  }

  Widget _errorView() {
    final needsSettings = _error!.toLowerCase().contains('permission') ||
        _error!.toLowerCase().contains('disabled');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_off_rounded,
                size: 56, color: AppColors.muted),
            const SizedBox(height: 14),
            Text(_error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.ink, fontSize: 15)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ),
            if (needsSettings) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    if (_error!.toLowerCase().contains('disabled')) {
                      await Geolocator.openLocationSettings();
                    } else {
                      await Geolocator.openAppSettings();
                    }
                  },
                  icon: const Icon(Icons.settings),
                  label: const Text('Open settings'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _content() {
    final list = _filtered;
    return Column(
      children: [
        Expanded(flex: 5, child: _buildMap(list)),
        Expanded(
          flex: 6,
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black26, blurRadius: 14, offset: Offset(0, -3)),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Row(
                    children: [
                      Text('${list.length} places within $_radiusKm km',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15)),
                    ],
                  ),
                ),
                _nearestRow(),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: _filters.keys.map((f) {
                      final on = _filter == f;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f),
                          selected: on,
                          showCheckmark: false,
                          selectedColor: AppColors.primary,
                          backgroundColor: Colors.white,
                          labelStyle: TextStyle(
                              color: on ? Colors.white : AppColors.ink,
                              fontWeight: FontWeight.w600),
                          onSelected: (_) => setState(() {
                            _filter = f;
                            _selected = null;
                          }),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(
                  child: list.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _places.isEmpty
                                  ? 'No help places found nearby in the map data.\nUse the helpline numbers above in an emergency.'
                                  : 'Nothing under "$_filter" nearby.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: list.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) => _placeCard(list[i]),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One tap to the closest police, hospital and pharmacy.
  Widget _nearestRow() {
    const types = ['Police Station', 'Hospital', 'Pharmacy'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          for (final t in types)
            for (final p in _places.where((p) => p.type == t).take(1))
              Expanded(
                child: Card(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _select(p),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          Icon(_iconFor(t), color: _colorFor(t)),
                          Text('${p.distanceKm.toStringAsFixed(1)} km',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildMap(List<EmergencyPlace> list) {
    final markers = <Marker>[
      for (final p in list)
        Marker(
          point: LatLng(p.latitude, p.longitude),
          width: _selected == p ? 52 : 40,
          height: _selected == p ? 52 : 40,
          child: GestureDetector(
            onTap: () => _select(p, moveMap: false),
            child: Container(
              decoration: BoxDecoration(
                color: _colorFor(p.type),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 6),
                ],
              ),
              child: Icon(_iconFor(p.type), color: Colors.white, size: 20),
            ),
          ),
        ),
      Marker(point: _me!, width: 60, height: 60, child: const PulseDot()),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            interactionOptions: kMapInteraction,
            initialCenter: _me!,
            initialZoom: _radiusKm <= 5 ? 13.5 : (_radiusKm <= 10 ? 12.5 : 11.5),
            onMapReady: () => _mapReady = true,
          ),
          children: [
            osmTiles(),
            MarkerLayer(markers: markers),
          ],
        ),
        Positioned(
          right: 12,
          top: 12,
          child: FloatingActionButton.small(
            heroTag: 'recenter',
            backgroundColor: Colors.white,
            foregroundColor: AppColors.info,
            onPressed: () {
              if (_mapReady) {
                try {
                  _animator.moveTo(_me!, 14);
                } catch (_) {}
              }
            },
            child: const Icon(Icons.my_location),
          ),
        ),
        if (_selected != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 24,
            child: _selectedBanner(_selected!),
          ),
      ],
    );
  }

  Widget _selectedBanner(EmergencyPlace p) {
    final dial = _dialFor(p);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
      ),
      child: Row(
        children: [
          Icon(_iconFor(p.type), color: _colorFor(p.type)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${p.distanceKm.toStringAsFixed(1)} km away',
                    style: const TextStyle(
                        color: AppColors.muted, fontSize: 12)),
              ],
            ),
          ),
          if (dial != null)
            IconButton(
              icon: const Icon(Icons.call, color: AppColors.success),
              onPressed: () => AlertHelper.callNumber(dial),
            ),
          IconButton(
            icon: const Icon(Icons.directions, color: AppColors.primary),
            onPressed: () => _directions(p),
          ),
        ],
      ),
    );
  }

  Widget _placeCard(EmergencyPlace p) {
    final color = _colorFor(p.type);
    final dial = _dialFor(p);
    final selected = _selected == p;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _select(p),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade200,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              height: 46,
              width: 46,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(_iconFor(p.type), color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    '${p.type} • ${p.distanceKm.toStringAsFixed(1)} km away',
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (dial != null)
              IconButton(
                tooltip: 'Call',
                style: IconButton.styleFrom(
                    backgroundColor: AppColors.success.withOpacity(0.12)),
                icon: const Icon(Icons.call, color: AppColors.success, size: 20),
                onPressed: () => AlertHelper.callNumber(dial),
              ),
            IconButton(
              tooltip: 'Directions',
              style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary.withOpacity(0.12)),
              icon: const Icon(Icons.directions,
                  color: AppColors.primary, size: 20),
              onPressed: () => _directions(p),
            ),
          ],
        ),
      ),
    );
  }
}
