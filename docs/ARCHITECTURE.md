# Architecture

Flutter / Material 3, Riverpod dependency injection and state, GoRouter, bundled Inter, Cupertino icons. `pubspec.lock` pins the verified dependency set. Native implementation pins accommodate the installed Windows Flutter/AGP toolchain.

## Startup and identity

`Environment` separates local preview, Firebase Emulators and explicit Firebase configuration. `FirebaseBootstrap` initializes the selected backend without inventing production credentials. `main` supplies the independent persistent demo repository. Default local preview requires no backend.

`sessionProvider` listens to Firebase Auth, refreshes identity/claims, and loads the private user profile. The Functions backend uses trusted token claims. Spark also accepts role/hospital/doctor IDs from rule-protected profiles: a new administrator must own a newly created hospital, and a doctor must be approved by that hospital. Role and membership fields cannot be changed by ordinary profile edits. GoRouter gates loading, unauthenticated, incomplete, inactive/pending and role-specific routes. The same permissions are independently checked by Firestore rules; client routing is not authorization.

## Data and state

The patient domain contains typed Doctor/Hospital/Appointment/PatientProfile models and a repository contract. `DemoRepository` persists fictional local preview data. `FirestorePatientRepository` subscribes to public/scoped catalogs, authorized appointments and the current user. Its observable changes invalidate the Riverpod controller revision. A repository gate handles loading/errors and cached-data indicators before screens access records.

Staff workspaces use scoped stream providers for departments, queues, schedules and notifications. Available slots are queried by doctor/date. Doctor appointment/queue/schedule queries include hospital scope to satisfy rules. Queue summaries carry no patient names; private entries carry patient-specific position data.

## Trusted backend

The Spark hospital service dispatches the existing workspace operations through Firestore transactions and batches. Hospitals manage only their own departments, doctors, settings, appointments, availability and queues. Doctor approval atomically links its request, public profile and private account. Reserved slots cannot be overwritten by scheduling changes. Check-in and queue actions update the appointment, private entry and queue summary together; the public summary contains only opaque visit IDs/tokens, with patient position computed from its waiting order. Walk-ins require a prior appointment relationship with the same hospital. Audit writes and patient notifications accompany administrative changes.

The live Spark deployment selects `PATIENT_BACKEND=firestore`. `SparkPatientService` atomically reserves/releases slots with patient appointments. `SparkHospitalService` provides the hospital and assigned-doctor operations described above. `firestore.spark.rules` validates signed-in identity, active status, clinic membership, field ownership, catalog-derived prices/times and cross-document state with `getAfter()`. Cloud email verification is optional; inactive joining doctors still require hospital approval. Registration uses a secondary Firebase Auth app and returns to login without changing the primary session. In-app notifications commit with the relevant mutations. Storage and push controls remain unavailable on the free plan.

The alternative Functions backend remains available for emulator/full hospital workflows:

Node callable functions use Firebase Admin SDK transactions. Authorization checks identity, verified email, server claims, active profiles and resource hospital scope. Appointment request IDs make booking retries idempotent. Slots are reserved/released in the same transaction as appointment changes. Fees/currency/hospital/doctor identity come from trusted records.

Check-in validates the visit and window, assigns a unique queue token, and creates an entry atomically. Queue mutations serialize through the session document and enforce allowed lifecycle steps. A trigger recomputes private waiting positions. Schedule regeneration preserves reserved slots and rejects changes that would invalidate them. Management operations are hospital-scoped and audited; provisioning never accepts a client-selected privileged role.

Firestore triggers create generic FCM delivery outside emulators. Reminders use deterministic notification IDs and transactions for idempotency. Public registration is patient-only and cannot reactivate an existing deactivated account by replaying completion.

## Presentation

Feature folders own authentication, patient discovery, appointments, queues, doctor scheduling, hospital administration, analytics, notifications, hospital imagery and profile. `app` owns routing/shell/theme; `core` owns environment/bootstrap/services/shared components. Phone navigation and desktop sidebars share the same underlying workflows. Photo/location/camera access is initiated by a meaningful UI action. Android zero-size startup surfaces are guarded.

## Offline and boundaries

Firestore caches previously loaded views. Repository flags indicate cached data. Cached identity/profile recovery is attempted for network failures; initial sign-in and expired-token refresh can require connectivity. Spark patient booking changes must commit a Firestore transaction before success is shown; the alternative Functions backend must acknowledge its mutations. Preference writes may synchronize later. Demo and remote stores are never mixed into one booking outcome.

Both demo catalogs are fictional; the Spark app uses real cloud Authentication/Firestore with sample clinics, while the full hospital backend runs locally. Production FCM/APNs, native hardware paths, full operational pagination/retention, production signing and operational assessment remain separately identified in the status file. Maps uses external Google Maps links rather than an embedded SDK.
