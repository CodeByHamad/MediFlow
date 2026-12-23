# Size, responsiveness and authentication — 23 December 2026

The initial workspace contained 4,811,978,039 bytes (4.48 GiB). It was mostly development output rather than app source:

| Item | Initial bytes | Purpose |
| --- | ---: | --- |
| `build` | 2,933,224,082 | Debug APK copies, native debug engines, compiled assets, previous builds |
| `.dart_tool` | 1,310,010,946 | Repeated Dart compilation snapshots and generated build state |
| `.pub-cache` | 317,543,912 | Downloaded Dart/Flutter dependencies |
| `functions` | 228,371,193 | Mostly downloaded Node dependencies for emulator tests |
| Source and assets | A few MB | The application itself |

The old universal debug APK was 251,860,860 bytes. Debug output includes development instrumentation and multiple CPU architectures; folder size is not installed application size.

## Changes

- Build an arm64 release APK with Dart ahead-of-time compilation, icon tree shaking, code minification and resource shrinking. Use release mode when assessing runtime responsiveness.
- Remove the unused Google Fonts dependency; Inter is already bundled locally.
- Cache the two theme objects and subscribe the app root only to the dark-mode preference. Catalog, queue and appointment updates no longer rebuild the theme. A regression test verifies this behavior.
- Skip loading the local demo repository from disk when starting a connected build.
- In Spark, load the protected role profile and validate the Auth account concurrently, avoiding a forced claim-token refresh and a separate serial profile fetch. Disabled/deleted account errors still block access. Existing profiles remain available during network outages. Initial loading times out with a recoverable error instead of waiting indefinitely.
- Reject unknown roles and empty staff identifiers. Spark uses protected profile membership; the Functions mode still uses trusted claims and email verification. Registration continues to return to login, and cloud login goes to the account's dashboard without mandatory email verification, as requested.
- Bound optional push-token cleanup before logout so a slow connection cannot indefinitely delay local sign-out. Password-reset responses do not expose a missing-account error.

## Verification

Flutter coverage includes all three roles, pending/inactive accounts, missing profiles, unknown roles, blank staff identifiers, claim/profile authority, logout stream cancellation, startup timeout/reconnection and theme rebuild isolation.

The isolated Auth/Firestore emulator suite verifies registration, login without mandatory email verification, sign-out, wrong passwords, duplicate emails, password reset and one-time reset-code consumption, disabled accounts (new login and existing-session reload), secondary-app registration, hospital isolation and appointment permissions. It never uses real accounts or sends real reset emails.

Results: static analysis clean, 49 Flutter tests passed, and all 32 isolated authentication/security checks passed. Logs are preserved in `artifacts/verification`.

Run backend checks from `functions` after `npm ci`:

```powershell
firebase emulators:exec --config ../firebase.auth-test.json --project demo-mediflow-auth-review --only auth,firestore "node --test test/authentication.test.js test/hospital_rules.test.js test/spark_rules.test.js"
```

## Keep the workspace small

```powershell
# Build and keep one optimized APK, then remove generated build output.
./tools/build_release.ps1 -CleanAfterBuild

# Also remove optional downloaded backend packages and unused Dart versions.
./tools/clean_project.ps1 -RemoveBackendCache -PruneUnusedPackages

# Create a small source archive for sharing.
./tools/package_source.ps1
```

Cleanup preserves source, Firebase configuration, required Dart packages and the original sample-data backup. Files ending in `.local.json` under `build` are copied to `backups` before build output is deleted. Keep the release APK in `artifacts` before cleanup. Backend packages can be restored with `npm ci --prefix functions`; the emulator launcher also restores them automatically. Future development builds recreate generated caches normally.

The source archive excludes generated files, downloaded packages, backups, signing files and local Firebase configuration. The original project retains its configuration. Release signing currently uses the existing development key; configure a private distribution key before publishing to an app store.

The phone was unavailable and the user chose to continue without it. The release APK is supplied for installation; this review does not claim on-device frame-rate or startup benchmarks.
