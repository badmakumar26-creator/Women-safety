import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/models.dart';

/// One suggestion in the "From / To" autocomplete list.
class PlaceSuggestion {
  final String title;
  final String subtitle;
  final LatLng point;
  PlaceSuggestion(this.title, this.subtitle, this.point);
}

class RouteResult {
  final List<LatLng> points;
  final double distanceKm;
  final int durationMin;

  int score = -1; // -1 => safety data not available
  int helpNearby = 0;
  String label = 'Route';
  String notes = '';

  RouteResult({
    required this.points,
    required this.distanceKm,
    required this.durationMin,
  });
}

/// All map data comes from free OpenStreetMap based services,
/// so NO Google API key / billing is needed:
///  - Photon / Nominatim  -> place search & autocomplete
///  - OSRM                -> routes (with alternatives)
///  - Overpass            -> police stations, hospitals, pharmacies
class MapService {
  static const _headers = {
    'User-Agent': 'WomenSafetyApp/1.0 (flutter student project)',
    'Accept': 'application/json',
  };

  static const _overpassUrls = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  static const _dist = Distance();

  // ---------------------------------------------------------------------------
  // PLACE SEARCH (autocomplete)
  // ---------------------------------------------------------------------------
  static Future<List<PlaceSuggestion>> searchPlaces(String query,
      {LatLng? near}) async {
    var out = <PlaceSuggestion>[];
    try {
      out = await _photon(query, near);
    } catch (_) {}
    // Few matches? Ask the second source too and merge, without duplicates.
    if (out.length < 4) {
      try {
        for (final s in await _nominatim(query, near)) {
          if (!out.any((o) => _dist.distance(o.point, s.point) < 150)) {
            out.add(s);
          }
        }
      } catch (_) {}
    }
    return out;
  }

