# Nectar Egypt

Flutter grocery store for Android, iOS and web, with Firebase Authentication/Firestore and an Express order API.

**Start here:** [Arabic setup and development guide](PROJECT_GUIDE_AR.md).

## Current implementation

- Customer catalog, search, cart, favorites, addresses, order history and tracking.
- Administrator-only dashboard inside the same app: overview, products, orders and promotions.
- Product creation/editing, discounts, image upload or HTTPS URL, stock, search and visibility filters.
- Product deletion archives the record and removes it from the catalog while retaining historical order references.
- Server-validated COD checkout, cancellation and order transitions; client order/inventory writes are denied.
- Paymob integration is opt-in (`ENABLE_PAYMOB=true`) and requires sandbox verification before real payments.

## Run locally

```powershell
flutter pub get
flutter run -d chrome
```

Until Firebase is configured, the store shows a sample catalog. Authentication and administrator operations require a real Firebase project. The current Firebase options contain placeholders.

For checkout, reviews and order management, start `server/` with Firebase Admin credentials and run:

```powershell
flutter run -d chrome --dart-define=BACKEND_URL=http://localhost:8080
```

## Verification

```powershell
flutter analyze
flutter test
flutter build web --release
cd server
npm ci
npm test
```

## Project map

- `lib/features/admin/`: dashboard, product/promotion editors, Firestore administration.
- `lib/features/products/`: catalog models, screens and sample products.
- `lib/features/cart/`, `orders/`, `auth/`, `addresses/`: customer flows.
- `server/`: supported API for orders, payments, reviews and administrator setup.
- `firestore.rules`, `storage.rules`: access controls; deploy them to your Firebase project.
- `functions/`: legacy alternative backend, not used by the supported setup. It has not received the server hardening changes; do not deploy it for this workflow.

## Release status

This is a development build, not a verified production deployment. Firebase/Paymob credentials, live rules deployment, device testing, notification setup, complete Arabic translation, real store policies/contact information, refunds, retry-safe order submission, and production monitoring remain launch work. See the Arabic guide for the full checklist. Pricing and hosting allowances depend on your provider and project; this repository does not guarantee free hosting or SMS/Storage usage.
