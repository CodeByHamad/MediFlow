# Remaining implementation

> Historical plan: the live Spark implementation supersedes the local-only assumptions below. See [the current application review](APP_REVIEW.md) for implemented workflows, role responsibilities, verification and remaining service boundaries. Registration now returns to login; cloud login opens the dashboard without email verification. Hospitals create their own workspaces and approve doctors through rule-protected profiles.

Continue from the verified patient preview without replacing its design system.

1. Add explicit local-demo / Firebase-emulator / configured-Firebase environments. Authentication uses Firebase Auth, with verified patient registration and password reset. Role routing uses trusted token claims; public registration cannot choose a staff role.
2. Implement trusted callable backend operations for slot generation, booking, atomic cancellation/rescheduling, QR check-in, and serialized queue progression. Scope all staff operations by hospital. Add restrictive rules, audit logs and emulator security/integration tests.
3. Add Firestore-backed repositories and real-time listeners. Keep existing local demo explicitly separate; never fall back from a failed server booking to a successful local booking.
4. Build doctor and hospital administrator dashboards and functional appointment, queue, schedule, department, hospital and doctor-management flows using the same polished design system. Derive analytics from actual scoped appointments.
5. Connect patient booking, rescheduling, QR and queue views to server state; add notifications/preferences/device tokens, image upload, map links and network/cache indicators. Server confirmation is required for mutations.
6. Supply emulator seed data (three hospitals, eight specialties, twenty doctors, fifteen patients), role accounts and repeatable setup. Verify authorization, hospital isolation, lifecycle and concurrency in emulators; rerun Flutter checks and update the connected device.

No production project credentials are currently provided. Emulator-backed functionality can be implemented and verified locally. External delivery services (FCM push, Maps and production email) must be reported accurately where platform/service configuration is still required. No production deployment is authorized by this local development task.
