# Digital Legacy merged admin update

This archive is merged into the uploaded `digital_legacy_blue_ui` project.

## Preserved project configuration
- Kept the original Android application ID: `com.example.legacy`.
- Kept the matching `android/app/google-services.json`.
- Kept the original `lib/firebase_options.dart`, app theme, authentication, family repository, document repository, and other existing screens unless an admin integration change was required.
- Did not include `.dart_tool`, build output, or platform ephemeral caches.

## Admin integration added
- Admin Dashboard route and dashboard entry visible only to accounts with the Firebase custom claim `admin: true`.
- Shared Vault route and grant-checked nominee document viewer.
- Callable Cloud Function `reviewDeathRequest`.
- First-admin custom-claim helper `functions/set_admin.js`.
- Firestore rules with admin review access, nominee-slot `existsAfter/getAfter` validation, and active vault grant enforcement.

## Before running
1. Extract this ZIP.
2. From the project root run `flutter pub get`.
3. Run `flutter analyze`.
4. Confirm the Android package ID and Firebase config still match. This merged project preserves `com.example.legacy`.
5. Publish `firestore.rules` in Firebase Console.
6. Deploy Cloud Functions with Firebase CLI after reviewing Blaze billing and quotas.
7. Assign the first admin custom claim using the secure procedure in `ADMIN_SETUP.md`.

The Flutter app and backend have not been run against your Firebase project as part of this merge. `pubspec.lock` will be updated by `flutter pub get`.
