import 'package:flutter/material.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/geofence_map_view.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';

/// Hub for an admin to manage one event: live QR, attendance, and editing.
class AdminEventDetailsScreen extends StatelessWidget {
  const AdminEventDetailsScreen({
    super.key,
    required this.event,
    required this.now,
    required this.onShowQr,
    required this.onViewAttendance,
    required this.onEditEvent,
    this.onManageSlips,
  });

  final Event event;
  final DateTime Function() now;
  final VoidCallback onShowQr;
  final VoidCallback onViewAttendance;
  final Future<void> Function() onEditEvent;
  final VoidCallback? onManageSlips;

  String _statusLabel(DateTime current) {
    if (event.cancelled) return 'Cancelled';
    if (event.isActiveAt(current)) return 'Open now';
    if (current.isBefore(event.startsAt)) return 'Upcoming';
    return 'Ended';
  }

  Color _statusColor(DateTime current) {
    if (event.cancelled) return AppColors.error;
    if (event.isActiveAt(current)) return AppColors.success;
    if (current.isBefore(event.startsAt)) return AppColors.primary;
    return AppColors.textMuted;
  }

  @override
  Widget build(BuildContext context) {
    final current = now();
    final statusLabel = _statusLabel(current);
    final statusColor = _statusColor(current);
    final localStart = event.startsAt.toLocal();
    final localEnd = event.endsAt.toLocal();

    return Scaffold(
      appBar: AppBar(title: Text(event.name)),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  GlassCard(
                    highlighted: true,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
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
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                  ],
                                  Text(
                                    event.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.55),
                                ),
                              ),
                              child: Text(
                                statusLabel,
                                key: const Key('adminEventStatusBadge'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Geofence: ${event.radiusMeters.toInt()} m radius',
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${formatDateTime(localStart)} to ${formatDateTime(localEnd)}',
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GeofenceMapView(
                    key: const Key('adminGeofenceMap'),
                    center: event.center,
                    radiusMeters: event.radiusMeters,
                    height: 200,
                  ),
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'Manage event'),
                  const SizedBox(height: 12),
                  GlassCard(
                    padding: EdgeInsets.zero,
                    borderRadius: 18,
                    child: ListTile(
                      key: const Key('hubShowQrButton'),
                      leading: const Icon(
                        Icons.qr_code_2_rounded,
                        color: AppColors.primary,
                      ),
                      title: const Text('Show rotating QR'),
                      subtitle: const Text(
                        'Display a 10-second rotating check-in code',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: onShowQr,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (onManageSlips != null) ...[
                    GlassCard(
                      padding: EdgeInsets.zero,
                      borderRadius: 18,
                      child: ListTile(
                        key: const Key('hubCodeSlipsButton'),
                        leading: const Icon(
                          Icons.confirmation_number_outlined,
                          color: AppColors.primary,
                        ),
                        title: const Text('Single-use code slips'),
                        subtitle: const Text(
                          'Generate and copy printable attendance codes',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: onManageSlips,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  GlassCard(
                    padding: EdgeInsets.zero,
                    borderRadius: 18,
                    child: ListTile(
                      key: const Key('hubAttendanceButton'),
                      leading: const Icon(
                        Icons.fact_check_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text('View attendance'),
                      subtitle: const Text(
                        'Search check-ins and copy CSV reports',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: onViewAttendance,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GlassCard(
                    padding: EdgeInsets.zero,
                    borderRadius: 18,
                    child: ListTile(
                      key: const Key('hubEditEventButton'),
                      leading: const Icon(
                        Icons.edit_calendar_rounded,
                        color: AppColors.primary,
                      ),
                      title: const Text('Edit or cancel event'),
                      subtitle: const Text(
                        'Update venue coordinates, schedule, or status',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: onEditEvent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
