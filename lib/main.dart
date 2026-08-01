import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'utils/app_state.dart';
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

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Status bar-a transparent aaki, app-a full screen premium look-ku maathurathu
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Safety app madhiri critical apps-ku portrait mode lock pandrathu best practice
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
        title: 'Women Safety Route & Emergency Alert',
        debugShowCheckedModeBanner: false,

        // 🌟 RESPONSIVE BUILDER 🌟
        // Yela phone-layum UI udaiyama irukka intha builder help pannum
        builder: (context, child) {
          final MediaQueryData data = MediaQuery.of(context);
          return MediaQuery(
            data: data.copyWith(
              // User phone font size-a perusa vachaalum, app-la 1.2 scale-ku mela pogathu
              textScaler: data.textScaler.clamp(minScaleFactor: 0.8, maxScaleFactor: 1.2),
            ),
            child: ScrollConfiguration(
              behavior: const CleanScrollBehavior(), // Remove standard scroll glow
              child: child!,
            ),
          );
        },

        // 🌟 UNIQUE PREMIUM THEME 🌟
        theme: ThemeData(
          useMaterial3: true,
          primaryColor: const Color(0xFFD81B60),
          scaffoldBackgroundColor: const Color(0xFFFDF7F9), // Light warm background
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFD81B60),
            primary: const Color(0xFFD81B60),
            secondary: const Color(0xFF880E4F),
            surface: Colors.white,
          ),

          // App Bar Theme - Modern Look (Centered title, no shadow)
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFD81B60),
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            systemOverlayStyle: SystemUiOverlayStyle.light,
          ),

          // Button Theme - Thick, rounded, and responsive touch target
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD81B60),
              foregroundColor: Colors.white,
              elevation: 2,
              minimumSize: const Size(double.infinity, 54), // Big enough for all screens
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),

          // Text Input Theme - Clean, floating label style
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade200, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFD81B60), width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
          ),

          // Card Theme - Soft shadows for 3D depth
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 3,
            shadowColor: Colors.black12,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),

          // Smooth Page Transitions - App feel fast & native
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: ZoomPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            },
          ),
        ),

        // Routes
        initialRoute: '/',
        routes: {
          '/': (context) => const SplashScreen(),
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/home': (context) => const HomeScreen(),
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