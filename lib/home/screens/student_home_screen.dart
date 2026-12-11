import 'dart:async';

import 'package:flutter/material.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/attendance/history.dart';
import 'package:eventpass/attendance/screens/history_screen.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/profile_photo.dart';
import 'package:eventpass/auth/screens/profile_screen.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/notifications.dart';
import 'package:eventpass/core/screens/notifications_screen.dart';
import 'package:eventpass/core/security_incident.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/rounded_nav_bar.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';

enum _EventFilter { open, upcoming, all }

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({
    super.key,
    required this.user,
    required this.onSignOut,
    required this.checkInBuilder,
    required this.historyBuilder,
    this.events,
    this.attendance,
    this.auth,
    this.incidents,
    this.profilePhotos,
    this.onToggleTheme,
    this.now = DateTime.now,
    this.onSelectEvent,
  });

  final AppUser user;
  final Future<void> Function() onSignOut;
  final WidgetBuilder checkInBuilder;
  final WidgetBuilder historyBuilder;
  final EventRepository? events;
  final AttendanceRepository? attendance;
  final AuthService? auth;
  final IncidentRepository? incidents;
  final ProfilePhotoRepository? profilePhotos;
  final VoidCallback? onToggleTheme;
  final DateTime Function() now;
  final FutureOr<void> Function(BuildContext context, Event event)?
      onSelectEvent;

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  int _tab = 0;
  _EventFilter _filter = _EventFilter.open;
  List<Event> _allEvents = const [];
  List<HistoryEntry> _history = const [];
  final Set<String> _seenNotificationIds = <String>{};
  bool _loadingData = false;
  StreamSubscription<List<Event>>? _eventsSub;

  Set<String> get _attendedEventIds => _history.map((e) => e.eventId).toSet();

  @override
  void initState() {
    super.initState();
    _subscribeEvents();
    _loadSummary();
  }

  @override
  void dispose() {
    _eventsSub?.cancel();
    super.dispose();
  }

  void _subscribeEvents() {
    final repo = widget.events;
    if (repo is EventStreamRepository) {
      _eventsSub = (repo as EventStreamRepository).watchEvents().listen(
        (events) {
          if (!mounted) return;
          setState(() => _allEvents = sortedByStart(events));
        },
        onError: (Object e) {
          debugPrint('Watching student events failed: ${e.runtimeType}');
        },
      );
    }
  }

  Future<void> _loadSummary() async {
    final eventsRepo = widget.events;
    final attendanceRepo = widget.attendance;
    if (eventsRepo == null && attendanceRepo == null) return;
    setState(() => _loadingData = true);
    try {
      final events = eventsRepo != null
          ? await eventsRepo.listEvents()
          : const <Event>[];
      final records = attendanceRepo != null
          ? await attendanceRepo.listForStudent(widget.user.uid)
          : const [];
      if (!mounted) return;
      setState(() {
        _allEvents = sortedByStart(events);
        _history = attendanceRepo != null
            ? buildHistory(attendance: records.cast(), events: events)
            : const [];
        _loadingData = false;
      });
    } catch (e) {
      debugPrint('Loading student summary failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() => _loadingData = false);
    }
  }

  Future<void> _signOut() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onSignOut();
    } catch (e) {
      debugPrint('Sign-out failed: ${e.runtimeType}');
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    }
  }

  List<Event> _filteredEvents() {
    final current = widget.now();
    return switch (_filter) {
      _EventFilter.open => openEvents(_allEvents, current),
      _EventFilter.upcoming => sortedByStart(
          _allEvents.where((e) => !e.cancelled && current.isBefore(e.startsAt)),
        ),
      _EventFilter.all =>
        sortedByStart(_allEvents.where((e) => !e.cancelled)),
    };
  }

  Widget _buildHomeTab() {
    final initial =
        widget.user.email.isEmpty ? '?' : widget.user.email[0].toUpperCase();
    final filtered = _filteredEvents();
    final openCount = openEvents(_allEvents, widget.now()).length;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;

    return AmbientBackground(
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadSummary,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.navyBadge,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Welcome, ${widget.user.email}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          openCount == 1
                              ? '1 event open now'
                              : '$openCount events open now',
                          style: TextStyle(
                            fontSize: 12,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.events != null)
                    Builder(
                      builder: (context) {
                        final notifications = buildStudentNotifications(
                          _allEvents,
                          _attendedEventIds,
                          widget.now(),
                        );
                        final unreadCount = notifications
                            .where((n) => !_seenNotificationIds.contains(n.id))
                            .length;
                        return IconButton(
                          key: const Key('notificationsButton'),
                          tooltip: 'Notifications',
                          onPressed: () {
                            setState(() {
                              _seenNotificationIds.addAll(
                                notifications.map((n) => n.id),
                              );
                            });
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    NotificationsScreen(items: notifications),
                              ),
                            );
                          },
                          icon: Badge.count(
                            count: unreadCount,
                            isLabelVisible: unreadCount > 0,
                            child: const Icon(Icons.notifications_outlined),
                          ),
                        );
                      },
                    ),
                  if (widget.onToggleTheme != null)
                    IconButton(
                      key: const Key('themeToggleButton'),
                      tooltip: Theme.of(context).brightness == Brightness.dark
                          ? 'Switch to light mode'
                          : 'Switch to dark mode',
                      onPressed: widget.onToggleTheme,
                      icon: Icon(
                        Theme.of(context).brightness == Brightness.dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                      ),
                    ),
                  IconButton(
                    key: const Key('signOutButton'),
                    tooltip: 'Sign out',
                    onPressed: _signOut,
                    icon: const Icon(Icons.logout_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              GlassCard(
                highlighted: true,
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Events attended',
                            style: TextStyle(
                              fontSize: 13,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_history.length}',
                            style: Theme.of(context)
                                .textTheme
                                .headlineLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('openHistoryButton'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: widget.historyBuilder),
                      ),
                      child: const Text('My history'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                key: const Key('openCheckInButton'),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: widget.checkInBuilder),
                  );
                  _loadSummary();
                },
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Go to check-in'),
              ),
              if (widget.events != null) ...[
                Builder(builder: (context) {
                  final pendingOpen = openEvents(_allEvents, widget.now())
                      .where((e) => !_attendedEventIds.contains(e.id))
                      .toList();
                  if (pendingOpen.isEmpty || widget.onSelectEvent == null) {
                    return const SizedBox.shrink();
                  }
                  final nextEvent = pendingOpen.first;
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: GlassCard(
                      highlighted: true,
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: AppColors.success.withValues(alpha: 0.16),
                            ),
                            child: const Icon(
                              Icons.bolt_rounded,
                              color: AppColors.success,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Open now',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.success,
                                  ),
                                ),
                                Text(
                                  nextEvent.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            key: const Key('quickCheckInCta'),
                            onPressed: () async {
                              await widget.onSelectEvent!(context, nextEvent);
                              _loadSummary();
                            },
                            child: const Text('Check in'),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 24),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterPill(
                        label: 'Open now',
                        selected: _filter == _EventFilter.open,
                        onTap: () => setState(() => _filter = _EventFilter.open),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'Upcoming',
                        selected: _filter == _EventFilter.upcoming,
                        onTap: () =>
                            setState(() => _filter = _EventFilter.upcoming),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'All',
                        selected: _filter == _EventFilter.all,
                        onTap: () => setState(() => _filter = _EventFilter.all),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SectionHeader(title: 'Events'),
                const SizedBox(height: 10),
                if (_loadingData)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filtered.isEmpty)
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _filter == _EventFilter.open
                          ? 'No events are open right now.'
                          : 'No events in this list.',
                      style: TextStyle(color: muted),
                    ),
                  )
                else
                  for (var i = 0; i < filtered.take(4).length; i++) ...[
                    Builder(
                      builder: (context) {
                        final event = filtered[i];
                        final current = widget.now();
                        final isFirst = i == 0;
                        final isDone = _attendedEventIds.contains(event.id);
                        final isOpen =
                            !event.cancelled && event.isActiveAt(current);
                        final isUpcoming =
                            !event.cancelled &&
                            current.isBefore(event.startsAt);
                        final isMissed =
                            !event.cancelled &&
                            !isDone &&
                            !isOpen &&
                            !isUpcoming;
                        return GlassCard(
                          highlighted: isFirst,
                          padding: const EdgeInsets.all(16),
                          onTap: widget.onSelectEvent == null
                              ? null
                              : () async {
                                  await widget.onSelectEvent!(context, event);
                                  _loadSummary();
                                },
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: isDone
                                      ? AppColors.success.withValues(alpha: 0.16)
                                      : isMissed
                                          ? AppColors.warning
                                              .withValues(alpha: 0.16)
                                          : isFirst
                                              ? AppColors.navyBadge
                                              : AppColors.primary
                                                  .withValues(alpha: 0.14),
                                ),
                                child: Icon(
                                  isDone
                                      ? Icons.check_circle_rounded
                                      : isMissed
                                          ? Icons.event_busy_rounded
                                          : Icons.event_available_rounded,
                                  color: isDone
                                      ? AppColors.success
                                      : isMissed
                                          ? AppColors.warning
                                          : isFirst
                                              ? Colors.white
                                              : AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (event.category != null ||
                                        event.sessionSummary != null) ...[
                                      Text(
                                        [
                                          if (event.category != null)
                                            event.category!,
                                          if (event.sessionSummary != null)
                                            event.sessionSummary!,
                                        ].join(' · '),
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                    ],
                                    Text(
                                      event.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    if (isDone)
                                      Text(
                                        'Done attendance',
                                        key: Key(
                                          'doneAttendanceBadge_${event.id}',
                                        ),
                                        style: const TextStyle(
                                          color: AppColors.success,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      )
                                    else if (isMissed)
                                      Text(
                                        'Missed attendance',
                                        key: Key(
                                          'missedAttendanceBadge_${event.id}',
                                        ),
                                        style: const TextStyle(
                                          color: AppColors.warning,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      )
                                    else
                                      Text(
                                        '${isOpen ? "Open now" : "Upcoming"} · ${formatTimeOnly(event.startsAt.toLocal())} · ${event.radiusMeters.toInt()} m',
                                        style: TextStyle(
                                          color: isOpen
                                              ? AppColors.primary
                                              : muted,
                                          fontSize: 12,
                                          fontWeight: isOpen
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventsRepo = widget.events;
    final attendanceRepo = widget.attendance;

    final body = switch (_tab) {
      0 => _buildHomeTab(),
      1 => eventsRepo != null
          ? EventListScreen(
              events: eventsRepo,
              now: widget.now,
              openOnly: false,
              excludeCancelled: true,
              attendedEventIds: _attendedEventIds,
              showAppBar: false,
              showMissedStatus: true,
              onSelect: (ctx, event) async {
                if (widget.onSelectEvent != null) {
                  await widget.onSelectEvent!(ctx, event);
                } else {
                  await Navigator.of(ctx).push(
                    MaterialPageRoute<void>(builder: widget.checkInBuilder),
                  );
                }
                _loadSummary();
              },
            )
          : widget.checkInBuilder(context),
      2 => (attendanceRepo != null && eventsRepo != null)
          ? HistoryScreen(
              studentId: widget.user.uid,
              attendance: attendanceRepo,
              events: eventsRepo,
              showAppBar: false,
            )
          : widget.historyBuilder(context),
      _ => ProfileScreen(
          user: widget.user,
          roleLabel: 'Student',
          auth: widget.auth,
          incidents: widget.incidents,
          profilePhotos: widget.profilePhotos,
          onToggleTheme: widget.onToggleTheme,
          onSignOut: widget.onSignOut,
          showAppBar: false,
        ),
    };

    return Scaffold(
      extendBody: true,
      body: body,
      bottomNavigationBar: RoundedNavBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) {
          setState(() => _tab = index);
          if (index == 0) _loadSummary();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event_rounded),
            label: 'Events',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primary,
      backgroundColor: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : Colors.white.withValues(alpha: 0.68),
      labelStyle: TextStyle(
        color: selected
            ? Colors.white
            : (isDark ? AppColors.textMuted : AppColors.slateMuted),
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected
            ? AppColors.primary
            : (isDark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.white.withValues(alpha: 0.9)),
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
    );
  }
}
