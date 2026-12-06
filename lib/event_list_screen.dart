import 'package:flutter/material.dart';
import 'event.dart';
import 'repositories.dart';

/// Shows events and calls [onSelect] when one is tapped.
/// With [openOnly] (students) only events open now are shown.
/// Without it (admins) all events are shown, earliest start first.
class EventListScreen extends StatefulWidget {
  const EventListScreen({
    super.key,
    required this.events,
    required this.now,
    required this.onSelect,
    this.openOnly = true,
  });

  final EventRepository events;
  final DateTime Function() now;
  final void Function(BuildContext context, Event event) onSelect;
  final bool openOnly;

  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  late Future<List<Event>> _future = _load();

  Future<List<Event>> _load() async {
    try {
      final all = await widget.events.listEvents();
      return widget.openOnly
          ? openEvents(all, widget.now())
          : sortedByStart(all);
    } catch (e) {
      debugPrint('Loading events failed: ${e.runtimeType}');
      rethrow;
    }
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.openOnly ? 'Open events' : 'All events'),
      ),
      body: FutureBuilder<List<Event>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load events.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('retryButton'),
                    onPressed: _retry,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            );
          }
          final events = snapshot.data ?? const <Event>[];
          if (events.isEmpty) {
            return Center(
              child: Text(
                widget.openOnly
                    ? 'No events are open right now.'
                    : 'No events yet.',
              ),
            );
          }
          return ListView.builder(
            itemCount: events.length,
            itemBuilder: (context, index) {
              final event = events[index];
              return ListTile(
                key: Key('event_${event.id}'),
                title: Text(event.name),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => widget.onSelect(context, event),
              );
            },
          );
        },
      ),
    );
  }
}