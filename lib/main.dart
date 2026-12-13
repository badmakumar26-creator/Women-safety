import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'utils/app_state.dart';
import 'utils/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_screen.dart';
import 'screens/safe_route_screen.dart';
import 'screens/live_location_screen.dart';
import 'screens/sos_screen.dart';
import 'screens/emergency_services_screen.dart';
import 'screens/contacts_screen.dart';
import 'screens/admin_screen.dart';
import 'screens/guide_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Safety app => lock to portrait
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]).then((_) {
    runApp(const WomenSafetyApp());
  });
}

class WomenSafetyApp extends StatelessWidget {
  const WomenSafetyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(
        title: 'Women Safety',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        builder: (context, child) {
          final data = MediaQuery.of(context);
          return MediaQuery(
            data: data.copyWith(
              textScaler:
                  data.textScaler.clamp(minScaleFactor: 0.8, maxScaleFactor: 1.2),
            ),
            child: ScrollConfiguration(
              behavior: const CleanScrollBehavior(),
              child: child!,
            ),
          );
        },
        initialRoute: '/',
        routes: {
          '/': (context) => const SplashScreen(),
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/home': (context) => const HomeScreen(),
          '/guide': (context) => const GuideScreen(),
          '/safe-route': (context) => const SafeRouteScreen(),
          '/live-location': (context) => const LiveLocationScreen(),
          '/sos': (context) => const SosScreen(),
          '/emergency-services': (context) => const EmergencyServicesScreen(),
          '/contacts': (context) => const ContactsScreen(),
          '/admin': (context) => const AdminScreen(),
        },
      ),
    );
  }
}

class CleanScrollBehavior extends ScrollBehavior {
  const CleanScrollBehavior();
  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}
