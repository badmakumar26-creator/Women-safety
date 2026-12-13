import 'dart:async';

import 'package:geolocator/geolocator.dart';

class LocationHelper {
  /// Checks GPS + permission. Throws a readable [Exception] if unavailable.
  static Future<void> ensureReady() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Location services are disabled. Please enable GPS.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permission denied.');
      }
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
          'Location permission permanently denied. Enable it from app settings.');
    }
  }

  /// Last saved fix. Instant, but may be old. Used to draw the map quickly.
  static Future<Position?> lastKnown() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  /// Fresh fix. Never spins forever: after 10s it uses the last saved fix.
  static Future<Position> getCurrentLocation() async {
    await ensureReady();
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
    } catch (_) {
      final last = await lastKnown();
      if (last != null) return last;
      throw Exception('Could not get your location. Move to an open area and try again.');
    }
  }

  static Stream<Position> watchLocation() {
    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  static double distanceInKm(
          double lat1, double lon1, double lat2, double lon2) =>
      Geolocator.distanceBetween(lat1, lon1, lat2, lon2) / 1000;

  static String googleMapsLink(double lat, double lng) =>
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng';

  /// [via] points make Google Maps follow the route chosen inside the app.
  static String directionsLink(
    double originLat,
    double originLng,
    double destLat,
    double destLng, {
    List<List<double>> via = const [],
  }) {
    final params = <String, String>{
      'api': '1',
      'origin': '$originLat,$originLng',
      'destination': '$destLat,$destLng',
      'travelmode': 'driving',
      if (via.isNotEmpty) 'waypoints': via.map((p) => '${p[0]},${p[1]}').join('|'),
    };
    return Uri.https('www.google.com', '/maps/dir/', params).toString();
  }
}
