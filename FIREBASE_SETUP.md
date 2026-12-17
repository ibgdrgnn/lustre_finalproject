# RefillRonda Firebase data layout

## Android registration

The supplied Firebase configuration belongs to project `refillronda` and the Android package `com.refillronda_application`. Keep the matching `applicationId` in `android/app/build.gradle.kts` and the configuration at `android/app/google-services.json`.

## Finding records in Firestore

Open **Firestore Database → Data** in the RefillRonda project. Each sequence starts at 1 and uses at least four digits. The initial catalog follows product and scent order. Other existing records were numbered oldest first, with the document path as the tie breaker. Codes remain assigned when accounts are disabled, orders cancelled, bottles returned or products archived.

| Record | Example path | Lookup |
| --- | --- | --- |
| Customer | `customers/CUST-0001` | The document ID matches `customerCode`. The admin panel can still search by name. |
| Sign-in | `customers/CUST-0001` | `authUid` identifies the signed-in user. Only the owner of an active profile and an admin can read it. |
| Order | `customers/CUST-0001/orders/ORD-0001` | The document ID and `orderNumber` match. Search the orders collection group across customers. |
| GCash proof | `customers/CUST-0001/orders/ORD-0001/paymentProofs/gcash` | The receipt has the same `orderNumber`. |
| Bottle | `customers/CUST-0001/bottleRecords/BTL-0001` | `bottleCode` matches the document ID. `orderId` and `orderNumber` identify the order. New QR passes include the original `borrowedAt` timestamp to distinguish loans that reuse a bottle number. Staff can still look up the visible number manually. |
| Subscription | `customers/CUST-0001/subscriptions/current` | Plan and status. |
| Notifications | `customers/CUST-0001/notificationReads/customer` or `adminAccounts/ADMIN-0001/notificationReads/admin` | Customer field `readOrderNotifications` lists order updates already marked as read. The actual orders are stored separately. |
| Catalog | `products/PROD-0001` | Each variety has a permanent ID. Favorites, order lines, bottles and inventory alerts use it. Filter on `isActive == false` for archives. |
| Audit | `auditLogs/LOG-0001` | Sort by server field `createdAt`. Action, subject and target identify the affected record. |
| Admin counters | `idCounters/admin` | `products` and `logs` hold the last numbers issued. The admin app updates them in the same transaction as the affected records. |
| Store | `settings/shop` | Shop details and delivery fees. |

The app increments `idCounters/customers.last` with the first profile write and `idCounters/checkout.orders` and `bottles` with checkout in Firestore transactions. Keep these counters intact. The former `sequences` collection was renamed to `idCounters` without resetting any values. Older builds must be updated before registration, checkout and admin changes. Install the updated app on customer and admin devices. Older builds cannot load the new customer paths. Use the updated app for sign-in, account administration and notifications. Authentication UIDs have not changed.

## Sequential migration and recovery

The 13 December 2026 migration assigned 3 customer codes, moved 12 orders, 2 nested receipts and 6 bottle records, and updated linked audit entries and notification markers. It created two sequence documents. That step retained all 54 original business records. Existing audit timestamps, actors, actions and details are preserved.

The protected pre-numbering snapshot is `%LOCALAPPDATA%\RefillRonda\Backups\firestore-2026-12-13T15-06-00-373Z.dpapi`. It contains Firestore data and the prior rules, encrypted using Windows DPAPI for this Windows account. It excludes Firebase Authentication credentials and external Cloudinary files. Keep it outside source control.

From the project root, `node tool/sequential_ids.cjs preview firestore-2026-12-13T15-06-00-373Z.dpapi` previews the conversion locally. The utility refuses to reset existing sequences. The restore command requires the original rules and exact migrated data. Do not roll back after new activity without reconciling those changes, the app version and the rules. The earlier `firestore_layout.cjs` migration is superseded and supplies the shared backup utilities.


The second migration on 13 December 2026 converted 10 product families and 7 overrides into 39 varieties. Codes run from `PROD-0001` through `PROD-0039`, including archived `PROD-0026`. It assigned `LOG-0001` through `LOG-0010` and initialized the admin counters. Two older Fresh lemon order lines point to the Lemon variety and retain their original receipt wording.

The encrypted snapshot immediately before this conversion is `%LOCALAPPDATA%\RefillRonda\Backups\firestore-2026-12-13T15-14-33-391Z.dpapi`. Run `node tool/product_log_ids.cjs preview firestore-2026-12-13T15-14-33-391Z.dpapi` for an offline preview. The migration is complete. Both migration tools are one-time utilities. For recovery, preserve a fresh backup and reconcile subsequent writes and rules before restoring. Never reset the counters or rerun the migrations on a numbered database.

### Customer path migration

On 13 December 2026 the three customer profiles and all their nested records moved to paths under `customers/CUST-0001` through `customers/CUST-0003`. Four customer audit targets now use the same codes. Admin notification history moved to `adminAccounts/{uid}/notificationReads/admin`. The database had 79 records before the move and 82 after adding three private sign-in links. Existing Firebase Authentication identities and access flags stayed unchanged.

The protected backup is `%LOCALAPPDATA%\RefillRonda\Backups\firestore-2026-12-13T15-33-53-842Z.dpapi`. For an offline check run `node tool/customer_paths.cjs preview firestore-2026-12-13T15-33-53-842Z.dpapi`. Recovery requires reconciling newer writes and restoring matching rules and client versions. The data restore command alone does not revert rules. This describes the previous layout. Use the current reset instructions below for the active database.

### Customer reset on 14 December 2026

