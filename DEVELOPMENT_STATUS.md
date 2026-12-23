# MediFlow development status

Updated: 2026-12-20.

## Current phase

Hospital workspace implemented and connected: role-selection onboarding, isolated self-service hospital registration, doctor join/approval, live dashboard, departments/doctors, protected scheduling, appointment management, check-in, queues, returning-patient booking and settings. Updated cloud rules are deployed. All 25 patient/hospital permission tests and 23 Flutter tests passed. The full native hospital workflow passed on Infinix against real Firebase; its 105 QA records and three synthetic accounts were removed. The normal role-aware app rebuilt in 37.4 seconds and was installed without clearing user data.

Final UI verification: the role selector's Hospital card opens the hospital registration form at compact phone width. Source analysis is clean. Mobile real-Firebase status now reads Connected, and returning-patient walk-ins retain a stable patient selection as appointment streams change. The final patched APK rebuilt successfully (37.0 seconds).

Current cloud sign-in policy: role-specific registration returns to login. Patients and hospital owners open their respective dashboards; joining doctors wait for hospital approval. Cloud email verification is optional and its Auth flag is left truthful. Account ownership, active status, hospital isolation and atomic booking rules remain enforced. Earlier verification-gate results below describe the previous policy. The alternative Functions backend retains its verification checks.

The patient backend is deployed to a dedicated real Firebase Spark project, `mediflow-care-20261220`, with email/password Auth, free-tier Firestore (Mumbai), patient transaction rules, indexes and labeled sample clinics. Actual Android registration/profile, verification gate, booking/rescheduling/cancellation, preferences and in-app notifications passed against the live cloud backend. The normal cloud app was rebuilt, installed and launched on the connected Infinix. Full patient/doctor/admin Functions workflows remain available in the emulator environment, alongside the independent local preview. Billing is not enabled; Storage, push delivery and the staff Functions backend are not deployed to the Spark project.

## Implemented

- Responsive iOS-inspired design system, bundled Inter/portraits, light/dark appearance, patient dock and staff navigation.
- Onboarding; Firebase email/password sign-in; patient-only registration; verification/resend; password-reset request; profile completion/recovery; persistent Auth sessions; logout.
- Role redirects from trusted Auth claims, verified/active-account gates, hospital/doctor assignments, restricted staff routes. Privileged account provisioning runs on the trusted backend.
- Live Firestore doctor/hospital catalogs, specialty/hospital/fee/availability filters, location sorting on request, hospital details, contact/directions via Google Maps links, public doctor qualifications/experience/fees.
- Server-confirmed patient booking with generated slots, request idempotency and transaction-based double-booking protection; atomic cancellation/rescheduling; appointment history/status/QR.
- Authorized QR/manual-ID staff check-in, hospital/status/time-window validation, duplicate prevention, atomic queue token allocation.
- Live private patient queue tracking, computed positions/wait estimates, staff queue call/start/complete/defer/no-show controls with transaction-enforced transitions.
- Doctor dashboard, assigned visits, schedule/hours/breaks/leave management, 14-day slot generation that rejects conflicts with existing bookings, completed-visit follow-up recommendations.
- Hospital dashboard, doctor account provisioning/profile/fee/department/status management, department management, hospital information and image management, appointment filters, registered-patient walk-ins, check-in, weekly/monthly volume charts, workload/department activity and calculated rates/wait averages.
- Live in-app notifications, mark-read controls, preferences, device-token registration/removal and trusted generic-message FCM delivery code. Appointment reminders have an idempotent backend and an admin action for emulator demonstrations; Cloud Scheduler entry point is supplied.
- Optional profile photograph, birth date/gender/emergency contact, server-persisted preferences; MIME/ownership/size-restricted Storage paths.
- Cached Firestore views, cache indicator, reconnection/retry and server-confirmed booking mutations. No failure silently becomes a successful local booking.
- Restrictive role/hospital/ownership rules, backend authorization, audit logs, index definitions, emulator configuration and guarded fictional seed (3 hospitals, 8 specialties, 20 doctors, 15 patients, 3 hospital admins, schedules/slots/history/queue/notifications).
- Architecture, schema, emulator instructions, original brief, asset sources and reproducible verification/preview utilities.

## Verification results

