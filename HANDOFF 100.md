# EventPass: Project Handoff (as of Dec 6, 2026)

## 1. What the project is
EventPass is a geofenced, self-service attendance system for university events (team DinaSure). It is a Flutter/Dart app with a Firebase backend, built as a school project. There is a high-fidelity prototype of 28 screens (about 14 student, about 9 admin). Today the engine (sign-in, sign-up, password reset, staying signed in, roles, rotating QR, geofence, check-in, event lists, event creation and editing, "use my location" for events, attendance list, student history, fake-GPS rejection, event cancel) is about 94% done. By screens, about 13 of the 28 are built. The look is still the plain default Material style, and `lib/` is one flat folder of about 40 files. Section 12 is the road to a fully polished app with an organized `lib/`.
- **Students** use the phone app (tested on an Android Xiaomi M2101K6G). They can create an account, sign in (and stay signed in after closing the app), reset a forgotten password, open the list of events that are open now, pick one, then scan the admin's rotating QR to check in. They must also be inside the event's geofence, and a fake GPS location is refused. Their email is saved with the check-in. "My history" lists the events they checked in to, newest first. A cancelled event is hidden from them and refuses check-ins.
- **Admin** uses a laptop in Chrome. They sign in with the same login screen (and stay signed in after a page refresh) and are routed to the admin home with five buttons: Show event QR (pick any event, then see its QR rotating every 10 seconds), Create event (a form with a "Use my current location" button), Edit event (pick an event, change it in the same form, and cancel or restore it), View attendance (pick an event, see who checked in, newest first, with a Refresh button), and Sign out.
- Anti-cheat design: the QR rotates every 10 s, so a shared photo goes stale, and the geofence stays active, so a shared QR is useless away from the venue. Mock-location (fake GPS) readings are rejected. The hotspot and unique-code ideas were dropped.

## 2. How we work (follow these every turn)
The user (Matt) set these rules at the start:
1. **Karpathy principles:** state intent, assumptions and approach before code. Keep it simple, with no premature abstractions or extra libraries. Make surgical changes and keep diffs small. Define measurable success criteria before the code.
2. **Test-driven:** write the tests first, then the minimum code to pass. Keep tests isolated and fast. List the negative and edge cases (null, empty, boundary).
3. **Modern architecture:** strong typing (no `any`/dynamic) and defensive null handling. Use modern Dart and native APIs, with no heavy packages. Handle failures explicitly at boundaries, with no silent catch blocks.
4. **Defensive security:** validate all input immediately. Use parameterized or safe operations. No hardcoded secrets. Least privilege.
5. **Senior auditor:** find root causes first. Preserve public APIs. Prefer clarity over cleverness. Flag O(N^2) loops.

Style that works for Matt:
- He wants **simple answers**. Keep explanations short and plain.
- Give **complete file replacements**, not "edit line 12" instructions. Partial edits were misapplied twice. A one-line delete is fine to describe.
- **Send the tests and the code together in one reply.** Do not make him run a failing test first.
- Every step ends with success criteria, such as `flutter test` showing `+N: All tests passed!`, and the exact commands to run.
- Split a feature into small steps: first the logic and data (no screens), then the screens, wiring and rules. Update the success counts each time.
- **Ask him to paste terminal text instead of screenshots.**
- Ask at most one question per reply.
- **Before changing an interface or a constructor, search every implementer and every caller, test fakes included.** Missing small fake repositories in test files caused compile failures twice. When many test files have their own inline fakes of an interface, prefer a small separate interface over widening the existing one (done for `SessionRepository` and `EventCancelRepository`).
- If a compile error says a named parameter, method or class is missing (for example `restoredUser` on `FakeAuthRepository`, or `EventPassApp` not found), a file from the reply was not replaced or the wrong content was pasted into it. Check that every file in the list was saved with the right content.
- Optional new fields (like `studentEmail` and `cancelled`) keep old tests and old data working. Prefer them when old records exist.
- Widget tests for forms need a tall test view, for example `tester.view.physicalSize = const Size(800, 1400)` with `devicePixelRatio = 1.0` and `addTearDown(tester.view.reset)`, or buttons end up off-screen.
- A `setState` callback must not return a Future (`setState(() => x = load())` fails). Use a block body.
- **After a code change, fully restart the phone app** (press `q`, then `flutter run -d <phone id>` again). Hot reload once left an old build running, so new check-ins were saved without the email.
- **After a rules change, make sure it is published** (Firestore, Rules, Publish). "My history" said "Could not load your history." until the new rule was live.
- **Git:** a yellow `M` beside a file in VS Code means "changed since the last commit", not an error. Commit after each green step (`git add -A` then `git commit -m "<short message>"`).

