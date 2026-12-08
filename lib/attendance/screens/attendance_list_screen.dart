import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';

String _studentLabel(Attendance a) {
  final email = a.studentEmail;
  if (email != null) return email;
  final id = a.studentId;
  return 'Student ${id.length > 8 ? id.substring(0, 8) : id}';
}

String buildAttendanceCsv(List<Attendance> records) {
  final buffer = StringBuffer('student_email,student_id,checked_in_at\n');
  for (final r in records) {
    final email = (r.studentEmail ?? '').replaceAll('"', '""');
    final id = r.studentId.replaceAll('"', '""');
    final time = r.checkedInAt.toUtc().toIso8601String();
    buffer.writeln('"$email","$id","$time"');
  }
  return buffer.toString();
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
  String _query = '';
  bool _autoRefresh = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleAutoRefresh() {
    setState(() {
      _autoRefresh = !_autoRefresh;
      _timer?.cancel();
      _timer = _autoRefresh
          ? Timer.periodic(const Duration(seconds: 10), (_) => _reload())
          : null;
    });
  }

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

  Future<void> _copyCsv(List<Attendance> records) async {
    final csv = buildAttendanceCsv(records);
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Attendance CSV copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.attendance;
    final streamRepo =
        repo is AttendanceStreamRepository ? repo as AttendanceStreamRepository : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event.name),
        actions: [
          IconButton(
            key: const Key('autoRefreshToggle'),
            icon: Icon(
              _autoRefresh ? Icons.sync_rounded : Icons.sync_disabled_rounded,
              color: _autoRefresh ? AppColors.primary : null,
            ),
            tooltip: _autoRefresh
                ? 'Auto-refresh on (10s)'
                : 'Enable 10s auto-refresh',
            onPressed: _toggleAutoRefresh,
          ),
          IconButton(
            key: const Key('refreshButton'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _reload,
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: streamRepo != null
              ? StreamBuilder<List<Attendance>>(
                  stream: streamRepo.watchForEvent(widget.event.id),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return ErrorView(
                        message: 'Could not load attendance.',
                        onRetry: _reload,
                      );
                    }
                    if (!snapshot.hasData) {
                      return const LoadingView();
                    }
                    return _buildBody(sortedByNewest(snapshot.data!));
                  },
                )
              : FutureBuilder<List<Attendance>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const LoadingView();
                    }
                    if (snapshot.hasError) {
                      return ErrorView(
                        message: 'Could not load attendance.',
                        onRetry: _reload,
                      );
                    }
                    return _buildBody(snapshot.data ?? const <Attendance>[]);
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildBody(List<Attendance> records) {
    if (records.isEmpty) {
      return const EmptyView(
        icon: Icons.people_outline_rounded,
        message: 'Nobody has checked in yet.',
      );
    }
    final needle = _query.trim().toLowerCase();
    final filtered = needle.isEmpty
        ? records
        : records
              .where(
                (r) =>
                    (r.studentEmail ?? '').toLowerCase().contains(needle) ||
                    r.studentId.toLowerCase().contains(needle),
              )
              .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: GlassCard(
            highlighted: true,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${records.length} checked in',
                    key: const Key('attendanceCount'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('exportCsvButton'),
                  onPressed: () => _copyCsv(filtered),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy CSV'),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: TextField(
            key: const Key('attendanceSearch'),
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              hintText: 'Search by email or student ID',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final record = filtered[index];
              return GlassCard(
                padding: EdgeInsets.zero,
                borderRadius: 18,
                child: ListTile(
                  key: Key('attendance_${record.studentId}'),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(_studentLabel(record)),
                  subtitle: Text(
                    formatDateTimeWithSeconds(record.checkedInAt.toLocal()),
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
