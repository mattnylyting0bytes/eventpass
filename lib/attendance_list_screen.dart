import 'package:flutter/material.dart';
import 'attendance.dart';
import 'event.dart';
import 'repositories.dart';

String _format(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} '
      '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

String _studentLabel(Attendance a) {
  final email = a.studentEmail;
  if (email != null) return email;
  final id = a.studentId;
  return 'Student ${id.length > 8 ? id.substring(0, 8) : id}';
}

/// Who checked in to one event, newest first. The admin refreshes by hand.
class AttendanceListScreen extends StatefulWidget {
  const AttendanceListScreen({
    super.key,
    required this.event,
    required this.attendance,
  });

  final Event event;
  final AttendanceRepository attendance;

  @override
  State<AttendanceListScreen> createState() => _AttendanceListScreenState();
}

class _AttendanceListScreenState extends State<AttendanceListScreen> {
  late Future<List<Attendance>> _future = _load();

  Future<List<Attendance>> _load() async {
    try {
      final records = await widget.attendance.listForEvent(widget.event.id);
      return sortedByNewest(records);
    } catch (e) {
      debugPrint('Loading attendance failed: ${e.runtimeType}');
      rethrow;
    }
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event.name),
        actions: [
          IconButton(
            key: const Key('refreshButton'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _reload,
          ),
        ],
      ),
      body: FutureBuilder<List<Attendance>>(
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
                  const Text('Could not load attendance.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('retryButton'),
                    onPressed: _reload,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            );
          }
          final records = snapshot.data ?? const <Attendance>[];
          if (records.isEmpty) {
            return const Center(child: Text('Nobody has checked in yet.'));
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${records.length} checked in',
                  key: const Key('attendanceCount'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: records.length,
                  itemBuilder: (context, index) {
                    final record = records[index];
                    return ListTile(
                      key: Key('attendance_${record.studentId}'),
                      title: Text(_studentLabel(record)),
                      subtitle: Text(_format(record.checkedInAt.toLocal())),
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