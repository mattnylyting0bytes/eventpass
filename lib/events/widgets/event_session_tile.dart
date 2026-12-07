import 'package:flutter/material.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/events/event.dart';

/// Renders a single event or session row with attendance and status styling.
class EventSessionTile extends StatelessWidget {
  const EventSessionTile({
    super.key,
    required this.event,
    required this.now,
    required this.onTap,
    this.attended = false,
    this.showMissedStatus = false,
  });

  final Event event;
  final DateTime Function() now;
  final VoidCallback onTap;
  final bool attended;
  final bool showMissedStatus;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;
    final current = now();
    final isOpen = !event.cancelled && event.isActiveAt(current);
    final isUpcoming = !event.cancelled && current.isBefore(event.startsAt);
    final isMissed =
        showMissedStatus && !event.cancelled && !attended && !isOpen && !isUpcoming;

    final timeRange =
        '${formatTimeOnly(event.startsAt.toLocal())} - ${formatTimeOnly(event.endsAt.toLocal())}';
    final session = event.sessionSummary;
    final meta = session != null
        ? '$session · $timeRange · ${event.radiusMeters.toInt()} m'
        : '$timeRange · ${event.radiusMeters.toInt()} m';

    final iconColor = event.cancelled
        ? AppColors.error
        : attended
        ? AppColors.success
        : isMissed
        ? AppColors.warning
        : AppColors.primary;

    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 18,
      child: ListTile(
        key: Key('event_${event.id}'),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: iconColor.withValues(alpha: 0.2),
          ),
          child: Icon(
            event.cancelled
                ? Icons.cancel_outlined
                : attended
                ? Icons.check_circle_rounded
                : isMissed
                ? Icons.event_busy_rounded
                : Icons.event_available_rounded,
            color: iconColor,
            size: 20,
          ),
        ),
        title: Text(event.name),
        subtitle: event.cancelled
            ? Text(
                'Cancelled',
                key: Key('cancelledLabel_${event.id}'),
                style: const TextStyle(color: AppColors.error),
              )
            : attended
            ? Text(
                session != null
                    ? 'Done attendance · $session'
                    : 'Done attendance',
                key: Key('doneAttendanceBadge_${event.id}'),
                style: const TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              )
            : isMissed
            ? Text(
                session != null
                    ? 'Missed attendance · $session'
                    : 'Missed attendance',
                key: Key('missedAttendanceBadge_${event.id}'),
                style: const TextStyle(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w600,
                ),
              )
            : showMissedStatus && isOpen
            ? Text(
                'Open now · $meta',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              )
            : showMissedStatus && isUpcoming
            ? Text(
                'Upcoming · $meta',
                style: TextStyle(color: muted, fontSize: 12),
              )
            : Text(meta, style: TextStyle(color: muted, fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