  static Future<List<PlaceSuggestion>> _photon(
      String query, LatLng? near) async {
    // bbox keeps results inside India; lat/lon ranks closer places higher.
    final params = <String, String>{
      'q': query,
      'limit': '8',
      'bbox': '68.1,6.5,97.4,35.7',
    };
    if (near != null) {
      params['lat'] = near.latitude.toString();
      params['lon'] = near.longitude.toString();
    }
    final res = await http
        .get(Uri.https('photon.komoot.io', '/api/', params), headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return [];

    final features = (jsonDecode(res.body)['features'] as List?) ?? [];
    final out = <PlaceSuggestion>[];
    for (final f in features) {
      final props = (f['properties'] ?? {}) as Map;
      final coords = f['geometry']?['coordinates'] as List?;
      if (coords == null || coords.length < 2) continue;

      String? s(String k) {
        final v = props[k]?.toString().trim();
        return (v == null || v.isEmpty) ? null : v;
      }

      final title = s('name') ?? s('street') ?? s('city') ?? s('county') ?? '';
      if (title.isEmpty) continue;

      final parts = <String>[];
      for (final p in [
        s('street'),
        s('district'),
        s('locality'),
        s('city'),
        s('state'),
        s('country'),
      ]) {
        if (p != null && p != title && !parts.contains(p)) parts.add(p);
      }

      out.add(PlaceSuggestion(
        title,
        parts.join(', '),
        LatLng((coords[1] as num).toDouble(), (coords[0] as num).toDouble()),
      ));
    }
    return out;
  }

  static Future<List<PlaceSuggestion>> _nominatim(
      String query, LatLng? near) async {
    final params = <String, String>{
      'q': query,
      'format': 'jsonv2',
      'limit': '7',
      'countrycodes': 'in',
    };
    if (near != null) {
      params['viewbox'] =
          '${near.longitude - 1},${near.latitude + 1},${near.longitude + 1},${near.latitude - 1}';
    }
    final res = await http
        .get(Uri.https('nominatim.openstreetmap.org', '/search', params),
            headers: _headers)
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return [];

    final list = jsonDecode(res.body) as List;
    return list.map<PlaceSuggestion>((e) {
      final display = (e['display_name'] ?? '').toString();
      final title = (e['name'] ?? '').toString().trim().isNotEmpty
          ? e['name'].toString()
          : display.split(',').first;
      return PlaceSuggestion(
        title,
        display,
        LatLng(double.parse(e['lat'].toString()),
            double.parse(e['lon'].toString())),
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // ROUTES
  // ---------------------------------------------------------------------------
  static Future<List<RouteResult>> getRoutes(LatLng a, LatLng b) async {
    final url = 'https://router.project-osrm.org/route/v1/driving/'
        '${a.longitude},${a.latitude};${b.longitude},${b.latitude}'
        '?alternatives=3&overview=full&geometries=geojson';

    final res = await http
        .get(Uri.parse(url), headers: _headers)
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw Exception('Route service is busy. Please try again.');
    }
    final data = jsonDecode(res.body);
    if (data['code'] != 'Ok' || (data['routes'] as List).isEmpty) {
      throw Exception('No road route found between these two places.');
    }

    return (data['routes'] as List).map<RouteResult>((r) {
      final coords = (r['geometry']['coordinates'] as List);
      return RouteResult(
        points: coords
            .map<LatLng>((c) =>
                LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList(),
        distanceKm: (r['distance'] as num).toDouble() / 1000,
        durationMin: ((r['duration'] as num).toDouble() / 60).round(),
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // HELP PLACES (police / hospital / pharmacy) via Overpass
  // ---------------------------------------------------------------------------
  static Future<List<EmergencyPlace>> fetchNearby(LatLng center,
      {int radiusMeters = 5000}) {
    return _overpass(
      '(around:$radiusMeters,${center.latitude},${center.longitude})',
      origin: center,
      limit: 2000,
    );
  }

  /// Help places inside the bounding box of the given route points.
  /// Throws if the area is too large for a quick query.
  static Future<List<EmergencyPlace>> fetchAlong(List<LatLng> pts) {
    double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
    for (final p in pts) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    if ((maxLat - minLat) > 0.7 || (maxLng - minLng) > 0.7) {
      throw Exception('Route too long for safety scan');
    }
    const pad = 0.004;
    return _overpass(
      '(${minLat - pad},${minLng - pad},${maxLat + pad},${maxLng + pad})',
      limit: 400,
    );
  }

  static Future<List<EmergencyPlace>> _overpass(String area,
      {LatLng? origin, int limit = 2000}) async {
    final query = '[out:json][timeout:25];'
        '(nwr["amenity"~"^(police|hospital|clinic|pharmacy)\$"]$area;'
        'nwr["shop"="chemist"]$area;);'
        'out center tags $limit;';

    for (final url in _overpassUrls) {
      try {
        final res = await http
            .post(Uri.parse(url), headers: _headers, body: {'data': query})
            .timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) continue;
        return _parseOverpass(res.body, origin);
      } catch (_) {
        // try next mirror
      }
    }
    throw Exception(
        'Could not load nearby places. Check your internet and try again.');
  }

  static List<EmergencyPlace> _parseOverpass(String body, LatLng? origin) {
    final elements = (jsonDecode(body)['elements'] as List?) ?? [];
    final out = <EmergencyPlace>[];

    for (final e in elements) {
      final tags = (e['tags'] ?? {}) as Map;
      final lat = (e['lat'] ?? e['center']?['lat']) as num?;
      final lon = (e['lon'] ?? e['center']?['lon']) as num?;
      if (lat == null || lon == null) continue;

      var amenity = tags['amenity']?.toString() ?? '';
      if (tags['shop'] == 'chemist') amenity = 'pharmacy';
      String type;
      switch (amenity) {
        case 'police':
          type = 'Police Station';
          break;
        case 'pharmacy':
          type = 'Pharmacy';
          break;
        default:
          type = 'Hospital'; // hospital + clinic
      }

      var name = (tags['name'] ?? tags['name:en'] ?? '').toString().trim();
      if (name.isEmpty) name = amenity == 'clinic' ? 'Clinic' : type;

      String? phone = (tags['phone'] ?? tags['contact:phone'])?.toString();
      if (phone != null) {
        phone = phone.split(';').first.replaceAll(RegExp(r'[^\d+]'), '');
        if (phone.length < 3) phone = null;
      }

      // The same building is often mapped twice.
      if (out.any((o) =>
          o.name == name &&
          _dist.distance(LatLng(o.latitude, o.longitude),
                  LatLng(lat.toDouble(), lon.toDouble())) <
              60)) continue;

      out.add(EmergencyPlace(
        name: name,
        type: type,
        latitude: lat.toDouble(),
        longitude: lon.toDouble(),
        distanceKm: origin == null
            ? 0
            : _dist.distance(origin, LatLng(lat.toDouble(), lon.toDouble())) /
                1000,
        phone: phone,
      ));
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // SAFETY SCORE (estimate based on help places along the route)
  // ---------------------------------------------------------------------------
  static void scoreRoute(RouteResult r, List<EmergencyPlace> help) {
    final samples = _sample(r.points, 45);
    final helpPts =
        help.map((h) => LatLng(h.latitude, h.longitude)).toList();

    final near = <int>{};
    int covered = 0;

    for (final s in samples) {
      double best = double.infinity;
      for (int i = 0; i < helpPts.length; i++) {
        final d = _dist.distance(s, helpPts[i]);
        if (d < best) best = d;
        if (d <= 400) near.add(i);
      }
      if (best <= 800) covered++;
    }

    int police = 0, hospitals = 0;
    for (final i in near) {
      if (help[i].type == 'Police Station') police++;
      if (help[i].type == 'Hospital') hospitals++;
    }

    final coverage = samples.isEmpty ? 0.0 : covered / samples.length;
    double score = 35 +
        coverage * 50 +
        math.min(police, 3) * 4 +
        math.min(hospitals, 2) * 2;

    final hour = DateTime.now().hour;
    if (hour >= 20 || hour < 5) score -= 6; // night time

    r.score = score.round().clamp(30, 97).toInt();
    r.helpNearby = near.length;
    r.notes = '${near.length} help points close to this route • '
        '${(coverage * 100).round()}% of the way has help within 800 m';
  }

  static List<LatLng> _sample(List<LatLng> pts, int n) {
    if (pts.length <= n) return pts;
    final step = pts.length / n;
    return List.generate(n, (i) => pts[(i * step).floor()]);
  }
}
