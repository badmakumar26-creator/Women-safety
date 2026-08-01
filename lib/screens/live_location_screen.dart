import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/location_helper.dart';

class LiveLocationScreen extends StatefulWidget {
  const LiveLocationScreen({super.key});

  @override
  State<LiveLocationScreen> createState() => _LiveLocationScreenState();
}

class _LiveLocationScreenState extends State<LiveLocationScreen> {
  GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionStream;

  // Lag Fix: setState thookitu ValueNotifier use pandrom
  final ValueNotifier<Position?> _positionNotifier = ValueNotifier<Position?>(null);
  Position? _lastCameraPosition;
  bool _sharing = false;
  String? _error;
  bool _initialLoaded = false;

  @override
  void initState() {
    super.initState();
    _checkLocationAndStart();
  }

  Future<void> _checkLocationAndStart() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Turn on Location'),
            content: const Text('Please enable location services (GPS) to view and share your live location.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await Geolocator.openLocationSettings();
                  Future.delayed(const Duration(seconds: 2), () {
                    _checkLocationAndStart();
                  });
                },
                child: const Text('Turn On'),
              ),
            ],
          ),
        );
      }
      return;
    }

    _startTracking();
  }

  Future<void> _startTracking() async {
    try {
      final initial = await LocationHelper.getCurrentLocation();
      if (mounted) {
        _positionNotifier.value = initial;
        _lastCameraPosition = initial;
        setState(() {
          _initialLoaded = true;
        });
      }

      _positionStream = LocationHelper.watchLocation().listen((pos) {
        if (mounted) {
          _positionNotifier.value = pos;

          if (_lastCameraPosition != null) {
            double distance = Geolocator.distanceBetween(
              _lastCameraPosition!.latitude,
              _lastCameraPosition!.longitude,
              pos.latitude,
              pos.longitude,
            );

            // 20 meters move aana mattum thaan smooth-a camera move aagum
            if (distance > 20) {
              _mapController?.animateCamera(
                CameraUpdate.newLatLng(LatLng(pos.latitude, pos.longitude)),
              );
              _lastCameraPosition = pos;
            }
          }
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _positionNotifier.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live Location')),
      body: _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
        ),
      )
          : !_initialLoaded || _positionNotifier.value == null
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Fetching your precise location...'),
          ],
        ),
      )
          : Column(
        children: [
          // 👇 FIX: GoogleMap-a Expanded (Flex) panni full space eduka vechachu
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: LatLng(
                  _positionNotifier.value!.latitude,
                  _positionNotifier.value!.longitude,
                ),
                zoom: 16.5,
              ),
              onMapCreated: (c) => _mapController = c,
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
              zoomControlsEnabled: false,
              compassEnabled: true,
              mapType: MapType.normal,
            ),
          ),

          // 👇 FIX: Keezha Share Card-a thaniya vechachu (Map-a maraikathu)
          ValueListenableBuilder<Position?>(
            valueListenable: _positionNotifier,
            builder: (context, pos, child) {
              if (pos == null) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, -5),
                    )
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: Color(0xFFD81B60), size: 30),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Lat: ${pos.latitude.toStringAsFixed(5)}\n'
                                'Lng: ${pos.longitude.toStringAsFixed(5)}',
                            style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey.shade800,
                                fontWeight: FontWeight.w500
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.share, color: Colors.white),
                        label: Text(
                          _sharing ? 'Opening SMS...' : 'Share Live Location',
                          style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD81B60),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _sharing
                            ? null
                            : () async {
                          final link = LocationHelper.googleMapsLink(
                            pos.latitude,
                            pos.longitude,
                          );
                          final uri = Uri(
                            scheme: 'sms',
                            queryParameters: {
                              'body': 'Emergency! Please track my live location here: $link'
                            },
                          );
                          if (await canLaunchUrl(uri)) {
                            setState(() => _sharing = true);
                            await launchUrl(uri);
                            setState(() => _sharing = false);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}