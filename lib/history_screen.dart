import 'dart:async';

import 'package:flutter/material.dart';
import 'history.dart';
import 'repositories.dart';

String _format(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

/// The events one student checked in to, newest first.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.studentId,
    required this.attendance,
    required this.events,
  });

  final String studentId;
  final AttendanceRepository attendance;
  final EventRepository events;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<HistoryEntry>> _future = _load();

  Future<List<HistoryEntry>> _load() async {
    try {
      final (records, events) = await (
        widget.attendance.listForStudent(widget.studentId),
        widget.events.listEvents(),
      ).wait;
      return buildHistory(attendance: records, events: events);
    } catch (e) {
      debugPrint('Loading history failed: ${e.runtimeType}');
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
      appBar: AppBar(title: const Text('My history')),
      body: FutureBuilder<List<HistoryEntry>>(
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
                  const Text('Could not load your history.'),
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
          final entries = snapshot.data ?? const <HistoryEntry>[];
          if (entries.isEmpty) {
            return const Center(
              child: Text('You have not checked in to any event yet.'),
            );
          }
          final count = entries.length;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  count == 1 ? '1 event attended' : '$count events attended',
                  key: const Key('historyCount'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: count,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return ListTile(
                      key: Key('history_${entry.eventId}'),
                      title: Text(entry.eventName),
                      subtitle: Text(_format(entry.checkedInAt.toLocal())),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}