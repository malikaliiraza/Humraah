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
**Version:** 0.13.1

## What is inside

- **Google sign-in** (Firebase Auth) plus a guest mode that opens the
  full university demo offline, then role selection: Student, Parent,
  Driver, Transport Office. Roles gate the tools: students and parents
  never see the transport office, driver mode or scanning; drivers get
  driver mode, scanning and live sharing; the office gets admin and
  reports. Changing role in More re-gates immediately.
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
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

To point Humrah at another university's Firebase project, replace the
six values in `lib/core/firebase_config.dart`, enable the Google
sign-in provider, add the hosting domain to authorized domains, and
publish the rules above. With no config, the app still runs fully in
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
