import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http; // 👇 API Call Panna Puthu Import

import '../models/models.dart';
import '../utils/location_helper.dart';
import '../utils/alert_helper.dart';

class EmergencyServicesScreen extends StatefulWidget {
  const EmergencyServicesScreen({super.key});

  @override
  State<EmergencyServicesScreen> createState() =>
      _EmergencyServicesScreenState();
}

class _EmergencyServicesScreenState extends State<EmergencyServicesScreen> {
  bool _loading = true;
  String? _error;
  List<EmergencyPlace> _places = [];
  GoogleMapController? _mapController;
  double? _userLat, _userLng;

  // 👇 INGA UNGA ORIGINAL GOOGLE API KEY PODUNGA
  final String _googleApiKey = 'UNGA_GOOGLE_API_KEY_INGA_PODUNGA';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final pos = await LocationHelper.getCurrentLocation();
      _userLat = pos.latitude;
      _userLng = pos.longitude;

      // 👇 Original Google API Call
      final realPlaces = await _fetchRealNearbyPlaces(pos.latitude, pos.longitude);

      if (mounted) {
        setState(() => _places = realPlaces);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // 👇 Dummy data ku bathila Real API Data edukura Function
  Future<List<EmergencyPlace>> _fetchRealNearbyPlaces(double lat, double lng) async {
    List<EmergencyPlace> allPlaces = [];

    // Police Stations edukka (radius: 5000 meters / 5km)
    await _fetchPlacesByType(lat, lng, 'police', 'Police Station', allPlaces);

    // Hospitals edukka
    await _fetchPlacesByType(lat, lng, 'hospital', 'Hospital', allPlaces);

    // Pakathula irukura order-la (distance) sort panrom
    allPlaces.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

    return allPlaces;
  }

  Future<void> _fetchPlacesByType(
      double lat, double lng, String type, String displayType, List<EmergencyPlace> list) async {

    final url = 'https://maps.googleapis.com/maps/api/place/nearbysearch/json?location=$lat,$lng&radius=5000&type=$type&key=$_googleApiKey';

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'OK') {
          for (var result in data['results']) {
            final placeLat = result['geometry']['location']['lat'];
            final placeLng = result['geometry']['location']['lng'];

            list.add(EmergencyPlace(
              name: result['name'] ?? 'Unknown $displayType',
              type: displayType,
              latitude: placeLat,
              longitude: placeLng,
              distanceKm: LocationHelper.distanceInKm(lat, lng, placeLat, placeLng),
            ));
          }
        } else {
          print('Places API Error: ${data['error_message'] ?? data['status']}');
        }
      }
    } catch (e) {
      print('HTTP Request failed: $e');
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'Police Station':
        return Icons.local_police;
      case 'Hospital':
        return Icons.local_hospital;
      default:
        return Icons.storefront;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'Police Station':
        return Colors.blue;
      case 'Hospital':
        return Colors.red;
      default:
        return Colors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby Emergency Services')),
      body: _loading
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Finding real places around you...'),
          ],
        ),
      )
          : _error != null
          ? Center(child: Text(_error!))
          : Column(
        children: [
          SizedBox(
            height: 220,
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: LatLng(_userLat!, _userLng!),
                zoom: 14,
              ),
              onMapCreated: (c) => _mapController = c,
              myLocationEnabled: true,
              markers: _places
                  .map((p) => Marker(
                markerId: MarkerId(p.name),
                position: LatLng(p.latitude, p.longitude),
                infoWindow: InfoWindow(title: p.name),
              ))
                  .toSet(),
            ),
          ),

          // Found places info banner
          Container(
            width: double.infinity,
            color: Colors.grey.shade200,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Found ${_places.length} places within 5 km',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),

          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _places.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final p = _places[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                      _colorFor(p.type).withOpacity(0.15),
                      child: Icon(_iconFor(p.type),
                          color: _colorFor(p.type)),
                    ),
                    title: Text(p.name),
                    subtitle: Text(
                        '${p.type} • ${p.distanceKm.toStringAsFixed(1)} km away'),
                    trailing: IconButton(
                      icon: const Icon(Icons.directions,
                          color: Color(0xFFD81B60)),
                      onPressed: () {
                        _mapController?.animateCamera(
                          CameraUpdate.newLatLng(
                              LatLng(p.latitude, p.longitude)),
                        );
                      },
                    ),
                    onTap: () {
                      if (p.type == 'Police Station') {
                        // Call police direct logic
                        AlertHelper.callNumber('100');
                      }
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}