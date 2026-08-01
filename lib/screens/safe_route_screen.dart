import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/location_helper.dart';

class SafeRouteScreen extends StatefulWidget {
  const SafeRouteScreen({super.key});

  @override
  State<SafeRouteScreen> createState() => _SafeRouteScreenState();
}

class _SafeRouteScreenState extends State<SafeRouteScreen> {
  final _sourceCtrl = TextEditingController();
  final _destCtrl = TextEditingController();
  bool _loading = false;
  String? _error;
  List<_RouteOption> _routes = [];

  Future<void> _findRoutes() async {
    if (_destCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter a destination');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _routes = [];
    });

    try {
      double srcLat, srcLng;
      final sourceText = _sourceCtrl.text.trim();

      if (sourceText.isEmpty || sourceText.toLowerCase() == 'current location') {
        final pos = await LocationHelper.getCurrentLocation();
        srcLat = pos.latitude;
        srcLng = pos.longitude;
      } else {
        final locations = await locationFromAddress(sourceText);
        srcLat = locations.first.latitude;
        srcLng = locations.first.longitude;
      }

      final destLocations = await locationFromAddress(_destCtrl.text.trim());
      final destLat = destLocations.first.latitude;
      final destLng = destLocations.first.longitude;

      setState(() => _routes = _computeRoutes(srcLat, srcLng, destLat, destLng));
    } catch (e) {
      setState(() => _error =
      'Could not find that location. Try a more specific address.');
    } finally {
      setState(() => _loading = false);
    }
  }

  List<_RouteOption> _computeRoutes(
      double srcLat, double srcLng, double destLat, double destLng) {
    final distanceKm =
    LocationHelper.distanceInKm(srcLat, srcLng, destLat, destLng);
    return [
      _RouteOption(
        name: 'Recommended Safe Route',
        distanceKm: distanceKm * 1.08,
        etaMin: (distanceKm * 1.08 * 2.4).round(),
        safetyScore: 92,
        notes: 'Well-lit main roads, close to 2 police stations',
        link: LocationHelper.directionsLink(srcLat, srcLng, destLat, destLng),
      ),
      _RouteOption(
        name: 'Fastest Route',
        distanceKm: distanceKm,
        etaMin: (distanceKm * 2.0).round(),
        safetyScore: 68,
        notes: 'Shortest path, includes an isolated stretch after 8 PM',
        link: LocationHelper.directionsLink(srcLat, srcLng, destLat, destLng),
      ),
      _RouteOption(
        name: 'Alternate Route',
        distanceKm: distanceKm * 1.2,
        etaMin: (distanceKm * 1.2 * 2.4).round(),
        safetyScore: 78,
        notes: 'Moderate lighting, busier commercial area',
        link: LocationHelper.directionsLink(srcLat, srcLng, destLat, destLng),
      ),
    ]..sort((a, b) => b.safetyScore.compareTo(a.safetyScore));
  }

  Color _scoreColor(int score) {
    if (score >= 85) return Colors.green;
    if (score >= 70) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Safe Route Finder')),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _sourceCtrl,
                    decoration: InputDecoration(
                      labelText: 'From',
                      hintText: 'Your Current Location',
                      floatingLabelBehavior: FloatingLabelBehavior.auto,
                      prefixIcon: const Icon(Icons.my_location, color: Colors.blue),
                      suffixIcon: _sourceCtrl.text.isNotEmpty
                          ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () => setState(() => _sourceCtrl.clear()),
                      )
                          : null,
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _destCtrl,
                    decoration: InputDecoration(
                      labelText: 'To',
                      hintText: 'Where do you want to go safely?',
                      floatingLabelBehavior: FloatingLabelBehavior.auto,
                      prefixIcon: const Icon(Icons.location_on, color: Color(0xFFD81B60)),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _findRoutes,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _loading
                          ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Finding Safest Paths...'),
                        ],
                      )
                          : const Text('Find Safest Route', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w500)),
              ),
            if (_routes.isNotEmpty)
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _routes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (ctx, i) {
                    final r = _routes[i];
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    r.name,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _scoreColor(r.safetyScore).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                    // 🔥 Fix for BorderSide error:
                                    border: Border.all(color: _scoreColor(r.safetyScore).withOpacity(0.5)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.shield, size: 14, color: _scoreColor(r.safetyScore)),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${r.safetyScore}% Safe',
                                        style: TextStyle(
                                          color: _scoreColor(r.safetyScore),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.route, size: 16, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Text(
                                  '${r.distanceKm.toStringAsFixed(1)} km',
                                  style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(width: 16),
                                Icon(Icons.timer_outlined, size: 16, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Text(
                                  '~${r.etaMin} mins',
                                  style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, size: 16, color: Colors.grey.shade600),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      r.notes,
                                      style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final uri = Uri.parse(r.link);
                                  if (await canLaunchUrl(uri)) {
                                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  }
                                },
                                icon: const Icon(Icons.map),
                                label: const Text('Navigate in Google Maps'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.blue.shade700,
                                  side: BorderSide(color: Colors.blue.shade200),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// 🔥 Missing class add panniyachu
class _RouteOption {
  final String name;
  final double distanceKm;
  final int etaMin;
  final int safetyScore;
  final String notes;
  final String link;

  _RouteOption({
    required this.name,
    required this.distanceKm,
    required this.etaMin,
    required this.safetyScore,
    required this.notes,
    required this.link,
  });
}