- Simplified patient flow: static analysis passed; all 23 Flutter tests and 12 Spark rules tests passed. New navigation checks cover unverified cloud patient dashboard access, inactive/incomplete account blocking and retained staff verification. Updated Spark rules are deployed. The real-cloud Android check passed: actual registration leaves the default Auth session unchanged, the created account logs in without email verification, and booking/retry, rescheduling, cancellation, profile settings and private notifications all work with emailVerified remaining false. The QA account/data was removed. The normal app rebuilt in 81 seconds, installed without clearing user data, and cold-launched successfully on Infinix.
- Spark rules: all 12 isolated emulator security/workflow tests passed, including simultaneous booking, atomic cancellation/rescheduling, role/fee forgery, privacy, notification ownership and orphan reservation rejection. Firebase accepted compilation and deployed these rules/indexes. The cloud catalog contains 3 sample hospitals, 20 fictional doctors and 3,600 initial slots; no patient accounts were seeded.
- After Spark integration, Flutter analysis passed with no issues and all 21 existing app tests passed. Final analysis including the cloud QA utility also passed.
- Native real-cloud check passed on Infinix: Auth signup and own profile creation; rejection of unverified booking; controlled verification of only a disposable QA account; catalog/slot reads; booking with idempotent retry; rescheduling with old-slot release/new-slot reservation; cancellation with release; preferences; exactly three private care notifications and mark-read. Real-user email delivery is requested by the app and still needs account-owner inbox confirmation. No real-user verification links were read or applied.
- The disposable cloud QA account/profile/appointments/notifications were removed, with any QA slot released. The final normal cloud app built successfully (89 seconds), installed without clearing app data, and cold-launched on Infinix. VS Code now includes a cloud patient launch configuration using the real project define file.
- Final signup navigation fix retains the session notifier before asynchronous Auth work, so finishing profile/email setup refreshes routing even when Firebase has already redirected off the sign-in screen. Analysis passed; the patched cloud APK rebuilt successfully (81.2 seconds) and was installed over the normal app.
- Native registration regression: connected Android device created a temporary Auth account, completed its patient profile through the real Android Functions SDK, read the resulting profile directly from the Firestore emulator, requested verification and confirmed email remained unverified. The check passed; both temporary fixture accounts were removed without changing other accounts. Harness: `tools/native_registration_smoke.dart`.
- Android emulator registration fix: use Firebase Core's valid-format demo API key and set the native FCM installation-ID flag only for `APP_ENV=emulator`, preventing Functions from requesting an unavailable production push token. Existing app identity, saved sessions and storage bucket are retained. Final static analysis passed with no issues.
- Normal app rebuilt and restored on the Infinix after the registration check. Saved default Auth session survived; the normal email-verification screen was visually confirmed. Local emulator data was exported after fixture cleanup.
- Flutter: 21 unit/widget tests passed in the latest completed full run. Coverage includes patient flows, startup zero-size recovery, registration validation, role/deep-link gates and doctor/admin layouts at phone/desktop widths.
- Emulator: 18 workflow/rules tests passed. Actual callable requests test concurrent booking, ownership/hospital isolation, atomic rescheduling, cancellation/rebooking, QR timing/duplicate check-in, concurrent queue calls, lifecycle, schedule conflicts, unverified accounts, staff-only walk-ins and idempotent scoped reminders. Firestore/Storage rule tests cover private data, role immutability, correctly scoped doctor queries and avatar constraints.
- Browser: actual emulator sign-in and Firestore dashboards verified for all three roles, plus patient appointment history, doctor schedule/queue, and admin doctors/departments/analytics. A full patient server booking → atomic rescheduling → cancellation was verified through the real GUI. Screenshots saved under `docs/previews`.
- Web: final dependency-pinned release emulator build passed (79.2 seconds), with local rendering resources.
- Static analysis: passed with no issues. Final Flutter suite: all 21 tests passed.
- Android: expanded emulator build passed (659.1-second cold Gradle build), installed and launched on Infinix X6833B (Android 14), foreground activity verified and native authentication UI visually checked. APK: `build/app/outputs/flutter-apk/app-debug.apk`. A subsequent hot reload reported no changed libraries.
- Local services: Firebase Emulators and the web preview are running as hidden background processes with project-local logs. After an interruption, services were restarted, fictional data restored, a snapshot exported to ignored `emulator-data`, callable authorization rechecked, and USB forwards restored for 9099/8080/5001/9199. These services must remain running for the emulator app.
- iOS compilation, physical camera scanning, photo picking, GPS interaction and actual production FCM/email delivery are not yet verified.

## Setup

See README and `docs/FIREBASE_SETUP.md`. Use `tools/run_firebase_device.ps1` for the live Spark patient backend. For the alternative full hospital emulator, start/seed local services and use `tools/run_emulator_device.ps1`. Default `flutter run` remains the labeled local preview.

## Known limits / remaining external work

- The Spark patient project/Auth/database/rules are deployed. Real email delivery is requested through Firebase Auth and needs inbox confirmation by the account owner. Storage, FCM/APNs delivery, staff Functions, production signing and operational assessment remain separate work.
- The Functions emulator does not run Cloud Scheduler cron automatically. Use the administrator reminder action to exercise the same reminder backend locally. Push delivery is intentionally skipped in the emulator; in-app delivery works.
- Maps opens Google Maps directions/search links; no embedded paid Maps SDK or key is included.
- The seed script is intentionally restricted to localhost emulators and `demo-*` projects. Reseeding replaces fictional catalog/schedule/sample records; it is not a production migration.
- Schedule generation covers 14 days and must be extended operationally as time advances. Very large schedule/department changes are rejected rather than partially applied.
- Queue position propagation is asynchronous; the patient UI displays an updating state until a position is available. Waiting times are estimates, not guarantees.
- Cached views require a previously loaded account and data; initial sign-in and expired-session refresh require connectivity. Preference writes may synchronize later. Spark booking changes require a successful Firestore transaction; full hospital check-in/queue changes require the separate callable backend.
- Native platform implementations are pinned for compatibility with the installed Flutter 3.47.3/AGP toolchain; review them when upgrading. This is an academic scheduling platform, not a certified medical record system.
