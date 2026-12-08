import 'dart:async';

import 'package:flutter/material.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/attendance/history.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event_repository.dart';

/// The events one student checked in to, newest first.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.studentId,
    required this.attendance,
    required this.events,
    this.showAppBar = true,
  });

  final String studentId;
  final AttendanceRepository attendance;
  final EventRepository events;
  final bool showAppBar;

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
    final body = AmbientBackground(
      child: SafeArea(
        child: FutureBuilder<List<HistoryEntry>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LoadingView();
            }
            if (snapshot.hasError) {
              return ErrorView(
                message: 'Could not load your history.',
                onRetry: _retry,
              );
            }
            final entries = snapshot.data ?? const <HistoryEntry>[];
            if (entries.isEmpty) {
              return const EmptyView(
                icon: Icons.history_rounded,
                message: 'You have not checked in to any event yet.',
              );
            }
            final count = entries.length;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: GlassCard(
                    highlighted: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          count == 1
                              ? '1 event attended'
                              : '$count events attended',
                          key: const Key('historyCount'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: count,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return GlassCard(
                        padding: EdgeInsets.zero,
                        borderRadius: 18,
                        child: ListTile(
                          key: Key('history_${entry.eventId}'),
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.success.withValues(alpha: 0.18),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: AppColors.success,
                              size: 20,
                            ),
                          ),
                          title: Text(entry.eventName),
                          subtitle: Text(
                            formatDateTime(entry.checkedInAt.toLocal()),
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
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
    );

    if (!widget.showAppBar) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('My history')),
      extendBodyBehindAppBar: true,
      body: body,
    );
  }
}
