# PROJECT: MediFlow – Smart Hospital & Patient Management System

## 1. Role and Objective

Act as a senior Flutter developer, Firebase backend engineer, software architect, and professional UI/UX designer.

Develop a complete, functional, scalable, and visually polished mobile application named **MediFlow**.

MediFlow is a multi-hospital healthcare platform that connects patients, doctors, and hospital administrators. It enables appointment booking, doctor scheduling, hospital management, QR-based patient check-in, and real-time patient queue management.

The application must follow professional software engineering practices and resemble a production-quality healthcare application rather than a basic academic project.

Do not create a static UI prototype. Implement functional screens, navigation, Firebase integration, business logic, validation, and role-based access control.

## 2. Technology Stack

Use the following technologies:

- Flutter and Dart
- Firebase Authentication
- Cloud Firestore
- Firebase Cloud Storage
- Firebase Cloud Messaging
- Firebase Cloud Functions where necessary
- Firebase Security Rules
- Riverpod for state management
- GoRouter for navigation
- Material 3
- Google Fonts
- Lucide icons or another consistent professional icon library
- fl_chart for analytics
- qr_flutter for QR code generation
- mobile_scanner for QR scanning
- Geolocator for location services
- Google Maps integration where applicable
- Cached Network Image
- Intl for date and time formatting

Use compatible, stable package versions.

## 3. Software Architecture

Implement a scalable, feature-first Clean Architecture with proper separation of concerns.

Suggested directory structure:

```text
lib/
├── main.dart
├── firebase_options.dart
├── app/
│   ├── app.dart
│   ├── router/
│   └── theme/
├── core/
│   ├── constants/
│   ├── errors/
│   ├── services/
│   ├── utilities/
│   ├── extensions/
│   └── widgets/
├── features/
│   ├── authentication/
│   ├── onboarding/
│   ├── patient/
│   ├── doctor/
│   ├── hospital_admin/
│   ├── hospitals/
│   ├── departments/
│   ├── appointments/
│   ├── scheduling/
│   ├── queue_management/
│   ├── notifications/
│   ├── analytics/
│   └── profile/
└── shared/
    ├── models/
    ├── providers/
    └── widgets/
```

Each major feature should contain appropriate data, domain, and presentation layers.

Requirements:

- Reusable components
- Repository pattern
- Dependency injection through Riverpod
- Strongly typed data models
- Centralized theme management
- Centralized error handling
- Null safety
- Asynchronous state management
- Consistent naming conventions
- Minimal code duplication
- Separation of business logic from UI
- Maintainable and testable code

Avoid placing all application logic inside widgets or creating excessively large Dart files.

## 4. Professional UI/UX Design System

The graphical user interface is a critical requirement.

Create a premium, modern, minimal, trustworthy healthcare design inspired by high-quality commercial healthcare applications.

The application must not look like a default Flutter template.

### Color Palette

Use a consistent healthcare-oriented palette:

- Primary: #0D9488
- Primary Dark: #0F766E
- Secondary: #2563EB
- Background: #F8FAFC
- Surface: #FFFFFF
- Primary Text: #0F172A
- Secondary Text: #64748B
- Border: #E2E8F0
- Success: #16A34A
- Warning: #F59E0B
- Error: #DC2626

Use semantic colors consistently. Avoid excessive gradients, unnecessary colors, and distracting decorative elements.

### Typography

Use Inter or Manrope as the primary font.

Create a consistent typography hierarchy for:

- Page titles
- Section headings
- Card titles
- Body text
- Supporting text
- Labels
- Captions
- Button text

### Layout and Spacing

Use a consistent 4px or 8px spacing system.

- Standard page padding: 20–24px
- Card corner radius: 16px
- Input corner radius: 12px
- Button corner radius: 12px
- Minimum interactive touch target: 48px
- Subtle shadows
- Clean visual separation
- Generous whitespace
- Proper alignment
- Consistent component dimensions

Avoid overcrowded screens, inconsistent margins, oversized headings, excessive shadows, and unnecessary borders.

### Reusable UI Components

Create a centralized component library containing:

- Primary and secondary buttons
- Custom text fields
- Search fields
- Dropdown selectors
- Doctor cards
- Hospital cards
- Appointment cards
- Department cards
- Statistics cards
- Status badges
- Date selectors
- Time-slot selectors
- Custom navigation bars
- Confirmation dialogs
- Bottom sheets
- Loading skeletons
- Empty-state components
- Error-state components
- Notification tiles
- Profile components

### UX Requirements

Every screen must support appropriate:

- Loading states
- Empty states
- Error states
- Success feedback
- Form validation
- Pull-to-refresh
- Keyboard handling
- Responsive layouts
- Safe areas
- Smooth transitions
- Accessible color contrast
- Readable typography
- Consistent navigation

Support different mobile screen sizes without overflow or clipped content.

Provide polished light and dark themes using centralized theme tokens.

## 5. User Roles and Access Control

Implement a single Flutter application with three role-based experiences:

1. Patient
2. Doctor
3. Hospital Administrator

Each role must have its own dashboard, navigation, permissions, and available features.

Patients may register publicly.

Hospital administrators and doctors must be provisioned through a trusted onboarding or administrative process.

Never allow users to grant themselves privileged roles by modifying client-side data or selecting a role during registration.

Use Firebase Authentication and server-controlled role assignments, enforced through Firebase Security Rules.

## 6. Authentication and Onboarding

Implement:

- Branded splash screen
- Professional onboarding screens
- Login
- Patient registration
- Email verification
- Forgot password
- Password reset
- Persistent authentication
- Profile completion
- Role-based redirection
- Logout
- Session handling

Use clean healthcare illustrations or properly licensed visual assets.

Validate all authentication forms and display meaningful error messages.

## 7. Patient Module

### Patient Dashboard

Design a premium patient dashboard containing:

- Personalized greeting
- Profile avatar
- Notification icon
- Hospital and doctor search
- Upcoming appointment card
- Medical specialty categories
- Recommended doctors
- Featured hospitals
- Quick appointment booking
- Live queue shortcut

Keep the layout visually balanced and avoid displaying too many sections at once.

### Hospital Discovery

Patients must be able to:

- Browse registered hospitals
- Search hospitals by name
- Filter by location
- View available departments
- View hospital facilities
- View contact information
- View operating hours
- Browse hospital doctors
- View hospital location

### Doctor Discovery

Implement:

- Doctor search
- Specialty filters
- Hospital filters
- Availability filters
- Consultation fee filters
- Doctor profile details
- Qualifications
- Experience
- Specialization
- Consultation fees
- Available appointment dates

### Appointment Booking

Create a professional step-by-step booking experience:

1. Select hospital.
2. Select department.
3. Select doctor.
4. Select appointment date.
5. Select available time slot.
6. Enter a brief reason for the visit.
7. Review appointment details.
8. Confirm booking.
9. Display confirmation and QR code.

Use calendar selectors, selectable time-slot chips, booking summaries, and clear progress indicators.

Prevent double bookings using atomic Firestore transactions or trusted backend logic.

### My Appointments

Provide categorized appointments:

- Upcoming
- Completed
- Cancelled

Allow patients to:

- View appointment details
- Cancel appointments
- Reschedule appointments
- View appointment QR codes
- Track queue status
- View appointment history

### Patient Profile

Include:

- Profile picture
- Full name
- Date of birth
- Gender, optionally provided
- Phone number
- Email address
- Emergency contact, optionally provided
- Notification preferences
- Theme settings
- Account settings

Collect only information necessary for the application's functionality.

### Patient Navigation

Use a polished bottom navigation bar:

- Home
- Explore
- Appointments
- Profile

## 8. Doctor Module

### Doctor Dashboard

Display:

- Personalized greeting
- Today's appointment count
- Upcoming consultations
- Completed consultations
- Waiting patients
- Current patient queue
- Daily schedule
- Quick actions

### Appointment Management

Doctors can:

- View assigned appointments
- Filter appointments by date and status
- View necessary patient information
- Start consultations
- Complete consultations
- Mark patients as no-show
- Recommend follow-up appointments

### Schedule Management

Doctors can:

- Configure working days
- Set working hours
- Define consultation duration
- Configure breaks
- Block unavailable dates
- Manage leave
- Generate available appointment slots

Ensure schedule changes do not silently invalidate existing bookings.

### Queue Management

Doctors can:

- View checked-in patients
- Call the next patient
- Start consultation
- Complete consultation
- Mark a patient as temporarily unavailable
- View waiting patients

### Doctor Navigation

- Dashboard
- Appointments
- Schedule
- Queue
- Profile

## 9. Hospital Administration Module

### Admin Dashboard

Create a professional enterprise-style dashboard.

Display:

- Total doctors
- Today's appointments
- Waiting patients
- Completed appointments
- Cancelled appointments
- Active departments
- Appointment trends
- Department performance
- Doctor workload
- Recent activity

Use modern statistic cards and readable charts.

### Hospital Management

Administrators can:

- Update hospital information
- Manage hospital images
- Configure operating hours
- Manage facilities
- Update contact details

### Department Management

Administrators can:

