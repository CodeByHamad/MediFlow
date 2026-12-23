# Firebase and emulator setup

## Role-based hospital registration

The live Spark app starts with Patient / Hospital / Doctor selection. Hospital registration creates `hospitals/{authUid}` and `users/{authUid}` in one transaction; the hospital owner UID and administrator's hospital ID must match. Neither document can be created independently, and existing patient accounts cannot change their role or claim another hospital. Firebase Auth custom claims remain supported for the alternative trusted-operator setup, while self-service Spark membership is derived from these immutable, rule-validated profiles.

Doctor registration atomically creates an inactive private doctor profile and a pending `doctor_requests/{uid}` for a self-registered hospital. The receiving hospital approves the request, creates the linked public doctor profile and activates the account in one batch. Public signup cannot create an active doctor or assign an existing hospital administrator. All cloud roles use the requested register → login flow; hospital approval remains mandatory for doctors. The separate Functions backend retains its verification policy.

`SparkHospitalService` provides hospital-scoped department/doctor/settings management, appointment cancellation/rescheduling, protected 14-day availability generation, QR/manual check-in, queue lifecycle transitions, returning-patient booking and in-app notifications. Audit records identify the actor and hospital. Patients observe their own appointment and queue changes; other hospitals cannot read or alter those private records. Storage/push remain disabled on Spark. Hospital images are shown read-only when available.

The mobile hospital workspace includes Dashboard, Doctors, Visits, Departments and More. More opens queue, check-in, schedules, walk-ins, analytics and settings. New hospitals start empty with setup guidance, rather than inheriting the sample hospital's doctors or patients. A returning-patient walk-in selects a patient already present in the hospital's appointment history; no global patient directory is exposed.

`functions/test/hospital_rules.test.js` and `spark_rules.test.js` cover tenant creation/isolation, role changes, approvals, availability, check-in/queues and patient booking. `tools/native_hospital_smoke.dart` exercises the actual Android services with a disposable hospital/doctor/patient trio. Its cleanup tool is restricted to that QA tenant and the matching synthetic accounts.

## Live Firebase Spark patient backend

