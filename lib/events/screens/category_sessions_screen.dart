import 'package:flutter/material.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/attendance/screens/category_report_screen.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import 'package:eventpass/events/widgets/event_session_tile.dart';

/// Shows the days and sessions for a single event category on its own screen.
class CategorySessionsScreen extends StatefulWidget {
  const CategorySessionsScreen({
    super.key,
    required this.category,
    required this.eventsRepo,
    required this.now,
    required this.onSelect,
    this.openOnly = true,
    this.excludeCancelled = false,
    this.attendedEventIds = const {},
    this.showMissedStatus = false,
    this.canceller,
    this.attendance,
  });

  final String? category;
  final EventRepository eventsRepo;
  final DateTime Function() now;
  final void Function(BuildContext context, Event event) onSelect;
  final bool openOnly;
  final bool excludeCancelled;
  final Set<String> attendedEventIds;
  final bool showMissedStatus;
  final EventCancelRepository? canceller;
  final AttendanceRepository? attendance;

  @override
  State<CategorySessionsScreen> createState() => _CategorySessionsScreenState();
}

class _CategorySessionsScreenState extends State<CategorySessionsScreen> {
  late Future<List<Event>> _future = _load();
  Stream<List<Event>>? _stream;
  bool _bulkBusy = false;

  EventCancelRepository? get _canceller {
    if (widget.openOnly || widget.excludeCancelled) return null;
    if (widget.canceller != null) return widget.canceller;
    final repo = widget.eventsRepo;
    return repo is EventCancelRepository ? repo as EventCancelRepository : null;
  }

  @override
  void initState() {
    super.initState();
    final repo = widget.eventsRepo;
    if (repo is EventStreamRepository) {
      _stream = (repo as EventStreamRepository).watchEvents().map(_filter);
    }
  }

  List<Event> _filter(List<Event> all) {
    final matching = all.where((e) => e.category == widget.category);
    if (widget.openOnly) return openEvents(matching, widget.now());
    final visible = widget.excludeCancelled
        ? matching.where((e) => !e.cancelled)
        : matching;
    return sortedByStart(visible);
  }

  Future<List<Event>> _load() async => _filter(await widget.eventsRepo.listEvents());

  Future<void> _refresh() async {
    final future = _load();
    setState(() {
      _future = future;
    });
    await future;
  }

  Future<void> _bulkSetCancelled(
    List<Event> targets, {
    required bool cancelled,
  }) async {
    final canceller = _canceller;
    if (canceller == null || _bulkBusy) return;
    final eligible = targets.where((e) => e.cancelled != cancelled).toList();
    if (eligible.isEmpty) return;

    final scopeLabel = widget.category ?? 'Other events';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(cancelled ? 'Cancel all events?' : 'Restore all events?'),
        content: Text(
          cancelled
              ? 'This will cancel ${eligible.length} ${eligible.length == 1 ? "session" : "sessions"} in $scopeLabel.'
              : 'This will restore ${eligible.length} cancelled ${eligible.length == 1 ? "session" : "sessions"} in $scopeLabel.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep as is'),
          ),
          FilledButton(
            key: const Key('confirmCancelAllButton'),
            style: cancelled
                ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(cancelled ? 'Cancel all' : 'Restore all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _bulkBusy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      for (final e in eligible) {
        await canceller.setCancelled(e.id, cancelled: cancelled);
      }
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            cancelled
                ? 'Cancelled ${eligible.length} ${eligible.length == 1 ? "event" : "events"}.'
                : 'Restored ${eligible.length} ${eligible.length == 1 ? "event" : "events"}.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update events. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _bulkBusy = false);
    }
  }

  Widget _buildContent(AsyncSnapshot<List<Event>> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData &&
        !snapshot.hasError) {
      return const LoadingView();
    }
    if (snapshot.connectionState != ConnectionState.done && _stream == null) {
      return const LoadingView();
    }
    if (snapshot.hasError) {
      return ErrorView(
        message: 'Could not load sessions.',
        onRetry: _refresh,
      );
    }
    final events = snapshot.data ?? const <Event>[];
    if (events.isEmpty) {
      return const EmptyView(
        icon: Icons.event_busy_rounded,
        message: 'No sessions in this category.',
      );
    }

    final keySuffix = widget.category ?? 'other';
    final showAdminBar =
        !widget.openOnly &&
        !widget.excludeCancelled &&
        (_canceller != null ||
            (widget.attendance != null && widget.category != null));

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (showAdminBar)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (widget.attendance != null && widget.category != null)
                    TextButton.icon(
                      key: Key('categoryReport_$keySuffix'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CategoryAttendanceReportScreen(
                            category: widget.category!,
                            events: events,
                            attendance: widget.attendance!,
                          ),
                        ),
                      ),
                      icon: const Icon(
                        Icons.table_chart_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      label: const Text(
                        'Report',
                        style: TextStyle(color: AppColors.primary),
                      ),
                    ),
                  if (_canceller != null && events.any((e) => !e.cancelled))
                    TextButton.icon(
                      key: Key('cancelCategory_$keySuffix'),
                      onPressed: _bulkBusy
                          ? null
                          : () => _bulkSetCancelled(events, cancelled: true),
                      icon: const Icon(
                        Icons.cancel_outlined,
                        size: 16,
                        color: AppColors.error,
                      ),
                      label: const Text(
                        'Cancel all',
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  if (_canceller != null && events.any((e) => e.cancelled))
                    TextButton.icon(
                      key: Key('restoreCategory_$keySuffix'),
                      onPressed: _bulkBusy
                          ? null
                          : () => _bulkSetCancelled(events, cancelled: false),
                      icon: const Icon(Icons.restore_rounded, size: 16),
                      label: const Text('Restore all'),
                    ),
                ],
              ),
            ),
          for (final dayGroup in groupEventsByDay(events)) ...[
            if (dayGroup.dayLabel != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                child: Text(
                  dayGroup.dayLabel!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            for (final event in dayGroup.events) ...[
              EventSessionTile(
                event: event,
                now: widget.now,
                attended: widget.attendedEventIds.contains(event.id),
                showMissedStatus: widget.showMissedStatus,
                onTap: () => widget.onSelect(context, event),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = _stream;
    return Scaffold(
      appBar: AppBar(title: Text(widget.category ?? 'Other events')),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: stream != null
              ? StreamBuilder<List<Event>>(
                  stream: stream,
                  builder: (context, snapshot) => _buildContent(snapshot),
                )
              : FutureBuilder<List<Event>>(
                  future: _future,
                  builder: (context, snapshot) => _buildContent(snapshot),
                ),
        ),
      ),
    );
  }
}
