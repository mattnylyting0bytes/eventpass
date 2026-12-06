import 'package:flutter/material.dart';
import 'admin_home_screen.dart';
import 'admin_repository.dart';
import 'attendance_list_screen.dart';
import 'auth.dart';
import 'auth_service.dart';
import 'check_in_screen.dart';
import 'check_in_service.dart';
import 'create_event_screen.dart';
import 'event_list_screen.dart';
import 'history_screen.dart';
import 'location.dart';
import 'qr_display_screen.dart';
import 'qr_publisher.dart';
import 'qr_scanner.dart';
import 'repositories.dart';
import 'role_gate.dart';
import 'sign_in_screen.dart';
import 'student_home_screen.dart';

class EventPassApp extends StatefulWidget {
  const EventPassApp({
    super.key,
    required this.auth,
    required this.admins,
    required this.events,
    required this.attendance,
    required this.checkIn,
    required this.location,
    required this.qrPublisherFor,
    this.scannerBuilder = cameraScannerBuilder,
    this.pickDateTime = pickDateAndTime,
    this.now = DateTime.now,
  });

  final AuthService auth;
  final AdminRepository admins;
  final EventRepository events;
  final AttendanceRepository attendance;
  final CheckInService checkIn;
  final LocationProvider location;

  /// Makes the QR publisher for one event.
  final QrPublisher Function(String eventId) qrPublisherFor;
  final ScannerBuilder scannerBuilder;
  final DateTimePicker pickDateTime;
  final DateTime Function() now;

  @override
  State<EventPassApp> createState() => _EventPassAppState();
}

class _EventPassAppState extends State<EventPassApp> {
  AppUser? _user;
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  /// Looks for an account that is still signed in from an earlier run.
  /// If that fails, the safe answer is "nobody": show the sign-in screen.
  Future<void> _restoreSession() async {
    AppUser? restored;
    try {
      restored = await widget.auth.restoreSession();
    } catch (e) {
      debugPrint('Restoring the session failed: ${e.runtimeType}');
    }
    if (!mounted) return;
    setState(() {
      _user = restored;
      _restoring = false;
    });
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    if (!mounted) return;
    setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    final Widget home;
    if (_restoring) {
      home = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (user == null) {
      home = SignInScreen(
        auth: widget.auth,
        onSignedIn: (u) => setState(() => _user = u),
      );
    } else {
      home = RoleGate(
        user: user,
        admins: widget.admins,
        adminBuilder: (_) => AdminHomeScreen(
          user: user,
          onSignOut: _signOut,
          createEventBuilder: (_) => CreateEventScreen(
            events: widget.events,
            now: widget.now,
            pickDateTime: widget.pickDateTime,
            location: widget.location,
          ),
          editEventBuilder: (_) => EventListScreen(
            events: widget.events,
            now: widget.now,
            openOnly: false,
            onSelect: (context, event) async {
              final navigator = Navigator.of(context);
              final saved = await navigator.push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => CreateEventScreen(
                    events: widget.events,
                    now: widget.now,
                    pickDateTime: widget.pickDateTime,
                    location: widget.location,
                    editing: event,
                  ),
                ),
              );
              // This list was loaded before the change, so go back to the
              // admin home instead of showing the old details.
              if (saved == true && context.mounted) navigator.pop();
            },
          ),
          attendanceBuilder: (_) => EventListScreen(
            events: widget.events,
            now: widget.now,
            openOnly: false,
            onSelect: (context, event) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AttendanceListScreen(
                  event: event,
                  attendance: widget.attendance,
                ),
              ),
            ),
          ),
          qrBuilder: (_) => EventListScreen(
            events: widget.events,
            now: widget.now,
            openOnly: false,
            onSelect: (context, event) {
              // Made once per tap, so a route rebuild keeps the same
              // rotator and its previous token.
              final publisher = widget.qrPublisherFor(event.id);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => QrDisplayScreen(
                    publisher: publisher,
                    now: widget.now,
                  ),
                ),
              );
            },
          ),
        ),
        studentBuilder: (_) => StudentHomeScreen(
          user: user,
          onSignOut: _signOut,
          historyBuilder: (_) => HistoryScreen(
            studentId: user.uid,
            attendance: widget.attendance,
            events: widget.events,
          ),
          checkInBuilder: (_) => EventListScreen(
            events: widget.events,
            now: widget.now,
            onSelect: (context, event) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CheckInScreen(
                  eventId: event.id,
                  studentId: user.uid,
                  studentEmail: user.email,
                  service: widget.checkIn,
                  location: widget.location,
                  scannerBuilder: widget.scannerBuilder,
                  now: widget.now,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return MaterialApp(title: 'EventPass', home: home);
  }
}