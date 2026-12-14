# ہمراہ | Humrah

**Smart University Transport** — ہر راستے میں تمہارے ساتھ

Humrah is a sellable university transport product for Pakistani
universities, built first for Riphah International University, Sahiwal
Campus. It brings live bus tracking, delay alerts, a digital semester
pass, offline QR tickets, boarding attendance, SOS alerts,
announcements and transport-office reports together in English and
Urdu (full RTL mirroring), so students stop waiting blind at stops,
parents can follow the route, and the transport office runs its fleet
from one dashboard.

**Live:** https://hum-raah.web.app (same site also at https://humrah-pk.web.app)
**Version:** 0.13.8

## What is inside

- **Sign-in that works on phones (v0.13.8)** — Google sign-in tries
  the popup first and falls back once to a full-page redirect where
  popups are blocked or unsupported (mobile and in-app browsers),
  completing through the redirect result on return. A popup closed
  by the user shows a clear message instead of redirecting. The
  sign-in page also has an email and password form (sign in, create
  account, forgot password) with English/Urdu validation and error
  messages that include the Firebase error code. Role selection and
  the verification code still come after sign-in; guest demo is
  unchanged. Email sign-in needs the Email/Password provider enabled
  in Firebase Auth.
- **Redeem opens the portion (v0.13.7)** — fixes the live v0.13.6
  failure where a redeemed code was consumed but the verify screen
  stayed: auth-stage changes now replace the Navigator route, the
  redeemed verified/demo record persists locally so reload reopens
  the portion (demo code = labelled demo preview), guest redemption
  is fully local with no connection error, and Back to roles /
  Sign out / Preview demo are pinned, always-visible buttons that
  navigate immediately in guest and signed-in states.
- **Verification codes inside Admin (v0.13.6)** — the whole
  verification-code procedure lives in the Admin panel: create a code
  (role, student ID/email, 1/7/30-day expiry), list
  active/used/expired, copy, share the WhatsApp message, revoke,
  regenerate, and see who redeemed when. No code creation or
  management anywhere else; Demo guide step 1 opens Admin
  Verification codes. Student/Parent/Teacher/Driver only enter a
  code on the verification screen. A code Admin created in Demo on
  this device now redeems after Google sign-in on the same device
  (global on-device store, then Firestore `invites/{code}` when
  signed in; demo codes open a labelled demo preview, never real
  data). Codes accept any case with/without dashes or spaces;
  identifier matching is case-insensitive; bad format / not found /
  wrong identifier / expired / used / revoked show distinct EN/UR
  messages. The university join code from setup (e.g. `RIPHAH-EUXE`)
  opens Transport Office for the first-admin owner email. Back to
  roles / Sign out / Preview demo are large working buttons.

- **One-tap teacher verify (v0.13.5)** — one tap on Verify / Allow boarding completes boarding immediately (big green VERIFIED banner, ticket used, boarded count increments, result auto-scrolls into view); scanning the same code again reads EXPIRED / ALREADY USED with a duplicate-scan alert on the teacher screen and in Alerts. Demo reset restores the sample ticket. `firebase.json` now sends no-cache headers for index.html, version.json and the service worker so visitors always get the latest version.
- **Teacher verify fix (v0.13.4)** — demo sample ticket verifies ONCE with a big VERIFIED / Allow boarding banner, boarded count increments, re-scan reads EXPIRED / ALREADY USED with a duplicate-scan alert in Alerts and on the teacher screen; Demo reset restores the sample. Home next departures scoped to own route for student/parent, stable parent link code per ticket, first-admin name/email in setup, Live Track Try again contrast.
- **Flow + Demo guide (v0.13.3)** — sign-in first (Google or guest
  Demo), then roles (Student, Parent, Teacher, Driver, Transport
  office, Admin/Setup). Real access then needs the verification
  code; guest opens a labelled Demo preview. Home Demo shows a
  "Demo guide — try the whole system" checklist linking every
  feature. Students can NEVER create/book their own ticket: trip
  tickets are allotted only by Admin/Transport Office; students
  only view their allotted ticket.

