// Usage: node scripts/set-admin.js USER_UID [--revoke]
// Credentials: GOOGLE_APPLICATION_CREDENTIALS or FIREBASE_SERVICE_ACCOUNT_JSON.
require('dotenv').config();
const admin = require('firebase-admin');

async function main() {
  const uid = process.argv[2];
  if (!uid || uid.startsWith('--')) throw new Error('Usage: node scripts/set-admin.js USER_UID [--revoke]');
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  admin.initializeApp(raw ? {credential: admin.credential.cert(JSON.parse(raw))} : {});
  const user = await admin.auth().getUser(uid);
  const claims = {...user.customClaims};
  if (process.argv.includes('--revoke')) delete claims.admin;
  else claims.admin = true;
  await admin.auth().setCustomUserClaims(uid, claims);
  console.log(`Admin access ${claims.admin ? 'granted' : 'removed'} for ${user.email || uid}. Sign out and sign in again.`);
}
main().catch((error) => { console.error(error.message); process.exitCode = 1; });