The customer reset cleared three profiles, their three sign-in links, 12 orders, two payment proofs, six bottle records, one subscription and one customer notification record. It preserved the shop, catalog, audit history, admin data, existing Firebase Authentication accounts and Cloudinary files. The encrypted pre-reset backup is `%LOCALAPPDATA%\RefillRonda\Backups\firestore-2026-12-13T15-54-48-464Z.dpapi`. Any recovery must reconcile later activity and current ownership rules before reusing customer numbers.

The first explicit customer sign-in or registration after the reset creates `CUST-0001`. A restored session without a profile must sign in again. Existing Firebase emails should use sign-in. Use an unused email for a new registration. Older app builds require an update.

The app finds an active profile by its immutable `authUid`. The private `idCounters/registrationGuard` document only holds one-way registration flags. These flags prevent two profiles for the same login and preserve the blocks for the two previously disabled logins. They contain no customer code. Existing profiles can be disabled and re-enabled through the admin panel. For a previously disabled login with no remaining profile, an authorized operator would need to remove only that login’s flag to allow a fresh registration. The key is the letter `u` followed by the lowercase SHA-256 hex digest of its UTF-8 Firebase Authentication UID.

For a fresh, empty Firestore project, initialize `idCounters/customers` with integer `last` set to zero, `idCounters/registrationGuard` as an empty document, and `idCounters/checkout` with integers `orders` and `bottles` set to zero. Checkout writes the ordering customer code alongside the counters for ownership verification. Never reinitialize these documents on an active database.

Run `firebase emulators:exec --only firestore --project demo-refillronda "node tool/customer_rules_test.cjs"` from the project root to test local access rules.

### Order, bottle and audit reset on 14 December 2026

The customer reset left the orders and bottle collections empty. A separate reset cleared the 10 historical audit entries, the admin’s order and return notification markers, and the three counters for orders, bottles and audit logs. The next numbers are `ORD-0001`, `BTL-0001` and `LOG-0001`. The catalog retained 39 products. The protected pre-reset backup is `%LOCALAPPDATA%\RefillRonda\Backups\firestore-2026-12-13T16-09-31-040Z.dpapi`. Keep earlier data separate from new records with reused numbers.

## Firestore collections

- `products/{productId}`: `name`, `category`, `scent`, `prices` (three numbers for 500 mL, 1 L, and 2 L), `description`, and optional `stockLabel` and `isActive`.
- `customers/CUST-0001`: customer email/name, reward points, and order count.
- `customers/CUST-0001/orders/{orderId}`: line items, subtotal, bottle deposits, fulfillment method, schedule, payment method, delivery address, status, and creation time.
- GCash orders include `hasGCashProof: true` and start with `paymentStatus: Pending review`. The same batch saves the JPEG screenshot as an `image` blob under `customers/CUST-0001/orders/{orderId}/paymentProofs/gcash`. The customer subcollection rules cover this document. Admins can open the screenshot from Orders to check the reference number. A screenshot does not confirm payment automatically.
- `customers/CUST-0001/bottleRecords/{recordId}`: linked order, product/size, deposit, return-by date, and return status.
- `customers/CUST-0001/subscriptions/current`: selected plan, status, and last update time.

Use **Admin → Products** to add each variety. The app assigns a document ID and an integer `sequence`. `catalogKey` preserves the original variety key for built-in items. In a new empty project, initialize `idCounters/admin` with integer fields `products` and `logs` both set to zero before loading the default catalog.

## Admin account

The original admin uses `adminAccounts/ADMIN-0001`. Its `notificationReads/admin` document holds order, stock and return read markers. The app maps the original Authentication UID to this code in `admin_access.dart`. Keep the matching owner check in `firestore.rules` in sync. Audit entries retain the signed-in UID in `actorId` for verification and display the matching admin code in the app.

## Admin audit log

Open **More → Business → Audit log**. The list shows the latest 50 changes first. Search and filters apply to loaded records. Use **Load older changes** to extend the search. Tap a record for its date and details. The app skips name resolution for audit events that predate the current customer profile.

The updated Flutter app writes each supported admin change and its numbered `auditLogs/{entryId}` document in the same transaction. This covers order status and delivery changes, refund reviews, bottle returns and corrections, products and stock, customer access and shop settings. Loading the default catalog creates one summary. Earlier audit entries retain their original authors and timestamps. Direct console edits, sign-ins and read-only activity are outside the app log.

Firestore rules restrict read and create to admins, verify the signed-in UID, email and server timestamp, and deny edits and deletions from the app. The app generates the change description. This is an operational history, not an independent record of all database writes. Publish the audit rules before using the updated app on another project or the associated admin saves will fail.

## Security rules

Everyone uses the same sign-in screen. After Firebase authenticates the account, the configured admin UID or a verified match for the admin email opens the dashboard. Other accounts open the customer app. Keep the identity checks in `lib/core/admin_access.dart` and `firestore.rules` in sync.

Publish `firestore.rules` in **Firebase Console → Firestore Database → Rules**. Admins can manage products, settings and customer records. Customers can read products and manage their own records.

Enable both **Email/password** and **Google** in **Firebase Console → Authentication → Sign-in method**. For Google, set a support email before saving the provider. Google sign-in also requires the SHA-1 fingerprint for each Android signing certificate (debug, release, and Play App Signing, as applicable) to be registered on the Android app in Firebase project settings. After changing OAuth or SHA fingerprints, download the updated `google-services.json` and replace `android/app/google-services.json`; it must include a web OAuth client. The app creates customer profiles after registration or sign-in.