The dedicated project is [MediFlow](https://console.firebase.google.com/project/mediflow-care-20261220/overview), project ID `mediflow-care-20261220`, Android package `com.mediflow.mediflow`. Email/password Authentication is enabled; default Firestore is Standard/free-tier in `asia-south1`. `firebase.spark.json` deploys only Auth configuration, `firestore.spark.rules` and indexes. No Cloud Functions or Storage resources are deployed for this plan.

Run `tools/configure_firebase.ps1` after downloading the Android SDK configuration to `firebase.android.local.json`. It generates ignored `firebase.local.json` containing `APP_ENV=firebase`, `PATIENT_BACKEND=firestore`, `SAMPLE_CATALOG=false` and the real Firebase client options. `tools/run_firebase_device.ps1` builds/runs with this file and needs internet, rather than the local emulators. Default plain Flutter runs remain explicit local previews used for development and tests.

Patient profile creation is restricted to an authenticated user's own patient record. Registration creates the account/profile using a secondary Auth instance and returns to login. Email/password login opens the correct cloud workspace without requiring email verification; doctors need hospital approval. Booking requires a signed-in account and an active patient profile; the Firebase email-verification flag is left unchanged. Password-reset email remains available. The alternative Functions workflows retain their existing verification requirement. Existing emulator users/passwords are not migrated into this separate project.

The Spark services use Firestore transactions for booking, cancellation, rescheduling and queue mutations. Rules compare fees, provider/hospital identity and times with trusted clinic records, and use `getAfter()` to validate coordinated appointment/slot/entry changes. Patients cannot edit availability, change their registered role, read another patient's private information or complete appointments. Hospital staff are scoped to their own institution, with approved doctors additionally scoped to their own consultations. Upload/push actions remain hidden on this plan; the live hospital workspace uses Firestore rather than Functions.

Cloud sample seeding is retired. Add real records through hospital registration, departments, doctor approval/management and schedules. `tools/remove_sample_catalog.cjs` backs up and removes only tagged, unowned seed hospitals and their associated test records; it never queries or edits user profiles or Firebase Auth accounts. Fictional fixtures belong in the local preview or emulators.

Security regression: `cd functions; node --test test/spark_rules.test.js` uses its own isolated emulator project and covers atomicity, concurrent reservations, privacy, role/price forgery, lifecycle restrictions and notification ownership. The optional `tools/native_cloud_patient_smoke.dart` calls the actual registration service, confirms the main Auth session is unchanged, signs into a disposable unverified `mediflow-native-qa-...@example.invalid` account and exercises cloud patient mutations. `tools/firebase_cloud_fixture.cjs cleanup <QA UID>` removes only the guarded QA fixture after checking its Auth identity and profile; no verification links or flags are needed.

## Local verified environment

Use the root README commands to install dependencies, start Auth/Firestore/Functions/Storage emulators, run the guarded seed, and launch with `--dart-define=APP_ENV=emulator`.

| Service | Local endpoint |
| --- | --- |
| Auth | 127.0.0.1:9099 |
| Firestore | 127.0.0.1:8080 |
| Functions | 127.0.0.1:5001 |
| Storage | 127.0.0.1:9199 |
| Emulator UI | 127.0.0.1:4000 |

The demo project is `demo-mediflow`. Emulator startup uses the valid-format demo API key supplied by Firebase Core for demo projects. Android Functions initializes Firebase Installations, which validates the key format even when Functions uses localhost; an arbitrary placeholder key causes profile completion to fail. This demo key is not a production credential. Existing emulator app identity and storage bucket are retained to preserve saved sessions and uploads. USB-connected Android devices use `adb reverse` through `tools/run_emulator_device.ps1`; clients explicitly disable automatic mapping to Android emulator address 10.0.2.2. Debug Android builds allow cleartext emulator HTTP; release builds do not add that debug override.

Android builds decode `APP_ENV` from Flutter's Dart defines and enable `firebase_messaging_installation_id_enabled` only in emulator mode. The installed Functions SDK then omits the optional legacy FCM token lookup, which otherwise tries to register with production FCM and can block local callable requests. Messaging auto-init and push actions remain disabled in emulator mode. Configured Firebase builds retain registration-token mode for the existing delivery backend. Changing this native manifest setting requires rebuilding/reinstalling the app; hot reload is insufficient. See the [Firebase messaging flag documentation](https://firebase.google.com/docs/reference/android/com/google/firebase/messaging/FirebaseMessaging).

The seed contains 3 hospitals, 8 specialties, 20 doctors, 15 patients, 3 admins, schedules, generated slots, historical/next-day visits, a live fictional queue and notifications. Its localhost/demo-project guards prevent use against a production database. Reseeding resets fictional catalog/sample records, so do not use it as a migration.

Accounts: patient1–15 / doctor1–20 / admin1–3 at `mediflow.test`; all use `MediFlow123!` **only in the emulator**. Staff privileges come from Admin SDK custom claims plus active server-owned user profiles. Production administrators must be provisioned through a trusted operator; the public registration callable can create only a patient profile.

## Trusted operations

Callable functions implement `completePatientProfile`, `bookAppointment`, `changeAppointment`, `createWalkIn`, `markAppointmentNoShow`, `checkIn`, `queueAction`, `saveSchedule`, `manageDepartment`, `updateHospital`, `manageDoctor`, `setHospitalImages`, `recommendFollowUp`, and `sendHospitalReminders`.

Firestore triggers update private queue positions and deliver generic push messages outside emulator mode. The reminder scheduler runs every 15 minutes after deployment. The emulator does not automatically run Cloud Scheduler; use the admin reminder action locally. No real push message is sent from the emulator.

## Rules and testing

For the full hospital emulator/backend, `firestore.rules` denies client appointment/slot/queue/role mutations; trusted functions perform them. The separate Spark deployment uses the tested patient transaction permissions in `firestore.spark.rules` instead. Patients read their records, doctors query assigned doctor + hospital, admins query their hospital. Public catalog queries require publication or authorized hospital scope. Private fields are not included in public queue summaries.

Own-profile/preferences/read-state/device updates are narrowly allowed. Storage restricts avatar ownership and hospital-admin image ownership, JPEG MIME type and size. Backend image registration verifies uploaded metadata. Rules, workflow concurrency and access isolation are exercised by `cd functions; npm.cmd test` with running seeded emulators.

## Full Functions deployment (optional, requires billing)

For the alternative full hospital Functions backend, register the needed platforms; configure Auth domains/providers/email templates, Firestore, Storage, Functions and billing as appropriate. The Spark Android patient registration/configuration above is already created. Retain private signing/APNs configuration outside source control. Core can initialize from:

```text
APP_ENV=firebase
FIREBASE_PROJECT_ID=...
FIREBASE_API_KEY=...
FIREBASE_APP_ID=...
FIREBASE_SENDER_ID=...
FIREBASE_STORAGE_BUCKET=...
```

Pass these as `--dart-define` values or a private local define file. Use platform-appropriate app IDs. No service-account keys belong in the client. The optional Functions/Storage deployment has not been performed.

FCM permission/token registration is explicit from Profile. Standard registration-token mode is retained for the Admin SDK multicast backend; FID-only mode is not enabled. Apple delivery requires APNs entitlements/credentials and device testing. Web push is not enabled by this build. Device token refresh is handled while enabled; sign-out removes the current device record where connectivity permits. Push content remains generic.

Configure production Firestore indexes/rules/functions, Storage rules, scheduled horizon extension for generated slots, monitoring, backups, cost limits and a production security review before using real information. Pagination/retention for long-lived deployments still needs operational tuning. This academic application makes no compliance claim.

References: [Flutter Firebase integration](https://docs.flutter.dev/data-and-backend/firebase), [Auth emulator](https://firebase.google.com/docs/emulator-suite/connect_auth), [Functions local emulator](https://firebase.google.com/docs/functions/local-emulator).