- Create departments
- Edit departments
- Activate or deactivate departments
- Assign doctors to departments
- View department statistics

### Doctor Management

Administrators can:

- Provision doctor accounts through a secure backend workflow
- Manage doctor profiles
- Assign departments
- Configure consultation fees
- Manage doctor availability
- Activate or deactivate doctor accounts

### Appointment Management

Administrators can:

- View hospital appointments
- Search appointments
- Filter by doctor, department, date, and status
- Manage cancellations
- Reschedule appointments
- Manage walk-in appointments
- Check patients in

### Analytics

Provide real-time or calculated analytics for:

- Daily appointment volume
- Weekly appointment trends
- Monthly appointment trends
- Appointment completion rates
- Cancellation rates
- Department popularity
- Doctor workload
- Average waiting time

### Admin Navigation

- Dashboard
- Doctors
- Appointments
- Departments
- More

Additional management features should be accessible through organized secondary navigation.

## 10. Smart Patient Queue Management

This is the signature feature of MediFlow.

Implement a real-time digital queue system using Cloud Firestore.

After a patient checks in, assign a unique queue token for the relevant doctor and session.

The patient queue screen must display:

- Hospital name
- Doctor name
- Department
- Patient token number
- Currently serving token
- Number of patients ahead
- Estimated waiting time
- Queue progress
- Current queue status
- Last updated time

Example:

Current Token: A-012

Your Token: A-015

Patients Ahead: 3

Estimated Waiting Time: 25 minutes

The example is illustrative. Actual values must come from the queue data.

Use Firestore real-time listeners to update queue information automatically.

Calculate estimated waiting time using available consultation duration and queue data. Clearly label it as an estimate.

Ensure queue updates are atomic and prevent multiple staff members from accidentally calling the same patient simultaneously.

Do not expose other patients' personal information on public queue screens.

## 11. QR-Based Appointment Check-In

Generate a unique QR code for each confirmed appointment.

The patient can display the QR code from the appointment details screen.

Authorized hospital staff can scan the QR code using the mobile camera.

On scanning:

1. Validate the appointment.
2. Verify the hospital.
3. Verify the appointment status.
4. Verify the applicable check-in window.
5. Prevent duplicate check-in.
6. Mark the patient as checked in.
7. Generate a queue token.
8. Update the queue in real time.

Do not encode sensitive patient information directly in the QR code.

Use an opaque appointment identifier or securely validated token.

## 12. Notification System

Implement Firebase Cloud Messaging and an in-app notification center.

Support:

- Appointment confirmations
- Appointment reminders
- Appointment cancellations
- Appointment rescheduling
- Doctor availability changes
- Queue updates
- Approaching queue turns
- Follow-up reminders

Implement notification preferences and device token management.

Use trusted backend functions for sending notifications.

Avoid including sensitive patient information in lock-screen notifications.

## 13. Firebase Database Design

Design a normalized-enough, scalable Firestore structure suitable for the application's access patterns.

Suggested collections:

```text
users
patients
hospitals
departments
doctors
doctor_schedules
time_slots
appointments
queues
queue_entries
notifications
reviews
audit_logs
```

Include appropriate document relationships using IDs.

Every hospital-specific document must contain or inherit a reliable hospital identifier.

Appointment documents should include fields such as:

```text
appointmentId
patientId
hospitalId
departmentId
doctorId
slotId
appointmentDate
startTime
endTime
consultationFee
currency
reasonForVisit
status
queueToken
createdAt
updatedAt
checkedInAt
completedAt
```

Use server timestamps where appropriate.

Define an explicit appointment lifecycle:

```text
confirmed
checked_in
waiting
in_consultation
completed
cancelled
no_show
```

Enforce valid status transitions.

Handle rescheduling atomically by releasing the previous slot and reserving the new slot.

Create the necessary Firestore indexes and include their configuration files in the project.

## 14. Security Requirements

Implement Firebase Security Rules and backend authorization.

Requirements:

- Patients can access only their own private data and appointments.
- Doctors can access only authorized appointments and necessary patient information.
- Hospital administrators can manage only their assigned hospital.
- Public hospital and doctor profiles must contain only public information.
- Privileged role assignments must not be writable by ordinary users.
- Validate data types and allowed fields.
- Prevent unauthorized appointment status changes.
- Prevent cross-hospital data access.
- Restrict file uploads by ownership, file type, and size.
- Protect queue operations.
- Maintain audit logs for important administrative actions.
- Never hardcode credentials or service account keys.
- Do not expose sensitive information in application logs.

Use fictional patient information for development and demonstrations.

