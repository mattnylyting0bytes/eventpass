import 'package:flutter/material.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/attendance/screens/attendance_list_screen.dart';
import 'package:eventpass/attendance/screens/check_in_screen.dart';
import 'package:eventpass/attendance/screens/history_screen.dart';
import 'package:eventpass/auth/access_management.dart';
import 'package:eventpass/auth/admin_repository.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/profile_photo.dart';
import 'package:eventpass/auth/role_gate.dart';
import 'package:eventpass/auth/screens/access_management_screen.dart';
import 'package:eventpass/auth/screens/sign_in_screen.dart';
import 'package:eventpass/codes/screens/code_slips_screen.dart';
import 'package:eventpass/codes/single_use_code_repository.dart';
import 'package:eventpass/core/audit_log.dart';
import 'package:eventpass/core/backup_service.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/core/screens/audit_log_screen.dart';
import 'package:eventpass/core/screens/backup_restore_screen.dart';
import 'package:eventpass/core/screens/incident_list_screen.dart';
import 'package:eventpass/core/security_incident.dart';
import 'package:eventpass/events/event_repository.dart';
import 'package:eventpass/events/screens/admin_event_details_screen.dart';
import 'package:eventpass/events/screens/create_event_screen.dart';
import 'package:eventpass/events/screens/event_details_screen.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/home/screens/admin_home_screen.dart';
import 'package:eventpass/home/screens/student_home_screen.dart';
import 'package:eventpass/qr/qr_publisher.dart';
import 'package:eventpass/qr/qr_scanner.dart';
import 'package:eventpass/qr/screens/qr_display_screen.dart';

class EventPassApp extends StatefulWidget {
  const EventPassApp({
    super.key,
    required this.auth,
    required this.admins,
    required this.events,
    this.eventCanceller,
    required this.attendance,
    this.codes,
    this.auditLogs,
    this.incidents,
    this.accessManager,
    this.profilePhotos,
    required this.checkIn,
    required this.location,
    required this.qrPublisherFor,
    this.scannerBuilder = cameraScannerBuilder,
    this.pickDateTime = pickDateAndTime,
    this.now = DateTime.now,
    this.allowAdmin = true,
  });

  final AuthService auth;
  final AdminRepository admins;
  final EventRepository events;
  final EventCancelRepository? eventCanceller;
  final AttendanceRepository attendance;
  final SingleUseCodeRepository? codes;
  final AuditLogRepository? auditLogs;
  final IncidentRepository? incidents;
  final AccessManagementRepository? accessManager;
  final ProfilePhotoRepository? profilePhotos;
  final CheckInService checkIn;
  final LocationProvider location;

  /// Makes the QR publisher for one event.
  final QrPublisher Function(String eventId) qrPublisherFor;
  final ScannerBuilder scannerBuilder;
  final DateTimePicker pickDateTime;
  final DateTime Function() now;
  final bool allowAdmin;

  @override
  State<EventPassApp> createState() => _EventPassAppState();
}

