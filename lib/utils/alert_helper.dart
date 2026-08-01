import 'package:url_launcher/url_launcher.dart';
import 'package:telephony/telephony.dart';

import '../models/models.dart';
import 'location_helper.dart';

/// Handles dispatching the SOS message to emergency contacts.
///
/// Two strategies are supported:
///  1. `sendViaTelephony` — sends a native SMS silently in the background
///     (requires SEND_SMS permission, Android only).
///  2. `sendViaSmsApp` — opens the default SMS app pre-filled with the
///     message (works on Android & iOS without special permissions).
class AlertHelper {
  static final Telephony _telephony = Telephony.instance;

  static String buildMessage({
    required String userName,
    required double lat,
    required double lng,
  }) {
    final mapsLink = LocationHelper.googleMapsLink(lat, lng);
    return '🚨 SOS ALERT 🚨\n'
        '$userName needs help right now!\n'
        'Live location: $mapsLink\n'
        'Sent via Women Safety App';
  }

  /// Attempts a direct background SMS (Android only, needs permission).
  /// Falls back silently if permission isn't granted — caller should also
  /// offer [sendViaSmsApp] as a fallback.
  static Future<bool> sendViaTelephony(
      List<EmergencyContact> contacts, String message) async {
    final granted = await _telephony.requestSmsPermissions ?? false;
    if (!granted) return false;

    for (final contact in contacts) {
      await _telephony.sendSms(to: contact.phone, message: message);
    }
    return true;
  }

  /// Opens the device's SMS app with the message pre-filled.
  static Future<void> sendViaSmsApp(
      List<EmergencyContact> contacts, String message) async {
    final numbers = contacts.map((c) => c.phone).join(',');
    final uri = Uri(
      scheme: 'sms',
      path: numbers,
      queryParameters: {'body': message},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  /// Places a direct call to a contact (e.g. police / a trusted contact).
  static Future<void> callNumber(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  /// Opens WhatsApp with the alert message pre-filled for a given number.
  static Future<void> shareViaWhatsApp(String phone, String message) async {
    final uri = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
