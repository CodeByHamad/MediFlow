# MediFlow implementation plan

## Scope and visual direction

Start with a runnable Flutter foundation and an interactive patient GUI. Use an iOS-inspired visual language: soft grouped backgrounds, refined teal accents, restrained rounded surfaces, generous whitespace, and a floating navigation dock. Material 3 remains the accessible component foundation. Support compact phones, tablets, desktop/web, and light/dark themes.

## Delivery sequence

1. Foundation: Flutter scaffold, dependency resolution, theme tokens, shared widgets, Riverpod injection, GoRouter navigation, typed models, repository interface, explicit local demo environment.
2. Patient GUI: dashboard, searchable/filterable doctor and hospital discovery, doctor details, validated booking, appointment details/cancellation, local queue demonstration, profile/preferences, notification center.
3. Firebase foundation: opt-in initialization through environment configuration, deny-by-default rules, indexes, setup and schema documentation. No live healthcare operations before trusted backend implementation.
4. Verification: format, analyzer, focused booking/state and responsive widget tests, web build where supported. Record actual results and limitations.
5. Later phases: authenticated onboarding and server-controlled roles; doctor/admin experiences; transactional booking/rescheduling; trusted QR check-in, queue mutations, FCM and offline safeguards; emulator seed and security-rule tests.

## Architecture

`lib/app` owns theme and routes. `lib/core` owns reusable UI and environment bootstrap. Feature folders separate domain models/repository contracts, data implementations, state controllers, and presentation. Providers inject repositories into controllers so the local demo can be replaced without rewriting screens.

## External configuration

No Firebase project configuration or credentials have been supplied. Default startup must work without them. Demo data is fictional and local; demo actions must be visibly labeled and never represented as server-confirmed healthcare appointments. Firebase mode requires project registration, FlutterFire configuration and authorized backend workflows. Android builds require an Android SDK; iOS builds require macOS/Xcode.
