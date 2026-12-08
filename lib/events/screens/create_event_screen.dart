import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/geofence_map_view.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';

typedef DateTimePicker = Future<DateTime?> Function(
  BuildContext context,
  DateTime initial,
);

/// The real picker: a date dialog, then a time dialog. Null if cancelled.
Future<DateTime?> pickDateAndTime(BuildContext context, DateTime initial) async {
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(initial.year - 1),
    lastDate: DateTime(initial.year + 5),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

String _format(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

String _formatDateOnly(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

String _formatTimeOfDay(TimeOfDay t) {
  final hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  final min = t.minute.toString().padLeft(2, '0');
  final period = t.period == DayPeriod.am ? 'AM' : 'PM';
  return '$hour12:$min $period';
}

/// 200.0 shows as "200", 8.49237 stays "8.49237".
String _plain(double value) =>
    value == value.truncateToDouble() ? value.toInt().toString() : value.toString();

String _locationProblem(LocationStatus status) => switch (status) {
      LocationStatus.permissionDenied =>
        'Location permission is needed to use your location.',
      LocationStatus.serviceDisabled => 'Turn on location services and try again.',
      LocationStatus.mockedLocation =>
        'A fake location was detected. Turn it off and try again.',
      LocationStatus.ok => 'Could not get your location. Please try again.',
    };

class _ScheduleSlot {
  _ScheduleSlot({
    required this.keyPrefix,
    required this.label,
    required this.enabled,
    required this.start,
    required this.end,
  });

  final String keyPrefix;
  final String label;
  bool enabled;
  TimeOfDay start;
  TimeOfDay end;
}

/// The form for a new event, or, with [editing], for changing an existing one.
/// It closes with `true` after a successful save. With a [location] provider
/// it offers a button that fills in the coordinates from the device.
class CreateEventScreen extends StatefulWidget {
  const CreateEventScreen({
    super.key,
    required this.events,
    required this.now,
    this.pickDateTime = pickDateAndTime,
    this.editing,
    this.location,
    this.canceller,
  });

  final EventRepository events;
  final DateTime Function() now;
  final DateTimePicker pickDateTime;
  final Event? editing;
  final LocationProvider? location;
  final EventCancelRepository? canceller;

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  late final TextEditingController _name;
  late final TextEditingController _category;
  late final TextEditingController _dayLabel;
  late final TextEditingController _sessionLabel;
  late final TextEditingController _lat;
  late final TextEditingController _lng;
  late final TextEditingController _radius;
  DateTime? _startsAt;
  DateTime? _endsAt;
  String? _error;
  bool _saving = false;
  bool _locating = false;
  bool _multiSession = false;

  late final List<_ScheduleSlot> _slots = [
    _ScheduleSlot(
      keyPrefix: 'morningIn',
      label: 'Morning In',
      enabled: true,
      start: const TimeOfDay(hour: 7, minute: 20),
      end: const TimeOfDay(hour: 8, minute: 0),
    ),
    _ScheduleSlot(
      keyPrefix: 'morningOut',
      label: 'Morning Out',
      enabled: true,
      start: const TimeOfDay(hour: 11, minute: 30),
      end: const TimeOfDay(hour: 12, minute: 0),
    ),
    _ScheduleSlot(
      keyPrefix: 'afternoonIn',
      label: 'Afternoon In',
      enabled: true,
      start: const TimeOfDay(hour: 13, minute: 0),
      end: const TimeOfDay(hour: 13, minute: 30),
    ),
    _ScheduleSlot(
      keyPrefix: 'afternoonOut',
      label: 'Afternoon Out',
      enabled: true,
      start: const TimeOfDay(hour: 16, minute: 30),
      end: const TimeOfDay(hour: 17, minute: 0),
    ),
  ];

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    _name = TextEditingController(text: editing?.name);
    _category = TextEditingController(text: editing?.category);
    _dayLabel = TextEditingController(text: editing?.dayLabel);
    _sessionLabel = TextEditingController(text: editing?.sessionLabel);
    _lat = TextEditingController(
      text: editing == null ? null : _plain(editing.center.latitude),
    );
    _lng = TextEditingController(
      text: editing == null ? null : _plain(editing.center.longitude),
    );
    _radius = TextEditingController(
      text: editing == null ? '100' : _plain(editing.radiusMeters),
    );
    _startsAt = editing?.startsAt.toLocal();
    _endsAt = editing?.endsAt.toLocal();
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _dayLabel.dispose();
    _sessionLabel.dispose();
    _lat.dispose();
    _lng.dispose();
    _radius.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final initial = _startsAt ?? widget.now();
    final DateTime? picked;
    if (_multiSession && widget.pickDateTime == pickDateAndTime) {
      picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(initial.year - 1),
        lastDate: DateTime(initial.year + 5),
      );
    } else {
      picked = await widget.pickDateTime(context, initial);
    }
    if (!mounted || picked == null) return;
    final pickedDate = picked;
    setState(() {
      _startsAt = pickedDate;
      final currentEnd = _endsAt;
      if (_multiSession &&
          (currentEnd == null || currentEnd.isBefore(pickedDate))) {
        _endsAt = pickedDate;
      }
    });
  }

  Future<void> _pickEnd() async {
    final initial = _endsAt ??
        (_multiSession
            ? (_startsAt ?? widget.now())
            : (_startsAt ?? widget.now()).add(const Duration(hours: 1)));
    final DateTime? picked;
    if (_multiSession && widget.pickDateTime == pickDateAndTime) {
      picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(initial.year - 1),
        lastDate: DateTime(initial.year + 5),
      );
    } else {
      picked = await widget.pickDateTime(context, initial);
    }
    if (!mounted || picked == null) return;
    setState(() => _endsAt = picked);
  }

  Future<void> _pickSlotTime(_ScheduleSlot slot, {required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? slot.start : slot.end,
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (isStart) {
        slot.start = picked;
      } else {
        slot.end = picked;
      }
    });
  }

  int _computedDayCount() {
    final start = _startsAt;
    final end = _endsAt;
    if (start == null || end == null) return 0;
    final startDate = DateTime(start.year, start.month, start.day);
    final endDate = DateTime(end.year, end.month, end.day);
    if (endDate.isBefore(startDate)) return 0;
    return endDate.difference(startDate).inDays + 1;
  }

  /// Fills latitude and longitude from the device. Any problem is shown and
  /// the fields stay as they were.
  Future<void> _useMyLocation() async {
    final location = widget.location;
    if (location == null || _locating || _saving) return;
    setState(() {
      _locating = true;
      _error = null;
    });
    String problem;
    try {
      final reading = await location.currentPosition();
      final position = reading.position;
      if (reading.status == LocationStatus.ok && position != null) {
        if (!mounted) return;
        setState(() {
          _lat.text = position.latitude.toStringAsFixed(6);
          _lng.text = position.longitude.toStringAsFixed(6);
          _locating = false;
        });
        return;
      }
      problem = _locationProblem(reading.status);
    } catch (e) {
      debugPrint('Getting the location failed: ${e.runtimeType}');
      problem = 'Could not get your location. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _locating = false;
      _error = problem;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final editing = widget.editing;

    final List<NewEvent> batch = [];
    try {
      if (_multiSession && editing == null) {
        final activeSlots = _slots.where((s) => s.enabled).toList();
        if (activeSlots.isEmpty) {
          throw const FormatException('Enable at least one attendance slot.');
        }
        final baseStart = _startsAt;
        final baseEnd = _endsAt;
        if (baseStart == null || baseEnd == null) {
          throw const FormatException('Choose both start and end dates.');
        }
        final days = _computedDayCount();
        if (days <= 0) {
          throw const FormatException('End date must be on or after start date.');
        }
        if (days > 14) {
          throw const FormatException('Date range must be at most 14 days.');
        }

        final baseName = _name.text.trim();
        final cat =
            _category.text.trim().isEmpty ? baseName : _category.text.trim();
        for (var d = 0; d < days; d++) {
          final dayNum = d + 1;
          final dayDate =
              DateTime(baseStart.year, baseStart.month, baseStart.day + d);
          for (final slot in activeSlots) {
            final startDt = DateTime(
              dayDate.year,
              dayDate.month,
              dayDate.day,
              slot.start.hour,
              slot.start.minute,
            );
            final endDt = DateTime(
              dayDate.year,
              dayDate.month,
              dayDate.day,
              slot.end.hour,
              slot.end.minute,
            );
            if (!endDt.isAfter(startDt)) {
              throw FormatException(
                '${slot.label} end time must be after start time.',
              );
            }
            batch.add(NewEvent.parse(
              name: '$baseName - Day $dayNum ${slot.label}',
              latitude: _lat.text,
              longitude: _lng.text,
              radiusMeters: _radius.text,
              startsAt: startDt,
              endsAt: endDt,
              category: cat,
              dayLabel: 'Day $dayNum',
              sessionLabel: slot.label,
            ));
          }
        }
      } else {
        batch.add(NewEvent.parse(
          name: _name.text,
          latitude: _lat.text,
          longitude: _lng.text,
          radiusMeters: _radius.text,
          startsAt: _startsAt,
          endsAt: _endsAt,
          category: _category.text,
          dayLabel: _dayLabel.text,
          sessionLabel: _sessionLabel.text,
        ));
      }
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      if (editing == null) {
        for (final item in batch) {
          await widget.events.createEvent(item);
        }
      } else {
        await widget.events.updateEvent(editing.id, batch.first);
      }
    } on EventNotFoundException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'This event no longer exists.';
      });
      return;
    } on FirebaseException catch (e) {
      debugPrint('Saving event failed: ${e.code}');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.code == 'permission-denied'
            ? 'Permission denied. Publish firestore.rules in Firebase Console and try again.'
            : 'Could not save the event. Please try again.';
      });
      return;
    } catch (e) {
      debugPrint('Saving event failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save the event. Please try again.';
      });
      return;
    }
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(
        editing != null
            ? 'Event updated.'
            : (batch.length > 1
                ? 'Created ${batch.length} event sessions.'
                : 'Event created.'),
      ),
    ));
    navigator.pop(true);
  }

  Future<void> _setCancelled(bool cancelled) async {
    final editing = widget.editing;
    final canceller = widget.canceller;
    if (editing == null || canceller == null || _saving || _locating) return;

    if (cancelled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Cancel this event?'),
          content: const Text(
            'Students will not see it or be able to check in. You can restore it later.',
          ),
          actions: [
            TextButton(
              key: const Key('keepEventButton'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep event'),
            ),
            FilledButton(
              key: const Key('confirmCancelButton'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Cancel event'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await canceller.setCancelled(editing.id, cancelled: cancelled);
    } on EventNotFoundException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'This event no longer exists.';
      });
      return;
    } catch (e) {
      debugPrint('Updating event status failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not update the event. Please try again.';
      });
      return;
    }
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(cancelled ? 'Event cancelled.' : 'Event restored.'),
    ));
    navigator.pop(true);
  }

  LatLng _previewCenter() {
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if (lat != null &&
        lng != null &&
        lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180) {
      return LatLng(lat, lng);
    }
    return const LatLng(8.4857, 124.6565);
  }

  double _previewRadius() {
    final r = double.tryParse(_radius.text.trim());
    return (r != null && r.isFinite && r > 0 && r <= maxEventRadiusMeters)
        ? r
        : 100;
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final start = _startsAt;
    final end = _endsAt;
    final editing = widget.editing;
    final isCancelled = editing?.cancelled ?? false;
    const decimal = TextInputType.numberWithOptions(decimal: true, signed: true);
    final activeSlotCount = _slots.where((s) => s.enabled).length;
    final dayCount = _computedDayCount();
    final totalSessions = dayCount * activeSlotCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(editing == null ? 'Create event' : 'Edit event'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (isCancelled) ...[
            Container(
              key: const Key('cancelledBanner'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'This event is cancelled.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            key: const Key('eventName'),
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Event name (e.g. IT DAYS)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('eventCategory'),
            controller: _category,
            decoration: const InputDecoration(
              labelText: 'Category (optional, defaults to event name)',
            ),
          ),
          if (editing == null) ...[
            const SizedBox(height: 12),
            GlassCard(
              highlighted: _multiSession,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    key: const Key('multiSessionSwitch'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('By-day event schedule'),
                    subtitle: const Text(
                      'Set start/end dates and custom In/Out times',
                    ),
                    value: _multiSession,
                    onChanged: _saving
                        ? null
                        : (v) => setState(() {
                              _multiSession = v;
                              if (v) {
                                final today = widget.now();
                                _startsAt ??= today;
                                _endsAt ??= today.add(const Duration(days: 1));
                              }
                            }),
                  ),
                  if (_multiSession) ...[
                    const SizedBox(height: 8),
                    for (final slot in _slots) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: slot.enabled
                                ? AppColors.primary.withValues(alpha: 0.45)
                                : Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Checkbox(
                                  key: Key('slot_${slot.keyPrefix}_check'),
                                  value: slot.enabled,
                                  onChanged: _saving
                                      ? null
                                      : (v) => setState(
                                            () => slot.enabled = v ?? false,
                                          ),
                                ),
                                Expanded(
                                  child: Text(
                                    slot.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (slot.enabled)
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      key: Key('slot_${slot.keyPrefix}_start'),
                                      onPressed: _saving
                                          ? null
                                          : () => _pickSlotTime(
                                                slot,
                                                isStart: true,
                                              ),
                                      child: Text(
                                        'From: ${_formatTimeOfDay(slot.start)}',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      key: Key('slot_${slot.keyPrefix}_end'),
                                      onPressed: _saving
                                          ? null
                                          : () => _pickSlotTime(
                                                slot,
                                                isStart: false,
                                              ),
                                      child: Text(
                                        'To: ${_formatTimeOfDay(slot.end)}',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      dayCount <= 0
                          ? 'Choose start and end dates below.'
                          : 'Will create $totalSessions ${totalSessions == 1 ? "session" : "sessions"} ($dayCount ${dayCount == 1 ? "day" : "days"} × $activeSlotCount slots).',
                      key: const Key('multiSessionPreview'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (!_multiSession) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('eventDay'),
                    controller: _dayLabel,
                    decoration: const InputDecoration(
                      labelText: 'Day (optional)',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('eventSession'),
                    controller: _sessionLabel,
                    decoration: const InputDecoration(
                      labelText: 'Session (optional)',
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('eventLatitude'),
            controller: _lat,
            keyboardType: decimal,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Latitude'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('eventLongitude'),
            controller: _lng,
            keyboardType: decimal,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Longitude'),
          ),
          if (widget.location != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('useLocationButton'),
              onPressed: (_saving || _locating) ? null : _useMyLocation,
              child: Text(
                _locating
                    ? 'Finding your location...'
                    : 'Use my current location',
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('eventRadius'),
            controller: _radius,
            keyboardType: decimal,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Radius (meters)'),
          ),
          const SizedBox(height: 14),
          GeofenceMapView(
            key: const Key('createEventGeofenceMap'),
            center: _previewCenter(),
            radiusMeters: _previewRadius(),
            height: 200,
            onTap: (_saving || _locating)
                ? null
                : (point) {
                    setState(() {
                      _lat.text = point.latitude.toStringAsFixed(6);
                      _lng.text = point.longitude.toStringAsFixed(6);
                    });
                  },
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('pickStartButton'),
            onPressed: _saving ? null : _pickStart,
            child: Text(
              start == null
                  ? (_multiSession ? 'Choose start date' : 'Choose start')
                  : (_multiSession
                      ? 'Start date: ${_formatDateOnly(start)}'
                      : 'Starts: ${_format(start)}'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('pickEndButton'),
            onPressed: _saving ? null : _pickEnd,
            child: Text(
              end == null
                  ? (_multiSession ? 'Choose end date' : 'Choose end')
                  : (_multiSession
                      ? 'End date: ${_formatDateOnly(end)}'
                      : 'Ends: ${_format(end)}'),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 16),
            Text(
              error,
              key: const Key('formError'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('saveEventButton'),
            onPressed: (_saving || _locating) ? null : _save,
            child: Text(
              _saving
                  ? 'Saving...'
                  : (_multiSession && editing == null
                      ? 'Create $totalSessions ${totalSessions == 1 ? "session" : "sessions"}'
                      : 'Save event'),
            ),
          ),
          if (editing != null && widget.canceller != null) ...[
            const SizedBox(height: 12),
            if (isCancelled)
              OutlinedButton(
                key: const Key('restoreEventButton'),
                onPressed:
                    (_saving || _locating) ? null : () => _setCancelled(false),
                child: const Text('Restore event'),
              )
            else
              OutlinedButton(
                key: const Key('cancelEventButton'),
                onPressed:
                    (_saving || _locating) ? null : () => _setCancelled(true),
                child: const Text('Cancel event'),
              ),
          ],
        ],
      ),
    );
  }
}
