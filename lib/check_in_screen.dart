import 'package:flutter/material.dart';
import 'check_in.dart';
import 'check_in_service.dart';
import 'location.dart';
import 'qr.dart';
import 'qr_scanner.dart';

const Duration _maxReadingAge = Duration(seconds: 15);

class CheckInScreen extends StatefulWidget {
  const CheckInScreen({
    super.key,
    required this.eventId,
    required this.studentId,
    required this.service,
    required this.location,
    this.studentEmail,
    this.scannerBuilder = cameraScannerBuilder,
    this.now = DateTime.now,
  });

  final String eventId;
  final String studentId;
  final CheckInService service;
  final LocationProvider location;

  /// Saved with the check-in so the admin can see who came.
  final String? studentEmail;
  final ScannerBuilder scannerBuilder;
  final DateTime Function() now;

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  bool _busy = false;
  bool _done = false;
  String? _message;
  Future<LocationReading>? _reading;
  DateTime? _readingStartedAt;

  @override
  void initState() {
    super.initState();
    _currentReading().ignore(); // start GPS now so scanning is fast
  }

  /// Reuses the reading only while it is fresh, so an old location is never used.
  Future<LocationReading> _currentReading() {
    final now = widget.now();
    final existing = _reading;
    final startedAt = _readingStartedAt;
    if (existing != null && startedAt != null) {
      final age = now.difference(startedAt);
      if (!age.isNegative && age <= _maxReadingAge) return existing;
    }
    _readingStartedAt = now;
    return _reading = widget.location.currentPosition();
  }

  void _discardReading() {
    _reading = null;
    _readingStartedAt = null;
  }

  static String _resultMessage(CheckInResult r) => switch (r) {
        CheckInResult.success => 'Checked in!',
        CheckInResult.outsideGeofence => 'You are outside the event area.',
        CheckInResult.eventNotActive => 'This event is not open for check-in.',
        CheckInResult.eventNotFound => 'Event not found.',
        CheckInResult.alreadyCheckedIn => 'You already checked in.',
        CheckInResult.rejected =>
          'The code was not accepted. Scan the current code and try again.',
      };

  static String _locationMessage(LocationStatus s) => switch (s) {
        LocationStatus.permissionDenied => 'Location permission is needed to check in.',
        LocationStatus.serviceDisabled => 'Turn on location services and try again.',
        LocationStatus.mockedLocation =>
          'A fake location was detected. Turn it off and try again.',
        LocationStatus.ok => 'Something went wrong. Please try again.',
      };

  Future<void> _onScanned(String raw) async {
    if (_busy || _done) return;

    final payload = parseQrPayload(raw);
    if (payload == null) {
      setState(() => _message = 'That is not an EventPass QR code.');
      return;
    }
    if (payload.eventId != widget.eventId) {
      setState(() => _message = 'This QR code is for a different event.');
      return;
    }

    setState(() {
      _busy = true;
      _message = 'Checking...';
    });

    String message;
    var done = false;
    try {
      final reading = await _currentReading();
      final position = reading.position;
      if (reading.status != LocationStatus.ok || position == null) {
        message = _locationMessage(reading.status);
      } else {
        final result = await widget.service.checkIn(
          eventId: widget.eventId,
          studentId: widget.studentId,
          qrToken: payload.token,
          position: position,
          now: widget.now(),
          studentEmail: widget.studentEmail,
        );
        message = _resultMessage(result);
        done = result == CheckInResult.success ||
            result == CheckInResult.alreadyCheckedIn;
      }
    } catch (e) {
      debugPrint('Check-in failed: ${e.runtimeType}');
      message = 'Something went wrong. Please try again.';
    } finally {
      _busy = false;
    }

    if (!mounted) return;
    if (!done) _discardReading(); // the next scan takes a fresh reading
    setState(() {
      _done = done;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final message = _message;
    final Color? color = _busy || message == null
        ? null
        : (_done ? scheme.primary : scheme.error);
    return Scaffold(
      appBar: AppBar(title: const Text('Event check-in')),
      body: Column(
        children: [
          Expanded(
            child: _done
                ? Center(child: Icon(Icons.check_circle, size: 96, color: scheme.primary))
                : widget.scannerBuilder(_onScanned),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              message ?? 'Scan the event QR code',
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            ),
          ),
        ],
      ),
    );
  }
}