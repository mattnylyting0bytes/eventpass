import 'package:flutter/material.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import 'package:eventpass/events/screens/category_sessions_screen.dart';
import 'package:eventpass/events/widgets/event_session_tile.dart';

/// Shows events and calls [onSelect] when one is tapped.
/// With [openOnly] (students) only events open now are shown.
/// Without it, all events (optionally filtered by [excludeCancelled]) are
/// shown, earliest start first.
class EventListScreen extends StatefulWidget {
  const EventListScreen({
    super.key,
    required this.events,
    required this.now,
    required this.onSelect,
    this.openOnly = true,
    this.excludeCancelled = false,
    this.attendedEventIds = const {},
    this.showAppBar = true,
    this.showMissedStatus = false,
    this.canceller,
    this.attendance,
  });

  final EventRepository events;
  final DateTime Function() now;
  final void Function(BuildContext context, Event event) onSelect;
  final bool openOnly;
  final bool excludeCancelled;
  final Set<String> attendedEventIds;
  final bool showAppBar;
  final bool showMissedStatus;
  final EventCancelRepository? canceller;
  final AttendanceRepository? attendance;

  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  late Future<List<Event>> _future = _load();
  Stream<List<Event>>? _stream;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final repo = widget.events;
    if (repo is EventStreamRepository) {
      _stream = (repo as EventStreamRepository).watchEvents().map(_filterAndSort);
    }
  }

  List<Event> _filterAndSort(List<Event> all) {
    if (widget.openOnly) {
      return openEvents(all, widget.now());
    }
    final filtered = widget.excludeCancelled
        ? all.where((e) => !e.cancelled)
        : all;
    return sortedByStart(filtered);
  }

  Future<List<Event>> _load() async {
    try {
      final all = await widget.events.listEvents();
      return _filterAndSort(all);
    } catch (e) {
      debugPrint('Loading events failed: ${e.runtimeType}');
      rethrow;
    }
  }

  Future<void> _refresh() async {
    setState(() {
      final repo = widget.events;
      if (repo is EventStreamRepository) {
        _stream =
            (repo as EventStreamRepository).watchEvents().map(_filterAndSort);
      }
      _future = _load();
    });
    await _future;
  }

  void _retry() {
    _refresh().ignore();
  }

  EventCancelRepository? get _canceller {
    if (widget.openOnly || widget.excludeCancelled) return null;
    return widget.canceller ??
        (widget.events is EventCancelRepository
            ? widget.events as EventCancelRepository
            : null);
  }

  bool _bulkBusy = false;

  Future<void> _bulkSetCancelled(
    List<Event> targets, {
    required bool cancelled,
    required String scopeLabel,
  }) async {
    final canceller = _canceller;
    if (canceller == null || _bulkBusy) return;
    final eligible =
        targets.where((e) => e.cancelled != cancelled).toList();
    if (eligible.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          cancelled
              ? 'Cancel ${eligible.length} ${eligible.length == 1 ? "event" : "events"}?'
              : 'Restore ${eligible.length} ${eligible.length == 1 ? "event" : "events"}?',
        ),
        content: Text(
          cancelled
              ? 'All active sessions in $scopeLabel will be cancelled.'
              : 'All cancelled sessions in $scopeLabel will be restored.',
        ),
        actions: [
          TextButton(
            key: const Key('keepAllButton'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            key: const Key('confirmCancelAllButton'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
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
      messenger.showSnackBar(SnackBar(
        content: Text(
          cancelled
              ? 'Cancelled ${eligible.length} ${eligible.length == 1 ? "event" : "events"}.'
              : 'Restored ${eligible.length} ${eligible.length == 1 ? "event" : "events"}.',
        ),
      ));
    } catch (e) {
      debugPrint('Bulk cancel failed: ${e.runtimeType}');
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
    if (snapshot.connectionState != ConnectionState.done &&
        _stream == null) {
      return const LoadingView();
    }
    if (snapshot.hasError) {
      return ErrorView(
        message: 'Could not load events.',
        onRetry: _retry,
      );
    }
    final allEvents = snapshot.data ?? const <Event>[];
    if (allEvents.isEmpty) {
      return EmptyView(
        icon: Icons.event_busy_rounded,
        message: widget.openOnly
            ? 'No events are open right now.'
            : 'No events yet.',
      );
    }
    final q = _query.trim().toLowerCase();
    final events = q.isEmpty
        ? allEvents
        : allEvents
            .where(
              (e) =>
                  e.name.toLowerCase().contains(q) ||
                  (e.category?.toLowerCase().contains(q) ?? false) ||
                  (e.dayLabel?.toLowerCase().contains(q) ?? false) ||
                  (e.sessionLabel?.toLowerCase().contains(q) ?? false),
            )
            .toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;

    final Widget listBody;
    if (events.isEmpty) {
      listBody = const EmptyView(
        icon: Icons.search_off_rounded,
        message: 'No matching events.',
      );
    } else if (events.any((e) => e.category != null)) {
      final groups = groupEventsByCategory(events);
      listBody = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final group in groups) ...[
              GlassCard(
                highlighted: group.category != null,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                borderRadius: 22,
                child: ListTile(
                  key: Key('categoryHeader_${group.category ?? "other"}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: AppColors.navyBadge,
                    ),
                    child: const Icon(
                      Icons.folder_copy_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    group.category ?? 'Other events',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: Builder(
                    builder: (context) {
                      final total = group.events.length;
                      final doneCount = group.events
                          .where((e) => widget.attendedEventIds.contains(e.id))
                          .length;
                      final base =
                          '$total ${total == 1 ? "session" : "sessions"}';
                      if (widget.attendedEventIds.isEmpty) {
                        return Text(
                          base,
                          style: TextStyle(fontSize: 12, color: muted),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$base · $doneCount/$total attended',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: total == 0 ? 0 : doneCount / total,
                              minHeight: 5,
                              backgroundColor: AppColors.primary
                                  .withValues(alpha: 0.14),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppColors.success,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CategorySessionsScreen(
                        category: group.category,
                        eventsRepo: widget.events,
                        now: widget.now,
                        openOnly: widget.openOnly,
                        excludeCancelled: widget.excludeCancelled,
                        attendedEventIds: widget.attendedEventIds,
                        showMissedStatus: widget.showMissedStatus,
                        canceller: _canceller,
                        attendance: widget.attendance,
                        onSelect: widget.onSelect,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      );
    } else {
      listBody = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: events.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final event = events[index];
            return EventSessionTile(
              event: event,
              now: widget.now,
              attended: widget.attendedEventIds.contains(event.id),
              showMissedStatus: widget.showMissedStatus,
              onTap: () => widget.onSelect(context, event),
            );
          },
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            key: const Key('eventSearch'),
            controller: _search,
            decoration: const InputDecoration(
              hintText: 'Search events',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(child: listBody),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = _stream;
    final body = AmbientBackground(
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
    );

    if (!widget.showAppBar) return body;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.openOnly ? 'Open events' : 'All events'),
        actions: [
          if (!widget.openOnly && _canceller != null)
            IconButton(
              key: const Key('cancelAllEventsButton'),
              icon: const Icon(Icons.event_busy_rounded),
              tooltip: 'Cancel all events',
              onPressed: _bulkBusy
                  ? null
                  : () async {
                      final all = await widget.events.listEvents();
                      if (!mounted) return;
                      await _bulkSetCancelled(
                        all,
                        cancelled: true,
                        scopeLabel: 'all events',
                      );
                    },
            ),
          IconButton(
            key: const Key('refreshEventsButton'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _retry,
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: body,
    );
  }
}
