# Android build notes

## Role-aware hospital update

The live cloud hospital test passed on Infinix with a disposable owner, joining doctor and patient: isolated registration/login, department creation, hospital settings, doctor request/approval, availability generation, patient booking, administrator rescheduling/cancellation, check-in, queue call/defer/start/complete by assigned staff, and returning-patient booking. The first check found a missing-document read during doctor approval; the service now creates that profile directly. First-check-in reads of a not-yet-created queue are permitted for active accounts without granting access to another hospital's existing private queue.

All 25 patient/hospital rules tests and 23 Flutter tests passed, including tapping Hospital to open its registration form. Both test tenants and all five synthetic QA accounts across the failed/final runs were removed. No existing user account or hospital was reassigned or deleted. The normal role-aware app is built with the same real-project define file.

## Real Firebase Spark patient build

Current patient flow is register → login → dashboard, without email verification. Registration creates its account/profile through a secondary Firebase app so the primary session stays signed out. Updated cloud rules permit authenticated active patients without requiring the verification flag. The latest native cloud check passed registration, login and patient mutations with emailVerified remaining false; the earlier verification-gate result below is historical.

Use `tools/run_firebase_device.ps1` or the VS Code **MediFlow - Firebase patient** launch configuration. The ignored `firebase.local.json` selects the real project and Firestore patient transaction service. The cloud backend needs internet and no emulator processes/USB reverse ports. APK-only build:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 build apk --debug --no-pub --dart-define-from-file=firebase.local.json --target=lib/main.dart
```

Cloud native QA built in 116.2 seconds and the normal app subsequently built in 89.0 seconds. The actual Android service passed profile creation, the unverified-account booking gate, controlled QA verification, booking/retry, rescheduling, cancellation, profile preferences and notifications against real Firebase. The disposable QA account/data was removed. Real-user verification emails still require inbox confirmation by the recipient. Debug signing is retained for development installs.

## Expanded emulator build

The extended application also pins the Groovy-based native releases `flutter_plugin_android_lifecycle 2.0.33`, `image_picker_android 0.8.13+14`, `url_launcher_android 6.3.28`, `package_info_plus 10.1.0` and `mobile_scanner 7.1.4`. Newer Kotlin DSL releases fail accessor compilation with the installed toolchain. Keep these pins until a complete Flutter/Gradle migration is verified; downloaded plugin sources were not patched.

Gradle memory was reduced from the scaffold's 8 GB heap / 4 GB metaspace to 3 GB / 1 GB with two workers and in-process Kotlin compilation, after the daemon exhausted native memory alongside the emulators. The connected-device helper reruns `pub get` in the local cache before building, so IDE-triggered dependency resolution cannot silently leave cross-drive native paths in use.

Use `tools/run_emulator_device.ps1` for the emulator application. It also forwards localhost Firebase ports over USB. The original patient preview build history below predates the expanded application; consult `DEVELOPMENT_STATUS.md` for its final native verification.

The expanded emulator app subsequently built successfully in 659.1 seconds, installed on Infinix X6833B (Android 14), and displayed the native authentication experience. Final source analysis and all 21 Flutter tests passed; actual server workflows were separately verified by 18 emulator tests and a browser booking/rescheduling/cancellation flow. Camera/photo/GPS hardware interactions and iOS compilation remain unverified. The emulator services and USB forwarding must remain available while testing the device.

## Original patient preview build history

Toolchain detected: Flutter 3.47.3 / Dart 3.13.3, Gradle 9.3.1, AGP 9.1.0, Android SDK 36 and Java 25 from Android Studio.

The installed Flutter scaffold mixes new plugin templates with legacy migration settings. The project uses explicit Kotlin 2.4.0 and retains both `android.builtInKotlin=false` and `android.newDsl=false` for compatibility with the selected native plugins. The app module uses Groovy to avoid the scaffold's Kotlin DSL accessor problem. The Android preferences implementation is pinned to stable 2.4.20 because 2.5.5 fails Kotlin DSL accessor compilation in this toolchain. Kotlin incremental compilation is disabled to avoid stale cross-drive incremental caches.

The original global Pub cache on C: caused a Kotlin source-path root failure with the project on E:. `tools/flutter_local.ps1` selects the ignored project-local `.pub-cache` directory before invoking Flutter. Run the launcher for both `pub get` and Android builds. No global Flutter SDK, Gradle cache, machine-wide environment setting or downloaded package source is modified.

References: [Flutter built-in Kotlin migration](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers), [Android Kotlin version selection](https://developer.android.com/build/migrate-to-built-in-kotlin#choose-a-kotlin-gradle-plugin-version), [reported Flutter validation issue](https://github.com/flutter/flutter/issues/192167).

Use `powershell -NoProfile -ExecutionPolicy Bypass -File tools/flutter_local.ps1 build apk --debug`. Check `DEVELOPMENT_STATUS.md` for the actual final build result. iOS compilation requires a Mac; web compilation is verified independently.

**Verified result (2026-12-19):** Android debug build succeeded after these adjustments. APK: `build/app/outputs/flutter-apk/app-debug.apk`. Gradle took 301 seconds on the first successful build. Follow-up validation installed and launched the app on an Infinix X6833B running Android 14. A transient zero-size viewport during Android startup was fixed with a guarded shell and covered by an additional passing regression test. The current toolchain emits migration notices about future removal of explicit Kotlin plugin support, and Firestore's native library emits an unchecked Java operations note; neither prevented the verified debug build.

Release signing currently uses the scaffold's development key. Configure a private upload key and a release signing configuration before distributing a release build. The project has not been published. The connected device's App Lock can require authentication before the launched app becomes visible.
