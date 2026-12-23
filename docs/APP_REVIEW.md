# MediFlow application review — 20 December 2026

Reviewed the patient, doctor and hospital administrator interfaces, authentication, navigation, forms, loading, appointments and clinic permissions. Rounded surfaces, Inter typography, teal accents and Cupertino icons remain the shared design system.

## Interface responsibilities

| Interface | Main navigation | Responsibilities |
| --- | --- | --- |
| Patient | Home, Explore, Bookings, Profile | Find care, reserve/reschedule/cancel future visits, appointment QR, private live queue, care updates and personal details |
| Doctor | Dashboard, Visits, Schedule, Queue, Profile | Assigned consultations, availability, queue progression, completed-visit follow-up and missed visits |
| Hospital | Dashboard, Doctors, Visits, Departments, More | Own clinic setup, doctor approval, roster, departments, schedules, reception check-in, returning-patient walk-ins, queues and analytics |

Registration returns to login. Cloud login opens the stored account's dashboard without an email verification gate. Hospital registration creates its own workspace; doctor registration requests hospital approval. Selecting a role on a form never grants access by itself.

## Corrections

- Implemented missing Spark follow-up and missed-visit handlers. Rules restrict follow-up to the treating doctor after completion, constrain the interval to 1–365 days, preserve clinical/financial identity fields, and require missed visits to have ended. Both operations create scoped audit records and patient updates.
- Doctor approval/deactivation now follows a live private profile subscription. Account switching ignores delayed results from the old account. Name/preference changes avoid recreating all repository subscriptions.
- Preserved cancellation metadata and added real start/end instants to appointments. Reschedule/cancel stop at the start time; reception check-in has its own window. Marking a missed visit requires confirmation.
- Separated upcoming visits from ended visits without claiming medical completion. Status labels remain visible on small phones. Completed appointments display follow-up recommendations.
- Calendars use hospital dates in Pakistan time, including midnight boundaries. Booking rejects inactive doctors. Retrying an unconfirmed booking reuses its request identifier within the repository session.
- Pull-to-refresh now reads catalogs, appointments and profile from the server. Errors remain tied to their source. Delayed callbacks cannot notify a disposed repository.
- Queue views distinguish loading, unavailable records and private-entry errors. Retry reloads both streams. The earliest checked-in active visit is selected consistently.
- Staff writes display a saving indicator to prevent repeated taps. Sign-out errors are handled. Doctor dashboard metrics use two columns on ordinary phones.
- Profiles identify the account role and email. Patient medical fields are excluded from staff accounts. Spark shows in-app care-update information in place of an ineffective notification switch.
- Renamed the Firebase IDE launch configuration to describe all supported roles.

## Verification

Regression coverage includes compact-phone and desktop layouts, role routing, booking/cancellation, account stream switching, appointment timing, midnight boundaries, metadata retention, hospital isolation, private queue entries and clinical update rules. Run `flutter analyze --no-pub`, `flutter test --no-pub`, and the two Spark rule suites in `functions/test` with emulators running.

Review results: analysis clean; 28 Flutter tests passed; 27 Spark authorization tests passed; updated cloud rules deployed. The extended native workflow check passed on the connected Infinix X6833B, including patient-visible follow-up data and preservation of the main account session. Local verification logs are under `build/app-review-*`.

`tools/native_hospital_smoke.dart` uses disposable accounts in the actual Firebase project: registration, approval, department and schedule setup, booking, rescheduling, cancellation, check-in, queue progression, follow-up and returning-patient walk-in. It preserves the main signed-in account. Restore the normal `lib/main.dart` APK afterward and remove guarded QA accounts/data with `tools/firebase_hospital_qa_cleanup.cjs`.

## Service boundaries

The active configuration uses Firebase Authentication and Firestore on Spark. Cloud Functions, Storage uploads and push delivery are not deployed. In-app care updates work. The live sample catalog was removed in the second review below. This review does not establish hospital operational readiness or replace testing with clinic staff and independent production review.

## Second review: real catalog transition

The cloud configuration now uses `SAMPLE_CATALOG=false`; cloud sample seeding is retired. The cleanup tool identifies only tagged, unowned seed hospitals and records linked to those hospital IDs. It backs up exact documents with update timestamps before removal and refuses to proceed if they change. Registered accounts, private user profiles and independent hospital workspaces are excluded.

Cleanup completed and verified: removed 3 sample hospitals, 20 fictional doctors, 24 sample departments, 3,600 slots, 1 test appointment, its notification and sample catalog metadata (3,650 documents total). A document backup is preserved in the ignored `backups/sample-catalog-removal.local.json`. The separate native QA tenant's 107 records and three temporary Auth accounts were also removed after its successful check. Local preview and emulator fixtures remain available only in explicit development modes.

Additional corrections:

- Removed assumptions that the patient dashboard always has two doctors and a hospital. Zero- and one-doctor catalogs have working layouts and clear empty states.
- Home specialties come from actual doctor records. Connected screens no longer describe real profiles as fictional or assign sample doctor photographs based on document IDs. Hospital location is not hardcoded to Karachi on doctor profiles.
- Appointment history uses the booked doctor name when a public profile is no longer listed. Missing catalog records cannot crash home, bookings or appointment details.
- Explore, doctor details, schedule and walk-in forms respond to live repository updates. A removed hospital filter resets correctly; specialty links encode punctuation safely.
- Changing the selected doctor resets an unsaved schedule to that doctor's saved hours or defaults. Doctor links update the selected schedule, and unavailable dates follow Pakistan time. An empty roster cannot expose a save form with no doctor selected.
- A partially created Auth account can resume registration with the same email and password only after ownership is proven and the server confirms that no role profile exists. Existing account roles remain unchanged. The incomplete-registration screen guides the user back through role selection instead of creating a patient profile for a failed hospital/doctor signup.
- Queue estimates use the appointment duration when a queue is created, rather than a fixed 30 minutes. Connected doctor profiles avoid displaying a potentially stale consultation-duration claim.

Added eight regression tests covering empty and one-doctor catalogs at phone/desktop widths, missing historical profiles, live doctor additions, empty hospital workspaces and schedule switching. Second-review validation: analysis clean; all 36 Flutter tests passed; the extended native Firebase workflow passed, including interrupted doctor registration and preservation of the existing main account session.