class _EventPassAppState extends State<EventPassApp> {
  AppUser? _user;
  bool _restoring = true;
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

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
    final current = _user;
    if (current != null) {
      await recordAuditBestEffort(
        widget.auditLogs,
        action: 'sign_out',
        category: AuditCategory.auth,
        actorUid: current.uid,
        actorEmail: current.email,
        details: 'User signed out.',
        now: widget.now(),
      );
    }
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
        onSignedIn: (u) {
          widget.accessManager
              ?.syncOwnProfile(uid: u.uid, email: u.email)
              .catchError((Object e) {
            debugPrint('Profile sync failed: ${e.runtimeType}');
          });
          recordAuditBestEffort(
            widget.auditLogs,
            action: 'sign_in',
            category: AuditCategory.auth,
            actorUid: u.uid,
            actorEmail: u.email,
            details: 'User signed in.',
            now: widget.now(),
          );
          setState(() => _user = u);
        },
        onToggleTheme: _toggleTheme,
      );
    } else {
      home = RoleGate(
        user: user,
        admins: widget.admins,
        accessManager: widget.accessManager,
        onSignOut: _signOut,
        allowAdmin: widget.allowAdmin,
        onAdminBlocked: () {
          recordAuditBestEffort(
            widget.auditLogs,
            action: 'admin_device_blocked',
            category: AuditCategory.security,
            actorUid: user.uid,
            actorEmail: user.email,
            details: 'Admin account blocked on restricted device.',
            suspicious: true,
            now: widget.now(),
          );
        },
        adminBuilder: (_) => AdminHomeScreen(
          user: user,
          onSignOut: _signOut,
          events: widget.events,
          auth: widget.auth,
          profilePhotos: widget.profilePhotos,
          onToggleTheme: _toggleTheme,
          auditLogBuilder: widget.auditLogs == null
              ? null
              : (_) => AuditLogScreen(repository: widget.auditLogs!),
          incidentsBuilder: widget.incidents == null
              ? null
              : (_) => IncidentListScreen(repository: widget.incidents!),
          backupBuilder: (_) => BackupRestoreScreen(
            service: BackupService(
              events: widget.events,
              attendance: widget.attendance,
              eventCanceller: widget.eventCanceller,
              now: widget.now,
            ),
          ),
          accessManagementBuilder: widget.accessManager == null
              ? null
              : (_) => AccessManagementScreen(
                    repository: widget.accessManager!,
                    currentUid: user.uid,
                  ),
          now: widget.now,
          onSelectEvent: (context, event) async {
            final navigator = Navigator.of(context);
            await navigator.push<void>(
              MaterialPageRoute<void>(
                builder: (_) => AdminEventDetailsScreen(
                  event: event,
                  now: widget.now,
                  onShowQr: () {
                    final publisher = widget.qrPublisherFor(event.id);
                    navigator.push(
                      MaterialPageRoute<void>(
                        builder: (_) => QrDisplayScreen(
                          publisher: publisher,
                          now: widget.now,
                        ),
                      ),
                    );
                  },
                  onViewAttendance: () => navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => AttendanceListScreen(
                        event: event,
                        attendance: widget.attendance,
                      ),
                    ),
                  ),
                  onManageSlips: widget.codes == null
                      ? null
                      : () => navigator.push(
                            MaterialPageRoute<void>(
                              builder: (_) => CodeSlipsScreen(
                                event: event,
                                codes: widget.codes!,
                                now: widget.now,
                              ),
                            ),
                          ),
                  onEditEvent: () async {
                    final saved = await navigator.push<bool>(
                      MaterialPageRoute<bool>(
                        builder: (_) => CreateEventScreen(
                          events: widget.events,
                          now: widget.now,
                          pickDateTime: widget.pickDateTime,
                          location: widget.location,
                          editing: event,
                          canceller: widget.eventCanceller ??
                              (widget.events is EventCancelRepository
                                  ? widget.events as EventCancelRepository
                                  : null),
                        ),
                      ),
                    );
                    if (saved == true && context.mounted) navigator.pop();
                  },
                ),
              ),
            );
          },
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
                    canceller: widget.eventCanceller ??
                        (widget.events is EventCancelRepository
                            ? widget.events as EventCancelRepository
                            : null),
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
            attendance: widget.attendance,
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
          events: widget.events,
          attendance: widget.attendance,
          auth: widget.auth,
          incidents: widget.incidents,
          profilePhotos: widget.profilePhotos,
          onToggleTheme: _toggleTheme,
          now: widget.now,
          onSelectEvent: (context, event) async {
            final navigator = Navigator.of(context);
            final attended = await widget.attendance.hasCheckedIn(
              eventId: event.id,
              studentId: user.uid,
            );
            if (!context.mounted) return;
            await navigator.push<void>(
              MaterialPageRoute<void>(
                builder: (_) => EventDetailsScreen(
                  event: event,
                  now: widget.now,
                  alreadyAttended: attended,
                  location: widget.location,
                  onCheckIn: () => navigator.push(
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
          },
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
    return MaterialApp(
      title: 'EventPass',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      home: home,
    );
  }
}