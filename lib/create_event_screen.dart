import 'package:flutter/material.dart';
import 'event.dart';
import 'location.dart';
import 'repositories.dart';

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
  });

  final EventRepository events;
  final DateTime Function() now;
  final DateTimePicker pickDateTime;
  final Event? editing;
  final LocationProvider? location;

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  late final TextEditingController _name;
  late final TextEditingController _lat;
  late final TextEditingController _lng;
  late final TextEditingController _radius;
  DateTime? _startsAt;
  DateTime? _endsAt;
  String? _error;
  bool _saving = false;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    _name = TextEditingController(text: editing?.name);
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
    _lat.dispose();
    _lng.dispose();
    _radius.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final picked =
        await widget.pickDateTime(context, _startsAt ?? widget.now());
    if (!mounted || picked == null) return;
    setState(() => _startsAt = picked);
  }

  Future<void> _pickEnd() async {
    final initial =
        _endsAt ?? (_startsAt ?? widget.now()).add(const Duration(hours: 1));
    final picked = await widget.pickDateTime(context, initial);
    if (!mounted || picked == null) return;
    setState(() => _endsAt = picked);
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

    final NewEvent newEvent;
    try {
      newEvent = NewEvent.parse(
        name: _name.text,
        latitude: _lat.text,
        longitude: _lng.text,
        radiusMeters: _radius.text,
        startsAt: _startsAt,
        endsAt: _endsAt,
      );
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
    final editing = widget.editing;
    try {
      if (editing == null) {
        await widget.events.createEvent(newEvent);
      } else {
        await widget.events.updateEvent(editing.id, newEvent);
      }
    } on EventNotFoundException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'This event no longer exists.';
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
      content: Text(editing == null ? 'Event created.' : 'Event updated.'),
    ));
    navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final start = _startsAt;
    final end = _endsAt;
    const decimal = TextInputType.numberWithOptions(decimal: true, signed: true);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing == null ? 'Create event' : 'Edit event'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            key: const Key('eventName'),
            controller: _name,
            decoration: const InputDecoration(labelText: 'Event name'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('eventLatitude'),
            controller: _lat,
            keyboardType: decimal,
            decoration: const InputDecoration(labelText: 'Latitude'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('eventLongitude'),
            controller: _lng,
            keyboardType: decimal,
            decoration: const InputDecoration(labelText: 'Longitude'),
          ),
          if (widget.location != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('useLocationButton'),
              onPressed: (_saving || _locating) ? null : _useMyLocation,
              child: Text(
                _locating ? 'Finding your location...' : 'Use my current location',
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('eventRadius'),
            controller: _radius,
            keyboardType: decimal,
            decoration: const InputDecoration(labelText: 'Radius (meters)'),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('pickStartButton'),
            onPressed: _saving ? null : _pickStart,
            child: Text(start == null ? 'Choose start' : 'Starts: ${_format(start)}'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('pickEndButton'),
            onPressed: _saving ? null : _pickEnd,
            child: Text(end == null ? 'Choose end' : 'Ends: ${_format(end)}'),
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
            child: Text(_saving ? 'Saving...' : 'Save event'),
          ),
        ],
      ),
    );
  }
}