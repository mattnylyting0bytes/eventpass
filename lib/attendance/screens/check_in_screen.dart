import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_scanner.dart';

const Duration _maxReadingAge = Duration(seconds: 15);

enum _CheckInInputMode { qr, code }

class _CheckInOutcome {
  const _CheckInOutcome({
    required this.success,
    required this.title,
    required this.message,
    required this.icon,
    required this.color,
  });

  final bool success;
  final String title;
  final String message;
  final IconData icon;
  final Color color;
}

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
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _buddyEmailController = TextEditingController();

  _CheckInInputMode _mode = _CheckInInputMode.qr;
  bool _buddyMode = false;
  bool _busy = false;
  bool _done = false;
  String? _inlineMessage;
  _CheckInOutcome? _outcome;
  Future<LocationReading>? _reading;
  DateTime? _readingStartedAt;

  @override
  void initState() {
    super.initState();
    _currentReading().ignore(); // start GPS now so scanning is fast
  }

  @override
  void dispose() {
    _codeController.dispose();
    _buddyEmailController.dispose();
    super.dispose();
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

  void _scanAgain() {
    setState(() {
      _done = false;
      _outcome = null;
      _inlineMessage = null;
    });
  }

  static String _resultMessage(CheckInResult r) => switch (r) {
        CheckInResult.success => 'Checked in!',
        CheckInResult.outsideGeofence => 'You are outside the event area.',
        CheckInResult.eventNotActive => 'This event is not open for check-in.',
        CheckInResult.eventCancelled => 'This event was cancelled.',
        CheckInResult.eventNotFound => 'Event not found.',
        CheckInResult.alreadyCheckedIn => 'You already checked in.',
        CheckInResult.rejected =>
          'The code was not accepted. Scan the current code and try again.',
        CheckInResult.invalidCode => 'Enter a valid 8-character code slip.',
        CheckInResult.codeAlreadyUsed => 'This code slip has already been used.',
        CheckInResult.invalidEmail => 'Enter a valid student email address.',
      };

  static String _resultTitle(CheckInResult r) => switch (r) {
        CheckInResult.success || CheckInResult.alreadyCheckedIn =>
          'Done attendance',
        CheckInResult.outsideGeofence => 'Outside geofence',
        CheckInResult.eventNotActive => 'Event closed',
        CheckInResult.eventCancelled => 'Event cancelled',
        CheckInResult.eventNotFound => 'Missing event',
        CheckInResult.rejected => 'Expired or invalid code',
        CheckInResult.invalidCode => 'Invalid code slip',
        CheckInResult.codeAlreadyUsed => 'Code already used',
        CheckInResult.invalidEmail => 'Invalid student email',
      };

  static IconData _resultIcon(CheckInResult r) => switch (r) {
        CheckInResult.success || CheckInResult.alreadyCheckedIn =>
          Icons.check_circle_rounded,
        CheckInResult.outsideGeofence => Icons.location_off_rounded,
        CheckInResult.eventNotActive => Icons.schedule_rounded,
        CheckInResult.eventCancelled => Icons.cancel_rounded,
        CheckInResult.eventNotFound => Icons.search_off_rounded,
        CheckInResult.rejected || CheckInResult.invalidCode =>
          Icons.qr_code_2_rounded,
        CheckInResult.codeAlreadyUsed => Icons.block_rounded,
        CheckInResult.invalidEmail => Icons.mail_outline_rounded,
      };

  static String _locationMessage(LocationStatus s) => switch (s) {
        LocationStatus.permissionDenied =>
          'Location permission is needed to check in.',
        LocationStatus.serviceDisabled =>
          'Turn on location services and try again.',
        LocationStatus.mockedLocation =>
          'A fake location was detected. Turn it off and try again.',
        LocationStatus.ok => 'Something went wrong. Please try again.',
      };

  Future<void> _executeCheckIn(
    Future<CheckInResult> Function(LatLng position) perform,
  ) async {
    setState(() {
      _busy = true;
      _inlineMessage = 'Checking...';
    });

    _CheckInOutcome outcome;
    var done = false;
    try {
      final reading = await _currentReading();
      final position = reading.position;
      if (reading.status != LocationStatus.ok || position == null) {
        outcome = _CheckInOutcome(
          success: false,
          title: 'Location required',
          message: _locationMessage(reading.status),
          icon: Icons.location_disabled_rounded,
          color: AppColors.error,
        );
      } else {
        final result = await perform(position);
        done = result == CheckInResult.success ||
            result == CheckInResult.alreadyCheckedIn;
        outcome = _CheckInOutcome(
          success: done,
          title: _resultTitle(result),
          message: _resultMessage(result),
          icon: _resultIcon(result),
          color: done ? AppColors.success : AppColors.error,
        );
      }
    } on FirebaseException catch (e) {
      debugPrint('Check-in failed: ${e.code} ${e.message}');
      outcome = _CheckInOutcome(
        success: false,
        title: 'Check-in failed',
        message: e.code == 'permission-denied'
            ? 'Permission denied. Publish the updated firestore.rules and try again.'
            : 'Something went wrong. Please try again.',
        icon: Icons.error_outline_rounded,
        color: AppColors.error,
      );
    } catch (e) {
      debugPrint('Check-in failed: ${e.runtimeType}');
      outcome = const _CheckInOutcome(
        success: false,
        title: 'Check-in failed',
        message: 'Something went wrong. Please try again.',
        icon: Icons.error_outline_rounded,
        color: AppColors.error,
      );
    } finally {
      _busy = false;
    }

    if (!mounted) return;
    if (!done) _discardReading();
    setState(() {
      _done = done;
      _inlineMessage = null;
      _outcome = outcome;
    });
  }

  Future<void> _onScanned(String raw) async {
    if (_busy || _done || _outcome != null) return;

    final payload = parseQrPayload(raw);
    if (payload == null) {
      setState(() => _inlineMessage = 'That is not an EventPass QR code.');
      return;
    }
    if (payload.eventId != widget.eventId) {
      setState(() => _inlineMessage = 'This QR code is for a different event.');
      return;
    }

    await _executeCheckIn((position) {
      if (_buddyMode) {
        return widget.service.checkInBuddy(
          eventId: widget.eventId,
          recordedByUid: widget.studentId,
          classmateEmail: _buddyEmailController.text,
          qrToken: payload.token,
          position: position,
          now: widget.now(),
        );
      }
      return widget.service.checkIn(
        eventId: widget.eventId,
        studentId: widget.studentId,
        qrToken: payload.token,
        position: position,
        now: widget.now(),
        studentEmail: widget.studentEmail,
      );
    });
  }

  Future<void> _submitCode() async {
    if (_busy || _done || _outcome != null) return;
    final code = _codeController.text;
    await _executeCheckIn((position) {
      if (_buddyMode) {
        return widget.service.checkInBuddy(
          eventId: widget.eventId,
          recordedByUid: widget.studentId,
          classmateEmail: _buddyEmailController.text,
          singleUseCode: code,
          position: position,
          now: widget.now(),
        );
      }
      return widget.service.checkInWithCode(
        eventId: widget.eventId,
        studentId: widget.studentId,
        code: code,
        position: position,
        now: widget.now(),
        studentEmail: widget.studentEmail,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final outcome = _outcome;
    final inlineMessage = _inlineMessage;
    return Scaffold(
      appBar: AppBar(title: const Text('Event check-in')),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: outcome != null
              ? _OutcomeView(
                  outcome: outcome,
                  onScanAgain: outcome.success ? null : _scanAgain,
                  onBack: () => Navigator.of(context).maybePop(),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  key: const Key('modeQrChip'),
                                  label: const Text('Scan QR'),
                                  selected: _mode == _CheckInInputMode.qr,
                                  onSelected: (_) => setState(
                                    () => _mode = _CheckInInputMode.qr,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ChoiceChip(
                                  key: const Key('modeCodeChip'),
                                  label: const Text('Enter Code'),
                                  selected: _mode == _CheckInInputMode.code,
                                  onSelected: (_) => setState(
                                    () => _mode = _CheckInInputMode.code,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('No phone? Check in a classmate'),
                              Switch(
                                key: const Key('buddyModeSwitch'),
                                value: _buddyMode,
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(() => _buddyMode = v),
                              ),
                            ],
                          ),
                          if (_buddyMode) ...[
                            const SizedBox(height: 6),
                            TextField(
                              key: const Key('classmateEmailField'),
                              controller: _buddyEmailController,
                              keyboardType: TextInputType.emailAddress,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'Classmate student email',
                                prefixIcon: Icon(Icons.person_add_alt_1_rounded),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      child: _mode == _CheckInInputMode.qr
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    widget.scannerBuilder(_onScanned),
                                    const IgnorePointer(
                                      child: Center(child: _ViewfinderFrame()),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Center(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(20),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 420),
                                  child: GlassCard(
                                    highlighted: true,
                                    padding: const EdgeInsets.all(22),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          'Enter single-use slip code',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        const SizedBox(height: 12),
                                        TextField(
                                          key: const Key('singleUseCodeField'),
                                          controller: _codeController,
                                          textCapitalization:
                                              TextCapitalization.characters,
                                          autocorrect: false,
                                          decoration: const InputDecoration(
                                            labelText: '8-character code',
                                            prefixIcon: Icon(
                                              Icons.confirmation_number_outlined,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        FilledButton.icon(
                                          key: const Key('submitCodeButton'),
                                          onPressed: _busy ? null : _submitCode,
                                          icon: const Icon(
                                            Icons.verified_outlined,
                                          ),
                                          label: const Text('Verify & check in'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_busy) ...[
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Flexible(
                              child: Text(
                                inlineMessage ??
                                    (_mode == _CheckInInputMode.qr
                                        ? 'Scan the event QR code'
                                        : 'Enter your slip code and verify GPS'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: (!_busy && inlineMessage != null)
                                      ? scheme.error
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _OutcomeView extends StatelessWidget {
  const _OutcomeView({
    required this.outcome,
    required this.onScanAgain,
    required this.onBack,
  });

  final _CheckInOutcome outcome;
  final VoidCallback? onScanAgain;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: GlassCard(
            highlighted: outcome.success,
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: outcome.color.withValues(alpha: 0.16),
                      border: Border.all(
                        color: outcome.color.withValues(alpha: 0.45),
                        width: 2,
                      ),
                    ),
                    child: Icon(outcome.icon, size: 48, color: outcome.color),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  outcome.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  outcome.message,
                  key: const Key('checkInOutcomeMessage'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? AppColors.textMuted : AppColors.slateMuted,
                  ),
                ),
                const SizedBox(height: 24),
                if (onScanAgain != null) ...[
                  FilledButton.icon(
                    key: const Key('scanAgainButton'),
                    onPressed: onScanAgain,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton(
                  key: const Key('backToEventsButton'),
                  onPressed: onBack,
                  child: const Text('Back to events'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewfinderFrame extends StatelessWidget {
  const _ViewfinderFrame();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 210,
      height: 210,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.75),
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 24,
          ),
        ],
      ),
    );
  }
}
