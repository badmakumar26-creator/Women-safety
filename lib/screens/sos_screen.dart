import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/models.dart';
import '../utils/app_state.dart';
import '../utils/location_helper.dart';
import '../utils/alert_helper.dart';
import '../utils/app_theme.dart';

class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  bool _sending = false;
  String? _statusMessage;

  Future<void> _triggerSos() async {
    final appState = context.read<AppState>();

    if (appState.contacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Add at least one emergency contact first.'),
      ));
      Navigator.pushNamed(context, '/contacts');
      return;
    }

    setState(() {
      _sending = true;
      _statusMessage = 'Initiating emergency call...';
    });

    // 👇 1. FIRST WORK: 1ST CONTACT-KU CALL POGUM
    try {
      var status = await Permission.phone.status;
      if (!status.isGranted) {
        status = await Permission.phone.request();
      }

      if (status.isGranted) {
        // List-la irukura 1st aaloda number-a eduthu call pandrom
        final rawNumber = appState.contacts.first.phone;
        String cleanNumber = rawNumber.replaceAll(RegExp(r'[^\d+]'), '');

        // Auto +91 add pandra logic
        if (cleanNumber.length == 10 && !cleanNumber.startsWith('+')) {
          cleanNumber = '+91$cleanNumber';
        } else if (cleanNumber.length == 12 && cleanNumber.startsWith('91')) {
          cleanNumber = '+$cleanNumber';
        } else if (cleanNumber.length == 11 && cleanNumber.startsWith('0')) {
          cleanNumber = '+91${cleanNumber.substring(1)}';
        }

        // Direct ah 1st person ku mattum call pandrom
        await FlutterPhoneDirectCaller.callNumber(cleanNumber);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Call Permission Denied! Cannot make direct call.'),
        ));
      }
    } catch (e) {
      print('Call failed: $e');
    }
    // 👆 CALL PANDRA VELAI MUDINJATHU

    // 👇 2. SECOND WORK: MITHI IRUKURA CONTACTS-KU "HELP ME" SMS POGUM
    try {
      setState(() => _statusMessage = 'Getting your live location...');

      Position? position;
      try {
        position = await LocationHelper.getCurrentLocation();
      } catch (_) {}

      // "Help me" nu explicit ah theliva thevaiyana message
      final String userName = appState.currentUser?.name ?? 'I am';
      final String where = position == null
          ? 'Location not available, please call me.'
          : 'Please track my live location here: https://maps.google.com/?q=${position.latitude},${position.longitude}';
      final message = "HELP ME! $userName in an emergency. $where";

      setState(() => _statusMessage = 'Sending "Help Me" alert to others...');

      // 👇 SMS yaaruku anupanum nu pirikirom
      List<EmergencyContact> smsContacts = appState.contacts;
      if (appState.contacts.length > 1) {
        // List-la 1-ku mela contact iruntha, 1st aala vittutu mithi irukura ellarukum anuppum
        smsContacts = appState.contacts.sublist(1);
      }

      // Background SMS anuprom
      final sentSilently = await AlertHelper.sendViaTelephony(smsContacts, message);
      if (!sentSilently) {
        await AlertHelper.sendViaSmsApp(smsContacts, message);
      }

      if (position != null) {
        appState.logSos(SosAlertLog(
        userName: appState.currentUser?.name ?? 'Unknown',
        time: DateTime.now(),
        latitude: position.latitude,
        longitude: position.longitude,
        ));
      }
      if (!mounted) return;

      setState(() => _statusMessage =
      '✅ Call initiated & "Help Me" SMS sent to remaining contact(s).');

    } catch (e) {
      setState(() => _statusMessage = 'Call started, but SMS error: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _ring(double phase) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) {
        final t = (_pulse.value + phase) % 1.0;
        final size = 190 + 100 * t;
        return Opacity(
          opacity: (1 - t) * 0.35,
          child: Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: Colors.white),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF5C0712),
      appBar: AppBar(
        title: const Text('Emergency SOS',
            style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: AppColors.primary),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tap SOS in an emergency. We will CALL your 1st contact and send a "HELP ME" SMS with your live location to your other contacts.',
                        style: TextStyle(
                            fontSize: 13.5, color: AppColors.muted, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: 300,
                height: 300,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (!_sending) ...[_ring(0.0), _ring(0.5)],
                    GestureDetector(
                      onTap: _sending ? null : _triggerSos,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 190,
                        width: 190,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient:
                              _sending ? null : AppColors.dangerGradient,
                          color: _sending ? Colors.grey : null,
                          boxShadow: [
                            BoxShadow(
                              color: (_sending ? Colors.grey : AppColors.danger)
                                  .withOpacity(0.45),
                              blurRadius: 24,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: Center(
                          child: _sending
                              ? const CircularProgressIndicator(
                                  color: Colors.white)
                              : const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.warning_amber_rounded,
                                        color: Colors.white, size: 48),
                                    SizedBox(height: 4),
                                    Text('SOS',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 2)),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_statusMessage != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(_statusMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.primaryDark)),
                ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white, width: 1.6),
                  ),
                  onPressed: () async {
                    if (await Permission.phone.request().isGranted) {
                      FlutterPhoneDirectCaller.callNumber('100');
                    }
                  },
                  icon: const Icon(Icons.call),
                  label: const Text('Call Police (100)'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: () => Navigator.pushNamed(context, '/contacts'),
                  icon: const Icon(Icons.contacts),
                  label: const Text('Manage Emergency Contacts'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
