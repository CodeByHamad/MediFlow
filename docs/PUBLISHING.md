# Publishing MediFlow

- Repository: https://github.com/CodeByHamad/MediFlow
- Live web app: https://mediflow-care-20261220.web.app
- Android download: https://github.com/CodeByHamad/MediFlow/releases/latest/download/MediFlow-Android-arm64.apk

The public web app uses Firebase Hosting and the existing protected Firestore backend. GitHub holds the source and Android releases. CI validates the Flutter source; it does not silently replace the connected app with a locally seeded demo build.

## Web deployment

Register a Firebase web app and place its client options in ignored `firebase.web.local.json`. The project ID must match the backend where Authentication and the correct Firestore rules are configured.

```sh
flutter pub get
flutter build web --release --no-web-resources-cdn --dart-define-from-file=firebase.web.local.json
firebase deploy --only hosting --config firebase.hosting.json --project YOUR_PROJECT_ID
```

Firebase Hosting rewrites application routes to `index.html` and avoids stale caching of the bootstrap and main JavaScript. Deploying hosting does not change database rules or user records. Use `firebase.spark.json` separately if you intend to deploy the direct-Firestore backend rules.

## Android releases

The optimized Android arm64 APK is supplied as a GitHub Release asset instead of committing build output to source history. Publish the matching SHA-256 checksum beside it. Version tags should match `pubspec.yaml` and point to the source used for the build.

The current Android release uses the existing development signing key. Configure and protect a private distribution key before app-store publication. Local Firebase settings, signing files, personal tokens, account data, backups, SDK caches, and generated files must remain excluded from Git.