- **Verification invites** — selecting Student/Parent/Driver/
  Transport office never opens that portion. Real access needs Google
  sign-in plus a single-use verification code the transport office
  issued to that person's student ID or email (`HUM-XXXX-XXXX`,
  expires in 7 days, shareable as a WhatsApp-ready EN/UR message).
  The office creates/lists/revokes invites and sees redeemed status;
  wrong, expired, used or revoked codes stay locked, and a verified
  role cannot be switched by tapping — changing role needs a new
  invite. Sign-out locks again. Guest/demo previews sample data only,
  clearly labelled Demo (demo office creates sample invites and sample
  passes only). Bootstrap: the first transport-office admin is
  created by university IT (Firebase console / first invite); there
  is no backdoor code. Client-side redemption is demo-grade —
  production should redeem atomically in a Cloud Function.
- **Home dashboard** — ہمراہ hero, university header, live stats
  (routes, buses, boarded today, unread alerts), next departures with
  delay status, quick actions, and how-it-works / for-students /
  for-parents / for-university information.
- **Live Track** — the OpenStreetMap map always opens (centred on
  Sahiwal until a GPS fix), with speed, accuracy, last-updated time and
  trail distance shown as "—" until location is found; share-my-location
  link; real live buses shared by drivers through Firestore, with
  freshness shown and stale buses marked after two minutes. Bus
  positions are never simulated. Drivers share from Driver mode or
  Live Track (route picker, start/stop, last sent time); sharing needs
  Google sign-in.
- **Routes** — search and filter, timetable-style detail, QR ticket
  and start-trip actions. The transport office defines its own routes;
  bundled sample routes stay clearly marked.
- **Alerts centre** — announcements, per-route delay alerts (one delay
  value per route, only near departure time), SOS status, parent
  safe-arrival alerts toggle for the Parent role, severity colours and
  an unread badge that clears when Alerts or Announcements opens. SOS
  includes Pakistan emergency numbers (Rescue 1122, Police 15, Edhi
  115) with tap-to-call.
- **More** — profile and role, language switcher, bus pass,
  announcements, transport office, driver mode, ticket scanner, SOS,
  and About / Safety and privacy / Help and FAQ / Contact pages.
- **Delay prediction** learns from trips actually recorded on the
  device; routes with no recorded trips say so.
- **Office-issued bus pass** — students cannot create their own pass
  or set their own fee (anyone could otherwise fake one). Only the
  Transport office role issues a pass, after fee verification, with
  student name/ID, route, semester, fee, paid toggle and optional
  receipt number; it is valid 180 days and the office can revoke it.
  Students/parents/guests only view an issued pass; with none they see
  a clearly labelled SAMPLE preview whose QR the scanner rejects.
  The pass QR carries pass id, student id, route and expiry plus a
  SHA-256 checksum over those fields and an app salt, so edited or
  faked QR data fails validation in the scanner (sample, tampered,
  expired and not-office-issued codes all show NOT VALID with the
  reason). Honest limit: the salt ships in the app, so this is
  demo-grade tamper evidence — production must sign passes on a
  server with a private key. When the office is signed in, issued
  passes also sync to Firestore `passes/{passId}` (best effort;
  offline issuing works locally and sync status is shown).
- **Unique trip tickets + teacher verifier** — one ticket per
  allotted trip with a never-reused ID, student name/ID, route,
  date/time, seat and payment detail. The QR rotates every 30
  seconds (countdown + live clock on the ticket), so a WhatsApp
  screenshot expires within 30 seconds and scans as EXPIRED
  SCREENSHOT. Teachers (invite-verified role) scan to see student,
  trip and payment detail, then Verify/Allow boarding, which makes
  the ticket USED immediately; scanning again shows EXPIRED /
  ALREADY USED with who verified and when, and creates a
  duplicate-scan alert for teacher/admin. Unpaid tickets show a
  payment-pending warning and can be denied. Production should use
  server-signed rotating tokens. Student/parent data is scoped to
  their own route, bus, stops/ETA, ticket/pass and route alerts;
  route CRUD, all students/drivers/fees/tickets/invites are
  office-only. Parent sees only their child's route/bus/ticket.
