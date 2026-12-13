import 'dart:io' show Platform;
import 'package:permission_handler/permission_handler.dart';

/// Asks for every permission the app needs, right at app start.
class PermissionService {
  static Future<void> requestAll() async {
    try {
      // Location first - maps, SOS and live tracking depend on it.
      await Permission.locationWhenInUse.request();

      final list = <Permission>[Permission.notification];
      if (Platform.isAndroid) {
        list.addAll([Permission.sms, Permission.phone]);
      }
      await list.request();
    } catch (_) {
      // Never block app start because of a permission error.
    }
  }
}
