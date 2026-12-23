# MediFlow

A Flutter hospital scheduling platform with an iPhone-inspired interface and role-based Patient, Hospital and Doctor onboarding. Patient and hospital workflows connect to real Firebase Spark; the alternative Functions backend is also available through Firebase Emulators.

## Hospital workspace

On first launch, choose **Hospital**, register the institution name/location and its own administrator email/password, then sign in. An existing signed-in user can sign out to return to role selection. Each registration creates a separate hospital with immutable ownership; selecting Hospital never grants access to another institution.

1. Create departments from the dashboard or Departments tab.
2. Doctors choose **Doctor** during registration, select the hospital and submit a joining request. The hospital administrator reviews the request, assigns its department, fee and public profile, then approves it. Pending doctors cannot access staff records.
3. Use Doctors → Availability to generate appointment hours. Existing booked slots are protected. Profiles without app access can also be added directly to the roster.
4. Patient bookings appear in Visits. Filter by date, specialist, status or patient name; reschedule or cancel with patient notifications.
5. Check in a patient by QR/appointment ID within the permitted window, then manage call/start/complete/defer/no-show from the live queue. Queue changes sync to the patient app.
6. More contains availability, returning-patient walk-ins, analytics, hospital settings and account preferences. Walk-ins use patients already present in the hospital’s own visit history.

Roles and hospital membership are protected by Firestore rules: hospital owners can create only their own new tenant; doctors become active only through approval by that hospital. No Firebase Admin credentials are shipped in the app. Photo uploads and push delivery remain outside the free-plan deployment.

## Real Firebase app

Project: **MediFlow** (`mediflow-care-20261220`). Email/password Authentication, Firestore database (Mumbai), patient security rules, indexes and the labeled sample clinic catalog are deployed. Billing is not enabled. Patient registration/login, private profiles, live catalog/availability, atomic booking/rescheduling/cancellation and in-app notifications use Firebase directly, with Firestore rules validating every mutation.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/configure_firebase.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_firebase_device.ps1
```

The downloaded Android SDK configuration is `firebase.android.local.json`; the helper generates ignored `firebase.local.json`. The launcher selects this cloud configuration explicitly. Role-specific registration returns to login. Email/password login opens the correct workspace; joining doctors wait for hospital approval. Registration uses a separate Auth instance so it never signs into the main app automatically. Password resets still use real Firebase email. Emulator accounts are separate. Seeded clinics/doctors are fictional: their test bookings do not reserve real medical care. Photo uploads, push delivery and automatic scheduled reminders are excluded from the free-plan deployment. Hospital administration runs through scoped Firestore services instead of Cloud Functions.

In VS Code, select **MediFlow - Firebase patient** from Run and Debug. Separate emulator and GUI-preview launch configurations are included.

Cloud rules deployment: `firebase.cmd deploy --only auth,firestore --config firebase.spark.json --project mediflow-care-20261220`. Never deploy the Functions-only emulator rules over this project. The default CLI alias remains the isolated emulator project; the `mediflow` alias selects the cloud project.

See [Firebase setup](docs/FIREBASE_SETUP.md) for the two backend configurations and verification instructions.

## Quick start: Firebase Emulators

Requirements: Flutter 3.47.3 / Dart 3.13.3, Node.js 22+ (the function deployment runtime is Node 22), Firebase CLI and a compatible Java runtime. This workspace uses Java 25 from Android Studio and an existing Firebase CLI. All accounts/data below are fictional.

```powershell
cd E:\Mobile_Computing_Project
powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 pub get
cd functions
npm.cmd ci
cd ..
powershell -NoProfile -ExecutionPolicy Bypass -File tools/start_emulators.ps1
```

In another terminal:

```powershell
cd E:\Mobile_Computing_Project\functions
node scripts/seed.js
cd ..
powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 run -d chrome --dart-define=APP_ENV=emulator
```

Emulator UI: `http://127.0.0.1:4000`. The start script supplies Java and a longer Functions discovery timeout for this machine. It does not deploy to Firebase.

The emulator launcher imports `emulator-data` when present and exports on a graceful shutdown. To save a snapshot explicitly while running: `firebase.cmd emulators:export emulator-data --project demo-mediflow --force`. Snapshots are ignored by version control. `tools/start_dev_services.ps1` can start the emulators and built web preview in hidden background processes; their logs and process IDs are recorded under `build`.