## 3. Environment
- Windows 11. Project path: `D:\Downloads\BSIT 3D\Vs code\eventpass`. VS Code. Flutter 3.47.4 stable at `D:\Applications\Flutter`. Pub cache is on C: (`C:\Users\Matt\AppData\Local\Pub\Cache`).
- `pubspec.yaml`: `name: eventpass`, `sdk: ^3.13.3`. Test imports use `package:eventpass/...`.
- Packages: firebase_core, firebase_auth, cloud_firestore, geolocator (^14.1.2), qr_flutter, mobile_scanner.
- Android: applicationId `com.example.eventpass_g5` (internal; do NOT change until the release step, because Firebase is tied to it). The visible label is "EventPass". `android/gradle.properties` has `kotlin.incremental=false`, which fixes a cross-drive Kotlin cache build failure. Manifest permissions: INTERNET, ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION, CAMERA.
- Web: `web/index.html` title and `web/manifest.json` say EventPass.
- Run the laptop admin with `flutter run -d chrome` (Chrome asks for location permission the first time "Use my current location" is used). Run the phone with `flutter run -d <phone id>` (get the id from `flutter devices`), in separate terminals.

## 4. Firebase
- Project id `eventpass-e0f44`, Spark (free) plan. Firestore is in production mode with the rules below. Auth has Email/Password enabled.
- Auth users: `mattnyl@gmail.com` (admin), `matt@gmail.com` (student), and `mattnylsyting@gmail.com` (student, made through the app's sign-up screen on Dec 1). Students can sign up themselves. Admins are still added by hand.
- `admins/<admin uid>` document with `role: "admin"` is the admin record. Admins are added by hand in the console.
- Events in Firestore: `events/e1` ("Test Event", made by hand, lat 8.49237, lng 123.798472, radiusMeters 200, ended Nov 30 2026), and events created in the app ("Do Day" and "Registration Day", renamed through the Edit event screen). Events made in the app get Firestore auto ids. Edit or create an event whenever you need one that is open for testing.
- `matt@gmail.com` has three attendance records (Registration, Do Day, Test Event), used to check "My history".
- Password reset emails come from Firebase's default template (sender `noreply@eventpass-e0f44...`, link on `eventpass-e0f44.firebaseapp.com`). They can be customized under Authentication, Templates.
- `lib/firebase_options.dart` and `firebase.json` were generated by `flutterfire configure`.

## 5. Firestore data model
- `events/{eventId}`: name (string, 1 to 100 chars), lat/lng (number), radiusMeters (number, above 0 and at most 5000), startsAt/endsAt (timestamp, end after start), and optionally `cancelled` (bool; missing counts as false).
- `attendance/{eventId}_{studentUid}`: eventId, studentId, checkedInAt (timestamp), qrToken (string, 22 chars), and optionally studentEmail (must match the signed-in account's email). One document per student per event, which gives atomic duplicate prevention. Records made before Dec 4 have no studentEmail.
- `admins/{uid}`: role.
- `qrTokens/{eventId}`: current (22 chars), previous (optional), rotatedAt (server timestamp). Written by the admin laptop every 10 s.

## 6. Firestore security rules
Status: the version without `cancelled` is what was published through Dec 6. The version below adds `cancelled` and must be published together with step 11b (cancel event screens), then checked by hand.
```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function isAdmin() {
      return request.auth != null
        && exists(/databases/$(database)/documents/admins/$(request.auth.uid));
    }

    function validEvent(d) {
      return d.keys().hasOnly(['name', 'lat', 'lng', 'radiusMeters', 'startsAt', 'endsAt', 'cancelled'])
        && d.keys().hasAll(['name', 'lat', 'lng', 'radiusMeters', 'startsAt', 'endsAt'])
        && d.name is string
        && d.name.trim().size() > 0
        && d.name.size() <= 100
        && d.lat is number
        && d.lat >= -90 && d.lat <= 90
        && d.lng is number
        && d.lng >= -180 && d.lng <= 180
        && d.radiusMeters is number
        && d.radiusMeters > 0 && d.radiusMeters <= 5000
        && d.startsAt is timestamp
        && d.endsAt is timestamp
        && d.endsAt > d.startsAt
        && (!('cancelled' in d) || d.cancelled is bool);
    }

    function eventAllowsCheckIn(eventId) {
      let ev = get(/databases/$(database)/documents/events/$(eventId)).data;
      return ev.startsAt <= request.time
        && ev.endsAt >= request.time
        && ev.get('cancelled', false) == false;
    }

    function tokenIsFresh(eventId, token) {
      let qr = get(/databases/$(database)/documents/qrTokens/$(eventId)).data;
      return request.time < qr.rotatedAt + duration.value(25, 's')
        && (token == qr.current || ('previous' in qr && token == qr.previous));
    }

    match /admins/{uid} {
      allow get: if request.auth != null && request.auth.uid == uid;
      allow list, write: if false;
    }

    match /events/{eventId} {
      allow read: if request.auth != null;
      allow create, update: if isAdmin() && validEvent(request.resource.data);
      allow delete: if false;
    }

    match /attendance/{docId} {
      allow get: if request.auth != null
        && docId.matches('.*_' + request.auth.uid);

      allow list: if isAdmin()
        || (request.auth != null && resource.data.studentId == request.auth.uid);

      allow create: if request.auth != null
        && request.resource.data.keys().hasOnly(['eventId', 'studentId', 'checkedInAt', 'qrToken', 'studentEmail'])
        && request.resource.data.keys().hasAll(['eventId', 'studentId', 'checkedInAt', 'qrToken'])
        && request.resource.data.studentId == request.auth.uid
        && docId == request.resource.data.eventId + '_' + request.auth.uid
        && request.resource.data.checkedInAt is timestamp
        && request.resource.data.qrToken is string
        && (!('studentEmail' in request.resource.data)
            || (request.resource.data.studentEmail is string
                && 'email' in request.auth.token
                && request.resource.data.studentEmail.lower() == request.auth.token.email.lower()))
        && eventAllowsCheckIn(request.resource.data.eventId)
        && tokenIsFresh(request.resource.data.eventId, request.resource.data.qrToken);

      allow update, delete: if false;
    }

    match /qrTokens/{eventId} {
      allow get: if isAdmin();
      allow list, delete: if false;
      allow create, update: if isAdmin()
        && request.resource.data.keys().hasOnly(['current', 'previous', 'rotatedAt'])
        && request.resource.data.current is string
        && request.resource.data.current.size() == 22
        && request.resource.data.rotatedAt == request.time
        && (!('previous' in request.resource.data)
            || (request.resource.data.previous is string
                && request.resource.data.previous.size() == 22));
    }
  }
}
```
Note: a student's attendance query must filter on `studentId` (the repository does), or the list rule refuses it. Events cannot be deleted by anyone through the app; cancelling replaces delete.

## 7. File structure
### 7a. Today (flat `lib/`, about 40 files)
`lib/`
- `main.dart`: Firebase init (try/catch shows a "Startup failed" screen), then `runApp(EventPassApp(...))`. It builds the repositories once, passes the Firebase auth repository to `AuthService` as both the auth and the session repository, and passes `attendance`, `checkIn`, `eventCanceller` (the same Firestore event repository) and `qrPublisherFor: (eventId) => QrPublisher(repository: qrTokens, eventId: eventId)`.
- `app.dart`: `EventPassApp(auth, admins, events, eventCanceller, attendance, checkIn, location, qrPublisherFor, scannerBuilder = cameraScannerBuilder, pickDateTime = pickDateAndTime, now = DateTime.now)`. On start it shows a spinner while `auth.restoreSession()` runs (a failure is logged and falls back to the sign-in screen). Signed-out shows SignInScreen. Signed-in shows RoleGate, which leads to AdminHomeScreen or StudentHomeScreen. The student check-in button opens the open-events list, then CheckInScreen (which gets the user's uid and email). "My history" opens HistoryScreen. Admin buttons: "Show event QR" opens the all-events list, then QrDisplayScreen with a publisher made once per tap; "Create event" opens CreateEventScreen (with the location provider); "Edit event" opens the all-events list, then CreateEventScreen with `editing: event`, the location provider and the canceller, and after a successful save pops back to the admin home; "View attendance" opens the all-events list, then AttendanceListScreen.
- Auth: `auth.dart` (AppUser, AuthRepository, `SessionRepository`, `EmailInUseException`, `WeakPasswordException`), `auth_service.dart` (AuthService(auth, {session}): signIn, signUp, requestPasswordReset, restoreSession; statuses; `minPasswordLength` 8, `maxPasswordLength` 128), `firebase_auth_repository.dart` (implements AuthRepository and SessionRepository; `currentUser()` waits for Firebase's first signed-in state with a 10 s timeout), `sign_in_screen.dart`, `sign_up_screen.dart`, `forgot_password_screen.dart`, `role_gate.dart` (fails closed), `admin_repository.dart`, `firestore_admin_repository.dart`.
- Homes: `admin_home_screen.dart` (keys showQrButton, createEventButton, editEventButton, viewAttendanceButton, adminSignOutButton), `student_home_screen.dart` (keys openCheckInButton, openHistoryButton, signOutButton).
- Events: `event.dart` (`Event` with `cancelled`, `NewEvent.parse`, `sortedByStart`, `openEvents` which drops cancelled events, constants), `event_list_screen.dart` (`openOnly` true for students, false for admins; shows a "Cancelled" label on cancelled events; keys `event_<id>`, `cancelledLabel_<id>`, retryButton), `create_event_screen.dart` (create, or edit with `editing`; optional `location` adds the "Use my current location" button, key useLocationButton; optional `canceller` adds the Cancel event / Restore event button with a confirmation; keys eventName, eventLatitude, eventLongitude, eventRadius, pickStartButton, pickEndButton, saveEventButton, formError, cancelEventButton, restoreEventButton, cancelledBanner, keepEventButton, confirmCancelButton), `firestore_event_repository.dart` (implements EventRepository and EventCancelRepository).
- Attendance: `attendance.dart`, `attendance_list_screen.dart`, `check_in.dart` (`CheckInResult` includes `eventCancelled`, which wins over every other reason), `check_in_service.dart`, `check_in_screen.dart`, `firestore_attendance_repository.dart`, `history.dart`, `history_screen.dart`.
- QR: `qr.dart`, `qr_publisher.dart`, `qr_repository.dart`, `firestore_qr_repository.dart`, `qr_display_screen.dart`, `qr_scanner.dart`.
- Shared: `geofence.dart`, `location.dart`, `geolocator_location_provider.dart`, `repositories.dart` (EventRepository, EventCancelRepository, AttendanceRepository, `AttendanceRejectedException`, `EventNotFoundException`), `firestore_mapping.dart` (event and attendance mappers, validateDocId, attendanceDocId, qrWindowToData), `firebase_options.dart` (generated).

### 7b. Target layout (feature-first; do this in section 12, step 2)
```
lib/
  main.dart
  app.dart
  firebase_options.dart            (generated; stays at the root)
  core/
    geofence.dart
    location.dart
    geolocator_location_provider.dart
    firestore_ids.dart             (validateDocId, attendanceDocId)
    theme.dart                     (new, step 3)
    widgets/                       (new, step 3: loading, error, empty, banner)
  auth/
    auth.dart  auth_service.dart  firebase_auth_repository.dart
    admin_repository.dart  firestore_admin_repository.dart  role_gate.dart
    screens/  sign_in_screen.dart  sign_up_screen.dart  forgot_password_screen.dart
  events/
    event.dart  event_repository.dart  firestore_event_repository.dart  event_mapping.dart
    screens/  event_list_screen.dart  create_event_screen.dart
  attendance/
    attendance.dart  attendance_repository.dart  firestore_attendance_repository.dart
    attendance_mapping.dart  check_in.dart  check_in_service.dart  history.dart
    screens/  check_in_screen.dart  attendance_list_screen.dart  history_screen.dart
  qr/
    qr.dart  qr_publisher.dart  qr_repository.dart  firestore_qr_repository.dart
    qr_scanner.dart
    screens/  qr_display_screen.dart
  home/
    screens/  student_home_screen.dart  admin_home_screen.dart
```
`test/` should mirror this (for example `test/events/`, `test/auth/`) with the shared fakes in `test/support/`.
How to move safely: drag files in VS Code's Explorer (the Dart extension offers to update every import, tests included), then run `flutter test` after each group. Splitting `repositories.dart` and `firestore_mapping.dart` is a code change, so do it as its own step with tests.

`test/` (currently 303 tests expected after step 11b; 291 verified)
- Original files: `geofence_test` (9), `event_test` (13), `check_in_test` (6), `firestore_mapping_test` (5), `auth_service_test` (19), `sign_in_screen_test` (9), `check_in_service_test` (9), `check_in_screen_test` (16), `qr_test` (20), `qr_publisher_test` (7), `qr_display_screen_test` (9), `role_gate_test` (4), `app_test` (26, plus 1 in step 11b).
- Added files: `open_events_test` (7), `sorted_by_start_test` (2), `events_from_docs_test` (5), `event_list_screen_test` (6), `admin_event_list_test` (3), `location_reading_test` (3), `mock_location_screen_test` (1), `new_event_test` (9), `new_event_mapping_test` (2), `create_event_screen_test` (10), `edit_event_screen_test` (8), `fake_event_update_test` (3), `form_location_test` (10), `sign_up_screen_test` (10), `forgot_password_screen_test` (6), `auth_session_test` (4), `attendance_test` (7), `attendance_mapping_test` (5), `check_in_service_email_test` (4), `sorted_by_newest_test` (3), `attendance_list_screen_test` (7), `history_test` (4), `history_screen_test` (6), `cancelled_event_test` (10), `fake_event_cancel_test` (4). Step 11b adds `cancel_event_form_test` (10) and `event_list_cancelled_label_test` (2).
- Helpers: `fakes.dart` (FakeEventRepository implements EventRepository and EventCancelRepository; FakeAttendanceRepository), `fake_auth.dart` (FakeAuthRepository implements AuthRepository and SessionRepository), `fake_location.dart` (counts calls, `throwOnRead`), `fake_qr_repository.dart`, `fake_admin_repository.dart`. Some test files define their own small repository fakes (event_list_screen_test, admin_event_list_test, create_event_screen_test, attendance_list_screen_test, history_screen_test, edit_event_screen_test, sign_in_screen_test, sign_up_screen_test, forgot_password_screen_test), so any change to `EventRepository`, `AttendanceRepository` or `AuthRepository` must be applied there too.
- Pattern: interfaces plus in-memory fakes, injected builders (`qrBuilder`, `scannerBuilder`, `pickDateTime`) and an injected clock (`now`) so tests need no Firebase, camera, GPS or real pickers.
- Test logs show lines like `Sign-out failed: StateError` and `Skipped event "x": ...`. They come from the tests that check failures and are expected.

## 8. Key behaviors and constants
- QR text: `eventpass:1:<eventId>:<22-char base64url token>`. The token is 16 secure-random bytes. An event id used in a QR must pass `isValidEventId` (so no ":"); Firestore auto ids are fine.
- Rotation: every 10 s. The admin keeps the current and previous token. The rules accept a token for up to 25 s after `rotatedAt`.
- Geofence: the event's `radiusMeters`, inclusive. Order of checks: cancelled, then time window, then location.
- Sign-up input: email up to 254 characters in a valid format; password 8 to 128 characters and not only spaces; the confirm box must match. Every new account is a student.
- Student messages: "Checked in!", "You are outside the event area.", "This event is not open for check-in.", "This event was cancelled.", "Event not found.", "You already checked in.", "The code was not accepted. Scan the current code and try again.", "A fake location was detected. Turn it off and try again.", plus messages for location permission off, location services off, a non-EventPass QR, and a QR for another event.
- Lists: students see events open now and not cancelled, earliest start first. Admins see all events, earliest start first, with a "Cancelled" label where it applies. Attendance and history are newest first.
- Editing an event shows its times in the device's local time and can change every field. Saving an edit keeps the cancelled flag. Check-ins already made stay as they are.
- "Use my current location" fills latitude and longitude with 6 decimals and refuses a fake location. A laptop's position can be off by hundreds of meters; it is accurate on a phone or at the venue.

## 9. Completed and tested
Unit and widget tests: 291 pass (verified Dec 6). Step 11b adds 13 more (expected 304 after it).
Verified by hand:
- Sign-in on Chrome and on the Android phone, and admin versus student routing.
- Rotating QR on the laptop and the phone, with the token changing in `qrTokens/<eventId>`.
- GPS check-in and QR scan check-in on the phone.
- Stale-QR rejection (Nov 16): an old QR screenshot scanned after about a minute was refused with "The code was not accepted."
- Student event list on the phone, picking an event, scanning, "Checked in!".
- Admin all-events list and QR for the chosen event on Chrome.
- Create event on Chrome (rules published Nov 29): the event saved, showed in the admin list, appeared on the student's list when open, and the student checked in to it.
- Sign up on the phone with a new email (Dec 1): the account appeared in Authentication and landed on the student home. Sign out, "Forgot password?", the reset email arrived and the reset worked.
- Admin "View attendance" (Dec 4): the list, the count and the time show. After a full phone restart, a new check-in saved `studentEmail` and the admin list showed the email.
- Student "My history" (Dec 5): after the new rule was published, it showed "3 events attended" for `matt@gmail.com`, newest first, with names and times.
- Stay signed in (Dec 5): on the phone a hot restart kept the student signed in, and after signing out a restart showed the sign-in screen; in Chrome, F5 kept the admin on the admin home.
- Edit event (Dec 6, rules published): in Chrome, editing "Registration" changed its name to "Registration Day" and the all-events list showed the new name.
- "Use my current location" (Dec 6): in the Edit event form in Chrome it filled latitude and longitude (8.492460, 123.798426), about 10 m from the venue's typed coordinates.
- A real GPS reading is not blocked by the fake-GPS rule. The fake-GPS refusal itself is covered by automated tests only.
Not yet checked by hand: event cancel (step 11b).

## 10. Known issues and decisions
- **Stale marks:** VS Code sometimes shows stale errors in the status bar. Run "Dart: Restart Analysis Server" and trust `flutter analyze`.
- **Pub cache:** it was deleted once. `flutter pub get` fixed it.
- **Android build:** the Kotlin Gradle Plugin warnings are harmless.
- **Phone debug builds:** they need `flutter run` connected, and a full restart (not hot reload) after code changes.
- **History load errors:** the app's log line only shows `ParallelWaitError`, which hides the real cause. For a permission problem, look for `PERMISSION_DENIED` in the phone terminal.
- **Remaining limitation:** the geofence and fake-GPS check run in the app, so a modified app or a rooted phone could spoof them, and server-side checks need the paid Blaze plan. `isMocked` is most reliable on Android.
- Sign-up is open: anyone can create a student account. Admin still needs an `admins` document.
- Events can be edited and cancelled in the app but not deleted (the rules deny it, because deleting would orphan the check-ins). Cancelling is the safe replacement and can be undone.
- The attendance list refreshes by hand. Older records show "Student <8 chars>" because they have no email.
- `checkedInAt` comes from the phone clock. The rules only check that it is a timestamp.
- The saved-session check waits at most 10 s; if it fails the app shows the sign-in screen.
- The event list reads all events and filters in the app. That is fine for a small school project.
- Three screens repeat the same spinner / error / empty pattern and three files each have their own small date formatter; both are cleaned up in section 12, step 3.

## 11. Not built yet
- **Student:** profile, whole-day AM and PM check-ins (if the prototype needs them), polished result and failed screens, a richer home.
- **Admin:** dashboard, event details screen, students list, reports and CSV export, users management, audit log, settings, automatic refresh of live attendance, a responsive wide-screen layout.
- **Quality and release:** shared theme and widgets, accessibility pass, rules tests with the emulator, App Check, iOS permission keys (camera and location), app icon and splash, release build setup, changing the Android application ID, hosting the admin site (Firebase Hosting is free), README, CI.

## 12. Road to 100% (polished app, organized `lib/`)
**Definition of done:**
1. All 28 prototype screens are built and reachable (ask Matt for the screen list or screenshots when starting steps 4 and 5; it is not stored in the project).
2. `flutter analyze` shows no issues and `flutter test` is all green.
3. `lib/` follows the layout in 7b and `test/` mirrors it.
4. One theme and shared widgets give a consistent look on phone and laptop.
5. The rules are covered by emulator tests and published.
6. Release builds run (Android, and the admin site on Firebase Hosting), with a README and a final QA checklist done.

**Progress now (rough):** engine 94%, screens 13 of 28, lib organization 0%, visual polish 0%, hardening and release 10%.

**Steps, in order** (each follows the working rules in section 2: intent, assumptions, success criteria, tests and code together, full files, small steps):
1. **Finish cancel event (step 11b).** Run the tests (expect 304), publish the rules in section 6, then check by hand: cancel an event from Edit event in Chrome; it shows "Cancelled" in the admin lists; it disappears from the phone's Open events; a scan for it says "This event was cancelled."; Restore brings it back. Then update the counts in this file and commit.
2. **Organize `lib/`** in three sub-steps: (a) move the files into the folders in 7b with VS Code drag-and-drop so imports update, run `flutter test`, commit; (b) split `repositories.dart` into `events/event_repository.dart` and `attendance/attendance_repository.dart`, and split `firestore_mapping.dart` into `events/event_mapping.dart`, `attendance/attendance_mapping.dart` and `core/firestore_ids.dart`, with tests moved or updated; (c) mirror the folders in `test/` and move the fakes to `test/support/`. Do this before adding more screens so new screens land in the right place.
3. **Design system:** `core/theme.dart` (one color scheme and text theme, light and dark), shared widgets in `core/widgets/` (loading, error with Try again, empty state, status banner, section header, a primary button style), one shared date formatter replacing the three private ones, and use them in the existing screens.
4. **Student polish:** a richer home (open events with a quick check-in, recent history), clear result screens (checked in with event name and time; outside the area; cancelled; failed), a profile screen (email, sign out, send a password-reset email), better empty and error states, and AM/PM whole-day check-ins if the prototype has them.
5. **Admin polish:** a dashboard (events today, check-ins today), an event details screen that brings QR, attendance and edit together, attendance search and CSV export, students list, users management, audit log, settings, and a responsive layout with side navigation on wide screens.
6. **Hardening and release:** rules tests with the Firebase emulator, App Check, an accessibility pass (labels, contrast, text scale), iOS permission keys, app icon and splash, rename the Android application ID (then re-run `flutterfire configure`), release builds, host the admin site on Firebase Hosting, README, CI running `flutter analyze` and `flutter test`, and the final QA checklist.

## 13. First message to send in the new chat
"Here is my EventPass project zip. Read HANDOFF.md first and follow the working rules in section 2. We are on section 12. Start with the intent, assumptions and success criteria for the next step, then give the tests and code together as full file replacements. Ask me to paste terminal text instead of screenshots."
