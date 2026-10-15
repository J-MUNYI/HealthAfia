# HealthAfia
Flutter app + Dart (shelf) backend + Firebase (Auth, Firestore).

## Run it
1. `cd healthafia && flutter create . --project-name healthafia`  (generates android/ios/web folders; keeps lib/ as is)
2. Firebase: create a project, enable Email/Password auth and Firestore, then
   `dart pub global activate flutterfire_cli && flutterfire configure`  (creates lib/firebase_options.dart).
   Paste firestore.rules into Firestore > Rules.
3. Backend: `cd backend && dart pub get && dart run bin/server.dart`
   Optional real AI: set `ANTHROPIC_API_KEY` first (otherwise a built-in fallback analysis is used).
4. App: `flutter pub get && flutter run`
   Physical phone / web: `flutter run --dart-define=BACKEND_URL=http://<your-PC-IP>:8080`

Sample therapists and slots are seeded automatically on first launch.
Never put the AI API key inside the Flutter app - it stays in the backend.