- **Demo vs Production + university workspaces** — demo/sample data
  is only for the owner checking the app, in a separate labelled
  sample tenant. A sold deployment runs first-run setup: create the
  university workspace (name, city, campus, branding), the first
  Google-signed-in admin becomes owner, then routes/stops and invite
  codes for office/teachers/drivers/students/parents. Production
  starts empty with real data only — sample routes/students/tickets
  are not shown. Each university is a tenant (`universityId` on all
  records: users, invites, routes, tickets, passes, live buses,
  alerts); join = university code + invite code. Parent linking: a
  code on the student's ticket/pass links one parent account to only
  that student (regenerable/revocable; wrong/revoked rejected).
- **Offline first** — passes, QR tickets and conductor scanning work
  with no network. Every university can brand the app with its own
  name, tagline and colour.

## Google sign-in and live buses (Firebase)

Project `humrah-pk` is already configured in
`lib/core/firebase_config.dart` (public web values, safe in code).
Google sign-in is enabled with authorized domains `hum-raah.web.app`,
`humrah-pk.web.app` and `saferidecampus.web.app`. Firestore (asia-south1) holds live bus
positions in `live_buses/{routeId}` with fields `routeName`,
`driverName`, `lat`, `lng`, `speedKmh`, `updatedAt`. Drivers and the
transport office start sharing from Driver mode or the Live Track page; writes are
throttled to one fix every five seconds, and stopping deletes the
document.

Firestore rules already published:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /live_buses/{routeId} {
      allow read: if true;
      allow write: if request.auth != null;
    }
    match /passes/{passId} {
      // Public read so a conductor can verify a scanned pass;
      // only a signed-in office account may issue/revoke.
      allow read: if true;
      allow write: if request.auth != null;
    }
    match /invites/{code} {
      // Authenticated read for the redemption check; office writes.
      // Ideal production: create/revoke only when the caller's
      // users/{uid} role is office, redemption via Cloud Function.
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
    match /tickets/{ticketId} {
      // Office/teacher read for verification; student reads own.
      // Ideal production: role checks via users/{uid} + Cloud Function
      // for verify/consume so a ticket cannot be reused by racing.
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
    match /scan_alerts/{alertId} {
      allow read: if request.auth != null;
      allow create: if request.auth != null;
      allow update, delete: if false;
    }
    match /universities/{uniId}/{document=**} {
      // Tenant isolation: only members of this university.
      // Membership = users/{uid}.universityId == uniId (set at invite
      // redemption). Production must enforce this in rules + server;
      // the demo shows the model locally.
      allow read, write: if request.auth != null &&
        get(/databases/$(database)/documents/users/$(request.auth.uid))
          .data.universityId == uniId;
    }
    match /users/{uid} {
      // A user reads only their own verified role record.
      allow read: if request.auth != null && request.auth.uid == uid;
      allow write: if request.auth != null && request.auth.uid == uid;
    }
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

To point Humrah at another university's Firebase project, replace the
six values in `lib/core/firebase_config.dart`, enable the Google
sign-in provider, add the hosting domain to authorized domains, and
publish the rules above (including the `passes` match, needed
for office-issued pass sync, plus `invites`/`users` for verification). With no config, the app still runs fully in
guest/demo mode.

## Run and test

```
flutter pub get
flutter analyze
flutter test
flutter build web
```

The Urdu name ہمراہ is set in the bundled Noto Nastaliq Urdu font, and
the circular logo (Urdu word above, Humrah wordmark below, tagline
under that) is used for the web favicon, web icons and Android
launcher icons.
