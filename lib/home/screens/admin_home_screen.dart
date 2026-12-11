import 'package:flutter/material.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/profile_photo.dart';
import 'package:eventpass/auth/screens/profile_screen.dart';
import 'package:eventpass/core/notifications.dart';
import 'package:eventpass/core/screens/notifications_screen.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/rounded_nav_bar.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({
    super.key,
    required this.user,
    required this.onSignOut,
    required this.qrBuilder,
    required this.createEventBuilder,
    required this.editEventBuilder,
    required this.attendanceBuilder,
    this.events,
    this.auth,
    this.profilePhotos,
    this.onToggleTheme,
    this.onSelectEvent,
    this.auditLogBuilder,
    this.incidentsBuilder,
    this.backupBuilder,
    this.accessManagementBuilder,
    this.now = DateTime.now,
  });

  final AppUser user;
  final Future<void> Function() onSignOut;
  final WidgetBuilder qrBuilder;
  final WidgetBuilder createEventBuilder;
  final WidgetBuilder editEventBuilder;
  final WidgetBuilder attendanceBuilder;
  final EventRepository? events;
  final AuthService? auth;
  final ProfilePhotoRepository? profilePhotos;
  final VoidCallback? onToggleTheme;
  final Future<void> Function(BuildContext context, Event event)? onSelectEvent;
  final WidgetBuilder? auditLogBuilder;
  final WidgetBuilder? incidentsBuilder;
  final WidgetBuilder? backupBuilder;
  final WidgetBuilder? accessManagementBuilder;
  final DateTime Function() now;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _tab = 0;
  List<Event> _allEvents = const [];
  final Set<String> _seenNotificationIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final repo = widget.events;
    if (repo == null) return;
    try {
      final list = await repo.listEvents();
      if (!mounted) return;
      setState(() => _allEvents = list);
    } catch (e) {
      debugPrint('Loading admin stats failed: ${e.runtimeType}');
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

  Widget _buildDashboard(BuildContext context) {
    final current = widget.now();
    final openCount = openEvents(_allEvents, current).length;
    final cancelledCount = _allEvents.where((e) => e.cancelled).length;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;

    return AmbientBackground(
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.navyBadge,
                      child: Icon(
                        Icons.admin_panel_settings_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Admin: ${widget.user.email}',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'EventPass Control Center',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ],
                      ),
                    ),
                    if (widget.events != null) ...[
                      Builder(
                        builder: (context) {
                          final notifications = buildAdminNotifications(
                            _allEvents,
                            current,
                          );
                          final hasUnread = notifications.any(
                            (n) => !_seenNotificationIds.contains(n.id),
                          );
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
                            icon: Badge(
                              isLabelVisible: hasUnread,
                              child: const Icon(Icons.notifications_outlined),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                    ],
                    if (widget.onToggleTheme != null) ...[
                      IconButton(
                        key: const Key('themeToggleButton'),
                        tooltip:
                            isDark ? 'Switch to light mode' : 'Switch to dark mode',
                        onPressed: widget.onToggleTheme,
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    OutlinedButton(
                      key: const Key('adminSignOutButton'),
                      onPressed: _signOut,
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
                if (widget.events != null) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: GlassCard(
                          highlighted: true,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_allEvents.length}',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Open now',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$openCount',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.success,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cancelled',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$cancelledCount',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.error,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                const SectionHeader(title: 'Actions'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ActionTile(
                        buttonKey: const Key('showQrButton'),
                        icon: Icons.qr_code_2_rounded,
                        title: 'Show event QR',
                        subtitle: '10s rotating code',
                        highlighted: true,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: widget.qrBuilder),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionTile(
                        buttonKey: const Key('createEventButton'),
                        icon: Icons.add_circle_outline_rounded,
                        title: 'Create event',
                        subtitle: 'Venue & schedule',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: widget.createEventBuilder,
                            ),
                          );
                          _loadStats();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ActionTile(
                        buttonKey: const Key('editEventButton'),
                        icon: Icons.edit_calendar_rounded,
                        title: 'Edit event',
                        subtitle: 'Update or cancel',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: widget.editEventBuilder,
                            ),
                          );
                          _loadStats();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionTile(
                        buttonKey: const Key('viewAttendanceButton'),
                        icon: Icons.fact_check_outlined,
                        title: 'View attendance',
                        subtitle: 'Search & CSV',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: widget.attendanceBuilder,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.auditLogBuilder != null ||
                    widget.incidentsBuilder != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (widget.auditLogBuilder != null)
                        Expanded(
                          child: _ActionTile(
                            buttonKey: const Key('auditLogsButton'),
                            icon: Icons.manage_search_rounded,
                            title: 'Audit logs',
                            subtitle: 'Activity & security',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: widget.auditLogBuilder!,
                              ),
                            ),
                          ),
                        ),
                      if (widget.auditLogBuilder != null &&
                          widget.incidentsBuilder != null)
                        const SizedBox(width: 12),
                      if (widget.incidentsBuilder != null)
                        Expanded(
                          child: _ActionTile(
                            buttonKey: const Key('incidentsButton'),
                            icon: Icons.report_problem_outlined,
                            title: 'Incidents',
                            subtitle: 'Security reports',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: widget.incidentsBuilder!,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (widget.backupBuilder != null ||
                    widget.accessManagementBuilder != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (widget.backupBuilder != null)
                        Expanded(
                          child: _ActionTile(
                            buttonKey: const Key('backupRestoreButton'),
                            icon: Icons.backup_outlined,
                            title: 'Backup & restore',
                            subtitle: 'Export JSON or restore',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: widget.backupBuilder!,
                              ),
                            ),
                          ),
                        ),
                      if (widget.backupBuilder != null &&
                          widget.accessManagementBuilder != null)
                        const SizedBox(width: 12),
                      if (widget.accessManagementBuilder != null)
                        Expanded(
                          child: _ActionTile(
                            buttonKey: const Key('accessManagementButton'),
                            icon: Icons.manage_accounts_outlined,
                            title: 'User access',
                            subtitle: 'Roles & suspension',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: widget.accessManagementBuilder!,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventsRepo = widget.events;
    final body = switch (_tab) {
      0 => _buildDashboard(context),
      1 => eventsRepo != null
          ? EventListScreen(
              events: eventsRepo,
              now: widget.now,
              openOnly: false,
              showAppBar: false,
              onSelect: (ctx, event) async {
                final handler = widget.onSelectEvent;
                if (handler != null) {
                  await handler(ctx, event);
                  _loadStats();
                }
              },
            )
          : widget.editEventBuilder(context),
      _ => ProfileScreen(
          user: widget.user,
          roleLabel: 'Admin',
          auth: widget.auth,
          profilePhotos: widget.profilePhotos,
          onToggleTheme: widget.onToggleTheme,
          onSignOut: widget.onSignOut,
          showAppBar: false,
        ),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  labelType: NavigationRailLabelType.all,
                  backgroundColor: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.darkElevated
                      : Colors.white.withValues(alpha: 0.9),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: Text('Dashboard'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.event_note_outlined),
                      selectedIcon: Icon(Icons.event_note_rounded),
                      label: Text('Events'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: Text('Profile'),
                    ),
                  ],
                ),
                Expanded(child: body),
              ],
            ),
          );
        }
        return Scaffold(
          extendBody: true,
          body: body,
          bottomNavigationBar: RoundedNavBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.event_note_outlined),
                selectedIcon: Icon(Icons.event_note_rounded),
                label: 'Events',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.buttonKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;
    return GlassCard(
      key: buttonKey,
      highlighted: highlighted,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: highlighted
                  ? AppColors.navyBadge
                  : AppColors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: highlighted ? Colors.white : AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ],
      ),
    );
  }
}
