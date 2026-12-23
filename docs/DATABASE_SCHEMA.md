# Database schema

Server timestamps use Firestore Timestamp in UTC. Healthcare dates/session labels use Asia/Karachi (UTC+5); fees default to PKR and are snapshotted on booking. The UI displays appointment times explicitly in PKT.

| Collection | Main fields / access |
| --- | --- |
| users | uid key; name, email, role, active, hospitalId/doctorId for staff; optional profile/preferences/photo; own reads, restricted own-profile updates; privileged fields server-owned |
| users/{uid}/devices | installation key, registration token, updatedAt; own device access |
| hospitals | name, area, description, coordinates, phone, hours, facilities, specialties, imagePaths, active, isPublished; public published data |
| departments | hospitalId, name, active, isPublished; public or hospital-scoped reads; backend writes |
| doctors | uid linkage, hospitalId, departmentId, specialty, public name/bio/qualifications/experience, fee, currency, active, isPublished, consultationMinutes |
| doctor_schedules | doctorId, hospitalId, working days, minute-of-day bounds/break, duration, unavailable dates; assigned staff reads |
| time_slots | doctorId, hospitalId, departmentId, sessionId, date, minute, startsAt/endsAt, bookedBy opaque appointment ID, blocked; signed active reads, backend writes |
| appointments | patientId/patientName, doctorId/doctorName, hospitalId, departmentId, slotId/sessionId, appointmentDate, startsAt/endsAt, fee/currency, reason, status, queueToken, timestamps, optional followUpDays; owner/assigned doctor/hospital admin reads |
| queues | doctorId, hospitalId, date, currentToken, lastToken, currentAppointmentId, consultationMinutes, updatedAt; authenticated summary with no personal information |
| queue_entries | appointmentId, patientId, doctorId, hospitalId, sessionId, token, status, patientsAhead, positionUpdatedAt, timestamps; owner or assigned staff reads |
| notifications | ownerId, appointmentId, type, generic message, read, createdAt; owner reads / read-state updates |
| audit_logs | actorId, hospitalId, action, targetId, createdAt; hospital-admin reads, backend writes |

## Lifecycle

Booking creates `confirmed`. Check-in atomically validates and records the check-in, then enters `waiting`. Calling a patient marks the appointment `checked_in` (private entry `called`); consultation then transitions to `in_consultation` and `completed`. The separate checked-in timestamp records the actual arrival. A called patient can be deferred back to waiting with a new trailing token or marked `no_show`. An unvisited confirmed appointment can be marked no-show by authorized staff after its start time. Confirmed visits can be cancelled or atomically rescheduled; other changes are rejected.

Queue entry and appointment status are changed in the same transaction. Token allocation/current-patient advancement uses the session document as a serialization point. A queue trigger calculates exact private waiting positions; estimates use that count and consultation duration, including any patient currently being served. UI values are labeled as estimates.

Slot generation uses deterministic doctor/date/minute IDs. A transaction reads existing slots, rejects changes to reserved times/durations, generates a rolling 14-day horizon and blocks obsolete unreserved slots. Operational scheduled extension beyond this bounded horizon is not yet automated.

## Assets

`avatars/{uid}/profile.jpg`: own verified uploads under 5 MB, JPEG MIME type; private reads. `hospital_images/{hospitalId}/{file}.jpg`: public image reads; assigned hospital-admin uploads under 5 MB, JPEG; callable registration validates metadata and limits profile images to eight.

## Local preview

The separate demo store uses `mediflow.demo.appointments.v1` and `mediflow.demo.profile.v1` in SharedPreferences. It has a simplified categorized appointment enum and no privileged roles or backend authority. It is never used as a fallback confirmation after a server failure.

Indexes are supplied in `firestore.indexes.json`. The emulator tests permissions and transactions but does not prove every production query/index/cost characteristic; verify indexes and operational limits before deployment.
