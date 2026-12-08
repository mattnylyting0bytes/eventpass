import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';

String _sessionColumnLabel(Event event) {
  final parts = <String>[
    if (event.dayLabel != null && event.dayLabel!.isNotEmpty) event.dayLabel!,
    if (event.sessionLabel != null && event.sessionLabel!.isNotEmpty)
      event.sessionLabel!,
  ];
  return parts.isNotEmpty ? parts.join(' ') : event.name;
}

class _StudentCategoryRow {
  const _StudentCategoryRow({
    required this.studentId,
    required this.email,
    required this.attendedEventIds,
  });

  final String studentId;
  final String? email;
  final Set<String> attendedEventIds;

  String get displayLabel => email != null && email!.isNotEmpty
      ? email!
      : 'Student ${studentId.length > 8 ? studentId.substring(0, 8) : studentId}';
}

List<_StudentCategoryRow> _buildRows(
  List<Event> events,
  Map<String, List<Attendance>> byEventId,
) {
  final emails = <String, String?>{};
  final attended = <String, Set<String>>{};

  for (final event in events) {
    final records = byEventId[event.id] ?? const <Attendance>[];
    for (final r in records) {
      attended.putIfAbsent(r.studentId, () => <String>{}).add(event.id);
      if (r.studentEmail != null && r.studentEmail!.isNotEmpty) {
        emails[r.studentId] = r.studentEmail;
      } else {
        emails.putIfAbsent(r.studentId, () => null);
      }
    }
  }

  final rows = attended.entries
      .map(
        (e) => _StudentCategoryRow(
          studentId: e.key,
          email: emails[e.key],
          attendedEventIds: e.value,
        ),
      )
      .toList();

  rows.sort(
    (a, b) => a.displayLabel.toLowerCase().compareTo(
      b.displayLabel.toLowerCase(),
    ),
  );
  return rows;
}

String _csvEscape(String value) => '"${value.replaceAll('"', '""')}"';

/// Builds a combined CSV matrix across all [events] in a category.
String buildCategoryAttendanceCsv(
  List<Event> events,
  Map<String, List<Attendance>> byEventId,
) {
  final rows = _buildRows(events, byEventId);
  final buffer = StringBuffer();
  final headers = <String>[
    'student_email',
    'student_id',
    'attended_count',
    'total_sessions',
    ...events.map(_sessionColumnLabel),
  ];
  buffer.writeln(headers.map(_csvEscape).join(','));

  for (final row in rows) {
    final cells = <String>[
      row.email ?? '',
      row.studentId,
      '${row.attendedEventIds.length}',
      '${events.length}',
      ...events.map((e) => row.attendedEventIds.contains(e.id) ? 'Yes' : 'No'),
    ];
    buffer.writeln(cells.map(_csvEscape).join(','));
  }
  return buffer.toString();
}

/// Attendance matrix and combined CSV export for all sessions in a category.
class CategoryAttendanceReportScreen extends StatefulWidget {
  const CategoryAttendanceReportScreen({
    super.key,
    required this.category,
    required this.events,
    required this.attendance,
  });

  final String category;
  final List<Event> events;
  final AttendanceRepository attendance;

  @override
  State<CategoryAttendanceReportScreen> createState() =>
      _CategoryAttendanceReportScreenState();
}

class _CategoryAttendanceReportScreenState
    extends State<CategoryAttendanceReportScreen> {
  late Future<Map<String, List<Attendance>>> _future = _load();

  Future<Map<String, List<Attendance>>> _load() async {
    final lists = await Future.wait(
      widget.events.map((e) => widget.attendance.listForEvent(e.id)),
    );
    final result = <String, List<Attendance>>{};
    for (var i = 0; i < widget.events.length; i++) {
      result[widget.events[i].id] = lists[i];
    }
    return result;
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _copyCsv(Map<String, List<Attendance>> byEventId) async {
    final csv = buildCategoryAttendanceCsv(widget.events, byEventId);
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Category CSV copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.category} report'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _reload,
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: FutureBuilder<Map<String, List<Attendance>>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingView();
              }
              if (snapshot.hasError) {
                return ErrorView(
                  message: 'Could not load category report.',
                  onRetry: _reload,
                );
              }
              final byEventId =
                  snapshot.data ?? const <String, List<Attendance>>{};
              final rows = _buildRows(widget.events, byEventId);
              if (rows.isEmpty) {
                return const EmptyView(
                  icon: Icons.people_outline_rounded,
                  message: 'Nobody has checked in to this category yet.',
                );
              }

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: GlassCard(
                      highlighted: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${rows.length} students · ${widget.events.length} sessions',
                              key: const Key('categoryReportSummary'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('exportCategoryCsvButton'),
                            onPressed: () => _copyCsv(byEventId),
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Copy CSV'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        final complete =
                            row.attendedEventIds.length == widget.events.length;
                        final badgeColor = complete
                            ? AppColors.success
                            : AppColors.primary;

                        return GlassCard(
                          padding: const EdgeInsets.all(14),
                          borderRadius: 18,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      row.displayLabel,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      '${row.attendedEventIds.length}/${widget.events.length}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: widget.events.map((event) {
                                  final present = row.attendedEventIds.contains(
                                    event.id,
                                  );
                                  final chipColor = present
                                      ? AppColors.success
                                      : muted;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: chipColor.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: chipColor.withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          present
                                              ? Icons.check_circle_rounded
                                              : Icons
                                                    .radio_button_unchecked_rounded,
                                          size: 13,
                                          color: chipColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _sessionColumnLabel(event),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: chipColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