## Sign in

All seeded emulator accounts use **`MediFlow123!`**.

| Role | Account | Scope |
| --- | --- | --- |
| Patient | `patient1@mediflow.test` | Alex Morgan’s visits and queue |
| Doctor | `doctor1@mediflow.test` | Dr. Omar Ahmed, hospital h1 |
| Hospital admin | `admin1@mediflow.test` | Evergreen Medical Center (h1) |
| Another hospital admin | `admin2@mediflow.test` | Crescent Care Hospital (h2) |

Seed accounts include patient1–15, doctor1–20 and admin1–3. Patient registration never offers a privileged role. New registrations require email verification; emulator verification/reset links appear in the Auth Emulator logs instead of being emailed. The seed pre-verifies its fictional accounts.

## Connected Android device

Keep the emulator terminal running, connect/unlock your phone and run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_emulator_device.ps1 -DeviceId 102752538O022416
```

The helper selects the project-local Pub cache, regenerates package paths, forwards ports 9099/8080/5001/9199 over USB and runs in emulator mode. Change the device ID when needed. Emulator host auto-mapping is disabled so physical devices use the USB forwarding correctly. Allow the phone’s App Lock manually if it covers the launch.

## Try an end-to-end workflow

1. Sign in as a patient, discover a doctor and book a future slot. Confirmation is issued by the server. Reschedule/cancel from appointment details.
2. Sign in as admin1 to check in an h1 patient using their QR or appointment ID. The server enforces the same-day check-in window (60 minutes before through 30 minutes after the visit).
3. Sign in as doctor1 to call the next checked-in patient, start and complete consultations. Patient queue screens update through Firestore listeners.
4. Use the admin workspace for departments, account provisioning, public profiles, fees, hospital information/images, registered-patient walk-ins and analytics derived from stored appointments.
5. Try profile/theme preferences and the notification center. The seeded queue provides a fictional active session for immediate demonstrations.

## Environments

- No define / `APP_ENV=demo`: original local patient GUI preview, independent of Firebase.
- `APP_ENV=emulator`: Firebase Auth/Firestore/Functions/Storage on localhost, using `demo-mediflow`.
- `APP_ENV=firebase`: explicit real project configuration; the supplied `firebase.local.json` selects the deployed Spark patient backend. See [Firebase setup](docs/FIREBASE_SETUP.md).

No failed remote booking falls back to a local success. Emulator data must never be mistaken for a real hospital reservation.

## Verification and builds

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 analyze
powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 test
cd functions
npm.cmd test
cd ..
powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 build web --release --no-web-resources-cdn --dart-define=APP_ENV=emulator
powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 build apk --debug --dart-define=APP_ENV=emulator
```

Emulators must already be running and seeded for the Node test suite. Do not edit backend files during the suite: Functions reloads can interrupt in-flight callable requests. Tests have bounded HTTP timeouts.

Web artifacts: `build/web`. Debug APK: `build/app/outputs/flutter-apk/app-debug.apk`. For a release APK, first configure a private signing key and production Firebase environment, then run `build apk --release` through the helper. Development signing is not production signing. iOS builds require macOS/Xcode.

`node tools/serve_preview.mjs` serves the web build at `http://127.0.0.1:4173`. `node tools/verify_emulator_ui.mjs` signs in to the local emulator in isolated Chrome, checks all three roles and saves screenshots. The capture tools are Windows/Chrome development helpers.

## Project guide

- [Current status and actual verification results](DEVELOPMENT_STATUS.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Firestore schema and lifecycle](docs/DATABASE_SCHEMA.md)
- [Firebase setup / service limitations](docs/FIREBASE_SETUP.md)
- [Android build notes](docs/ANDROID_BUILD.md)
- [Original project brief](docs/PROJECT_BRIEF.md)
- [Asset attribution](assets/ATTRIBUTION.md)

Production email, FCM/APNs delivery and automatic cron scheduling require external Firebase/platform setup. Maps uses Google Maps links. See the status file for unverified camera/GPS/iOS paths and remaining operational limitations.
