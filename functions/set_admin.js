// Run locally with a Firebase service-account key that is NEVER committed.
// PowerShell example:
// $env:GOOGLE_APPLICATION_CREDENTIALS="C:\\secure\\service-account.json"
// node functions/set_admin.js FIREBASE_AUTH_USER_UID
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const uid = process.argv[2];
if (!uid) {
  console.error('Usage: node functions/set_admin.js FIREBASE_AUTH_USER_UID');
  process.exit(1);
}

initializeApp({ credential: applicationDefault() });
getAuth().getUser(uid)
  .then(async (user) => {
    await getAuth().setCustomUserClaims(uid, {
      ...(user.customClaims || {}),
      admin: true,
    });
    console.log(`Administrator claim assigned to ${uid}. Sign out and sign in again in the app.`);
  })
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  });
