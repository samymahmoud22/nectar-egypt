# Firebase and order API setup

The complete step-by-step Arabic walkthrough is in [PROJECT_GUIDE_AR.md](PROJECT_GUIDE_AR.md).

1. Create/configure Firebase Authentication (Email/Password) and Firestore.
2. Run `flutterfire configure` for Android/iOS/web to replace the placeholder options.
3. Deploy `firestore.rules` and indexes with `firebase deploy --only firestore`.
4. If using uploaded product images, enable Firebase Storage and deploy `storage.rules` with `firebase deploy --only storage`. HTTPS image links work without uploads.
5. Install dependencies in `server/` with `npm ci`. Configure Firebase Admin credentials via `GOOGLE_APPLICATION_CREDENTIALS` (a file outside the repository) or `FIREBASE_SERVICE_ACCOUNT_JSON`.
6. Start the API with `npm start`. Configure `BACKEND_URL` in the Flutter run/build command.
7. Create your user in the app, copy the UID from Firebase Authentication, then run `npm run admin -- YOUR_UID` inside `server/`. Sign out and sign back in. Open Account > Merchant Admin Dashboard.
8. Add products from the dashboard, or explicitly add the sample catalog to an empty store.

## Paymob

Keep `ENABLE_PAYMOB=false` until sandbox tests succeed. Configure `PAYMOB_SECRET_KEY`, `PAYMOB_PUBLIC_KEY`, card/wallet integration IDs, `PAYMOB_HMAC_SECRET`, and `PUBLIC_BASE_URL` on the API host. Point the processed callback to `/api/webhooks/paymob`. Then enable Paymob in a sandbox environment and verify success, failure, pending, duplicate callback and cancellation cases.

Payment success is accepted only after the server webhook updates the order. The webhook checks HMAC, amount, currency and integration. If payment arrives for a cancelled/unfulfillable order, it records the payment and flags `needsRefund`; a merchant must resolve the refund manually. There is no automatic refund API in this build.

## Important migration change

Customers and administrators no longer write orders directly through Firestore. Checkout (including COD), cancellation, reviews and order-status updates require the API. Deploy the updated API, app and rules together. Do not reuse the legacy `functions/` implementation with these rules.

No billing or free-plan guarantees are made. Check the provider console for your project's current Auth, SMS, database, Storage and hosting requirements.

References: [Firebase custom claims](https://firebase.google.com/docs/auth/admin/custom-claims), [Firestore transactions](https://firebase.google.com/docs/firestore/manage-data/transactions), [Storage rules](https://firebase.google.com/docs/storage/security/rules-conditions).
