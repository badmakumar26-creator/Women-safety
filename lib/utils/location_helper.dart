import 'package:geolocator/geolocator.dart';

class LocationHelper {
  /// Requests permission (if needed) and returns the current position.
  /// Throws a descriptive [Exception] if location can't be obtained.
  static Future<Position> getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled. Please enable GPS.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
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

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  /// Streams live location updates (used by the Live Location Tracking module).
  static Stream<Position> watchLocation() {
    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10, // meters
    );
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  static double distanceInKm(
      double lat1, double lon1, double lat2, double lon2) {
    final meters = Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
    return meters / 1000;
  }

  static String googleMapsLink(double lat, double lng) =>
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng';

  static String directionsLink(
          double originLat, double originLng, double destLat, double destLng) =>
      'https://www.google.com/maps/dir/?api=1&origin=$originLat,$originLng'
      '&destination=$destLat,$destLng&travelmode=driving';
}
