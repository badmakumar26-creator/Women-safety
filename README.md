# Women Safety Route and Emergency Alert System (Flutter)

A mobile app that helps women travel more safely — find safer routes,
share live location, trigger one-tap SOS alerts, and locate nearby
police stations/hospitals.

## Modules implemented

| Module | File | Status |
|---|---|---|
| User Registration & Login | `lib/screens/login_screen.dart`, `register_screen.dart` | ✅ Working (local storage auth) |
| Safe Route Finder | `lib/screens/safe_route_screen.dart` | ✅ UI + geocoding working. Safety scoring is currently simulated — see TODO below |
| Live Location Tracking | `lib/screens/live_location_screen.dart` | ✅ Working (Google Maps + GPS stream) |
| Emergency SOS Alert | `lib/screens/sos_screen.dart` | ✅ Working (sends SMS + live location link) |
| Nearby Emergency Services | `lib/screens/emergency_services_screen.dart` | ✅ UI working. Uses sample nearby data — see TODO below |
| Emergency Contacts Management | `lib/screens/contacts_screen.dart` | ✅ Full CRUD |
| Admin Module | `lib/screens/admin_screen.dart` | ✅ View users + SOS alert logs |

## Getting started

1. **Install Flutter** (3.x): https://docs.flutter.dev/get-started/install
2. Unzip this project, then from the project root run:
   ```bash
   flutter pub get
   ```
3. **Google Maps API key** (required for maps/routes to render):
   - Get a key from https://console.cloud.google.com/ (enable Maps SDK for
     Android/iOS, Directions API, Places API, Geocoding API).
   - Paste it into `android/app/src/main/AndroidManifest.xml`
     (`com.google.android.geo.API_KEY`) and, for iOS, into
     `ios/Runner/AppDelegate.swift`.
4. Run on a connected device/emulator:
   ```bash
   flutter run
   ```

## Demo login

Since this is a self-contained demo (no backend server), just tap
**Register** to create an account, then log in with the same email/password.
All data (users, contacts, SOS logs) is stored locally on-device via
`shared_preferences`, so it's private to your test device and resets if you
uninstall the app.

To try the **Admin module**, register a normal account first, then manually
set `"isAdmin": true` for that user in the app's local storage, or add an
admin toggle to the registration screen for your demo/viva.

## Architecture notes

- **State management:** `provider` package (`lib/utils/app_state.dart`)
  holds the current user, emergency contacts, and SOS alert history.
- **Local persistence:** `shared_preferences` (swap for Firebase/SQL backend
  for a real production deployment).
- **Location:** `geolocator` for GPS, `geocoding` for address → lat/lng.
- **Maps:** `google_maps_flutter`.
- **SOS delivery:** `telephony` (silent background SMS on Android, needs
  `SEND_SMS` permission) with a fallback to opening the native SMS app via
  `url_launcher` (works cross-platform without special permissions).

## Two TODOs for a production-grade build

1. **Safe Route Finder** (`safe_route_screen.dart`): currently simulates 3
   route options with a mock safety score. For real safety-aware routing,
   call the Google Directions API with `alternatives=true`, then score each
   route using a backend service that combines street-lighting data,
   historical incident reports, police-station proximity, and time-of-day.
2. **Nearby Emergency Services** (`emergency_services_screen.dart`):
   currently generates sample nearby places around the user's GPS location.
   Replace `_fetchNearbyPlaces()` with a call to the Google Places
   "nearbysearch" endpoint (`type=police`, `type=hospital`), ideally proxied
   through your own backend so the Places API key isn't exposed client-side.

## Suggested project report additions

- Add screenshots of each screen once run on a device/emulator.
- Add a simple ER diagram: `User (1) — (many) EmergencyContact`,
  `User (1) — (many) SosAlertLog`.
- If your college requires a backend, this Flutter app can point at a
  Node.js/Express + MongoDB (or Firebase) backend instead of
  `shared_preferences` — the `AppState` class is written so only
  `lib/utils/app_state.dart` needs to change to swap storage layers.
