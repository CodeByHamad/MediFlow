# MediFlow

### Smart Hospital & Patient Management

A Flutter and Firebase application that connects patients, doctors, and hospital administrators through role-based workspaces, appointment scheduling, and live queues. The interface combines Cupertino-inspired controls, a teal design system, and responsive layouts for mobile and desktop.

**[Open the live web app](https://mediflow-care-20261220.web.app)** · **[Download the Android APK](https://github.com/CodeByHamad/MediFlow/releases/latest/download/MediFlow-Android-arm64.apk)** · **[View releases](https://github.com/CodeByHamad/MediFlow/releases)**

## Features

| Workspace | Capabilities |
| --- | --- |
| Patient | Discover hospitals and specialists, book/reschedule/cancel appointments, view appointment QR codes, follow live queues, manage profiles, and receive in-app updates. |
| Doctor | Request hospital membership, view assigned visits, manage availability, progress consultations, and recommend follow-ups. |
| Hospital | Register an independent hospital, manage departments and doctors, approve joining requests, publish schedules, check in patients, manage queues, and view appointment analytics. |

Hospital ownership and doctor membership are enforced by Firestore rules. Selecting a role on a screen does not grant privileges. Registration returns to login; login opens the account's workspace. Joining doctors wait for hospital approval.

## Try MediFlow

- **Web:** Open the live app above in a modern browser.
- **Android:** Download `MediFlow-Android-arm64.apk` from the latest release. The APK supports 64-bit ARM devices.
- **First use:** Choose Patient, Hospital, or Doctor and create your own account. No shared demonstration accounts or sample hospitals are published in the live backend.
- **Hospital setup:** Register a hospital, create a department, add or approve a doctor, and publish working hours before patients can book appointments.

Appointments require a successful backend reservation. In-app notifications work with the current Firebase Spark deployment. Push delivery, photo uploads, and scheduled Cloud Functions are not enabled in that deployment.

## Technology

Flutter / Dart · Riverpod · GoRouter · Firebase Authentication · Cloud Firestore · Firebase Hosting · QR check-in · Material 3 and Cupertino icons

Patient, doctor, and hospital interfaces share the same design system. The Android release uses ahead-of-time compilation, code/resource shrinking, and a single CPU architecture. The source repository excludes dependency caches, generated builds, local configuration, and data backups.

## Run locally

Use Flutter **3.47.3** / Dart **3.13.3**, or a compatible newer SDK.

```sh
flutter pub get
flutter run
```

A plain run opens the explicitly labelled local UI preview. To connect your own Firebase project, enable Email/Password Authentication, register the target platform apps, and create an ignored define file using [firebase.example.json](firebase.example.json) as a template.

```sh
flutter run --dart-define-from-file=firebase.local.json
flutter build web --release --no-web-resources-cdn --dart-define-from-file=firebase.web.local.json
```

Use the Firebase web app's client options for the web build. Do not put Firebase Admin credentials, service-account keys, or personal access tokens in the client or repository. Backend permissions are enforced by the deployed rules, not by hiding client configuration.

For Android release builds and cleanup on Windows:

```powershell
./tools/build_release.ps1 -CleanAfterBuild
```

## Verification

```sh
flutter analyze
flutter test
```

The reviewed version passes **49 Flutter tests** and **32 isolated authentication/security tests**, covering role routing, registration/login, password reset, disabled accounts, hospital isolation, appointments, and queue permissions. The backend tests use local Firebase Emulators; see [the size and authentication review](docs/SIZE_AND_AUTH_REVIEW.md) for the command.

## Project structure

```text
lib/app/                  App routing, shared navigation, and theme
lib/core/                 Firebase setup, services, and shared widgets
lib/features/             Patient, doctor, hospital, auth, and care workflows
functions/                Optional Functions backend and emulator tests
test/                     Flutter regression tests
tools/                    Build, emulator, cleanup, and publishing helpers
docs/                     Architecture, setup, and review notes
firestore.spark.rules     Rules for the current direct-Firestore backend
```

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Firebase setup](docs/FIREBASE_SETUP.md)
- [Application review](docs/APP_REVIEW.md)
- [Size, performance, and authentication](docs/SIZE_AND_AUTH_REVIEW.md)
- [Publishing and releases](docs/PUBLISHING.md)

MediFlow is a project demonstration and development system. Operational hospital use requires deployment-specific privacy, security, retention, and staff acceptance reviews.
