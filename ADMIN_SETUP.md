# Digital Legacy — Admin Dashboard and Death Verification Workflow

This package includes the Flutter admin UI, Firebase callable Cloud Function, first-admin setup script, and a complete Firestore rules file merged with the rules supplied for this project.

## Included workflow

1. A registered nominee submits a death certificate. The request is stored with `status: pending`.
2. An account with the Firebase custom claim `admin: true` sees the request in the in-app Admin Dashboard.
3. The admin previews the certificate and approves or rejects the request.
4. The callable Cloud Function validates the admin claim, pending request, and nominee mapping.
5. Approval updates the request and creates `users/{ownerId}/vaultAccess/{nomineeUid}`. Rejection creates no grant.
6. The nominee can open the shared vault only when the active grant exists. Firestore rules enforce document reads; client apps cannot create or edit grants.

## A. Copy the project

Extract this ZIP to a new folder. Keep a backup of your current project before replacing anything. This is a project update archive, not a Firebase deployment.

## B. Publish Firestore rules

1. Open Firebase Console → Firestore Database → Rules.
2. Open `firestore.rules` from this project ZIP.
3. Replace the existing rules with the complete file and click Publish.
4. The rules include the nominee transaction fix (`existsAfter` / `getAfter`), admin request reads, active nominee vault grants, and deny-by-default behavior.

## C. Install Flutter dependencies

From the project root in PowerShell:

```powershell
flutter pub get
flutter analyze
flutter build apk --debug
```

The app uses the Firebase project configuration already present in this archive. Confirm `android/app/google-services.json` belongs to the same Firebase project and matches the Android `applicationId`.

## D. Deploy Cloud Functions

Cloud Functions deployment generally requires the Firebase Blaze (pay-as-you-go) plan. Review billing and quotas before enabling it.

Install Firebase CLI and sign in:

```powershell
npm install -g firebase-tools
firebase login
```

From the project root:

```powershell
cd functions
npm install
cd ..
firebase deploy --only functions
```

The callable function is `reviewDeathRequest` in `us-central1`. The Flutter client uses the default `us-central1` Functions instance.

## E. Assign the first administrator (one-time)

1. Create the admin account in Firebase Authentication and verify its email.
2. In Firebase Console → Authentication → Users, copy that account's UID.
3. In Firebase Console → Project settings → Service accounts, generate a private service-account key. Store it outside the project folder. Never upload it, commit it, or put it in the Flutter app.
4. In PowerShell, from the project root, run (replace paths and UID):

```powershell
$env:GOOGLE_APPLICATION_CREDENTIALS="C:\secure\service-account.json"
node functions/set_admin.js YOUR_ADMIN_UID
Remove-Item Env:GOOGLE_APPLICATION_CREDENTIALS
```

5. Sign out of the app and sign back in with that admin account so its refreshed ID token contains `admin: true`. The Admin Dashboard entry should then appear.

## F. End-to-end test

- Normal account: no Admin Dashboard entry; direct `/admin` access must be denied.
- Nominee account: submit a test certificate; status should show Pending review.
- Admin account: open Admin Dashboard, inspect the request, approve it.
- Confirm request status is `approved` and a `vaultAccess/{nomineeUid}` grant exists with `active: true`.
- Sign in as nominee and open the shared vault. Confirm documents are readable.
- Test rejection separately: status becomes `rejected` and no grant is created for that request.
- Confirm ordinary clients cannot update death requests or create, edit, or delete grants.

## Important security and production notes

- Never set `admin: true` from Flutter/client code. Only a trusted Admin SDK environment should assign custom claims. Protect and revoke the service-account key after use.
- Cloud Function approval is a human review workflow; it does not independently prove that a death certificate is genuine.
- The existing app stores the certificate as Base64 in Firestore. Base64 is encoding, not encryption. Before production, migrate certificate files to private Cloud Storage with restrictive Storage rules and store only a file path/metadata in Firestore.
- Current approval grants read access to all documents in that owner's vault. If consent should be limited to selected categories/documents, implement scoped grants before production.
- Firestore rules and Cloud Functions are deployed separately. Publishing rules alone will not deploy the function or assign an admin claim.

## Validation status

The source package was inspected and assembled, but it has not been deployed to your Firebase project or built on your Windows machine in this session. Run the commands above and share the first error if any command fails.