This is an academic healthcare scheduling application, not a certified electronic medical record system. Do not claim regulatory compliance without proper assessment.

## 15. Offline Support

Implement meaningful offline functionality:

- Cache previously loaded hospital information.
- Cache doctor profiles.
- Allow viewing previously loaded appointments.
- Display network connectivity status.
- Synchronize eligible changes when connectivity returns.

Booking, rescheduling, check-in, and queue-changing operations must require successful server confirmation.

Never display an offline booking as confirmed before the backend has accepted it.

## 16. Demo Data

Provide an optional Firebase Emulator-compatible seed script containing realistic fictional data:

- 3 hospitals
- 8 medical specialties
- 20 doctors
- 15 patients
- Multiple doctor schedules
- Available appointment slots
- Sample appointments
- Sample queue entries
- Sample notifications

Use professional, fictional names and realistic hospital descriptions.

Use PKR as the default consultation currency, but make currency configurable.

Do not mix demonstration data with production user data.

Provide documented demo accounts for each role in the emulator environment.

## 17. Testing and Quality Assurance

Implement tests for critical workflows:

- Authentication
- Role-based navigation
- Appointment booking
- Double-booking prevention
- Appointment cancellation
- Appointment rescheduling
- Schedule generation
- QR check-in
- Duplicate check-in prevention
- Queue progression
- Unauthorized access
- Cross-hospital data isolation

Include unit tests, widget tests, and Firebase Security Rules tests where appropriate.

Run:

```bash
flutter pub get
dart format .
flutter analyze
flutter test
```

Resolve errors and significant warnings.

Do not claim that a feature works unless it has been implemented and appropriately verified.

## 18. Implementation Roadmap

Develop the application in structured phases.

### Phase 1: Foundation

- Inspect the existing repository.
- Configure project dependencies.
- Establish architecture.
- Create the design system.
- Create reusable UI components.
- Configure Firebase integration.
- Implement application routing.

### Phase 2: Authentication

- Splash and onboarding
- Authentication screens
- Patient registration
- Role-based authorization
- Role-based navigation

### Phase 3: Patient Experience

- Patient dashboard
- Hospital discovery
- Doctor discovery
- Doctor profiles
- Appointment booking
- Appointment history
- Patient profile

### Phase 4: Doctor Experience

- Doctor dashboard
- Appointment management
- Schedule management
- Queue management

### Phase 5: Hospital Administration

- Admin dashboard
- Hospital management
- Department management
- Doctor management
- Appointment management
- Analytics

### Phase 6: Advanced Functionality

- QR check-in
- Real-time queues
- Notifications
- Offline support
- Location services

### Phase 7: Final Polish

- Security review
- Testing
- Responsive layout review
- UI consistency review
- Performance optimization
- Documentation

## 19. Development Instructions

Before writing code:

1. Inspect the current repository and development environment.
2. Identify existing files and dependencies.
3. Produce an implementation plan.
4. Establish the architecture and design system.
5. Identify any Firebase configuration or external credentials required.

Then proceed with implementation phase by phase.

Do not stop after producing a plan.

Do not unnecessarily overwrite existing working code.

Do not use placeholder buttons, non-functional navigation, fake analytics, or static appointment screens as final implementations.

Where external configuration is unavailable, use the Firebase Emulator or an explicitly labeled development environment and document the missing setup.

Maintain a DEVELOPMENT_STATUS.md file containing:

- Completed features
- Current implementation phase
- Remaining tasks
- Known issues
- Setup requirements
- Testing results

Update this file after every major development phase.

## 20. Required Deliverables

Deliver:

- Complete Flutter source code
- Firebase integration
- Firestore Security Rules
- Storage Security Rules
- Firestore indexes
- Cloud Functions where required
- Demo data seed script
- Unit and widget tests
- Firebase setup instructions
- README.md
- DEVELOPMENT_STATUS.md
- Architecture documentation
- Database schema documentation
- Instructions for running the application
- Instructions for generating an Android APK

## Final Acceptance Criteria

The final application must:

- Look visually professional and consistent.
- Have functional patient, doctor, and hospital administrator interfaces.
- Support multiple hospitals.
- Allow real appointment booking.
- Prevent double bookings.
- Support QR-based check-in.
- Display real-time queue updates.
- Enforce role-based security.
- Handle loading, empty, and error states.
- Use a maintainable software architecture.
- Run successfully on Android after required Firebase configuration.
- Be suitable for a university final project demonstration and a professional software development portfolio.

Prioritize functional correctness, professional UI/UX, security, maintainability, and a polished user experience.

Begin by inspecting the repository and proceed with Phase 1.