import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/geofence_map_view.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';

/// Shows an event's geofence dial, schedule, status, and check-in action.
class EventDetailsScreen extends StatefulWidget {
  const EventDetailsScreen({
    super.key,
    required this.event,
    required this.now,
    required this.onCheckIn,
    this.alreadyAttended = false,
    this.location,
  });

  final Event event;
  final DateTime Function() now;
  final VoidCallback onCheckIn;
  final bool alreadyAttended;
  final LocationProvider? location;

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  double? _distanceMeters;

  @override
  void initState() {
    super.initState();
    _loadDistance();
  }

  @override
  void didUpdateWidget(covariant EventDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location ||
        oldWidget.event.id != widget.event.id) {
      _loadDistance();
    }
  }

  Future<void> _loadDistance() async {
    final location = widget.location;
    if (location == null) return;
    try {
      final reading = await location.currentPosition();
      if (!mounted || reading.position == null) return;
      setState(() {
        _distanceMeters = distanceMeters(
          reading.position!,
          widget.event.center,
        );
      });
    } catch (_) {
      // Location unavailable; omit live distance badge.
    }
  }

  String _statusLabel(DateTime current) {
    if (widget.alreadyAttended) return 'Done attendance';
    if (widget.event.cancelled) return 'Cancelled';
    if (widget.event.isActiveAt(current)) return 'Open now';
    if (current.isBefore(widget.event.startsAt)) return 'Upcoming';
    return 'Missed attendance';
  }

  Color _statusColor(DateTime current) {
    if (widget.alreadyAttended) return AppColors.success;
    if (widget.event.cancelled) return AppColors.error;
    if (widget.event.isActiveAt(current)) return AppColors.success;
    if (current.isBefore(widget.event.startsAt)) return AppColors.primary;
    return AppColors.warning;
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final alreadyAttended = widget.alreadyAttended;
    final onCheckIn = widget.onCheckIn;
    final current = widget.now();
    final isOpen = !event.cancelled && event.isActiveAt(current);
    final statusLabel = _statusLabel(current);
    final statusColor = _statusColor(current);
    final localStart = event.startsAt.toLocal();
    final localEnd = event.endsAt.toLocal();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;

    return Scaffold(
      appBar: AppBar(title: Text(event.name)),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GlassCard(
                            highlighted: true,
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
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
                                        color:
                                            statusColor.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: statusColor.withValues(
                                            alpha: 0.45,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        key: const Key('eventStatusBadge'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                                SizedBox(
                                  width: 176,
                                  height: 176,
                                  child: CustomPaint(
                                    painter: _GeofenceDialPainter(
                                      progress: isOpen ? 0.72 : 0.25,
                                      arcColor: isOpen
                                          ? AppColors.primary
                                          : statusColor,
                                      isDark: isDark,
                                    ),
                                    child: Center(
                                      child: Container(
                                        width: 122,
                                        height: 122,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isDark
                                              ? AppColors.darkElevated
                                              : Colors.white,
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.primary
                                                  .withValues(alpha: 0.14),
                                              blurRadius: 18,
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              '${event.radiusMeters.toInt()} m',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .headlineSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Geofence',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (_distanceMeters != null) ...[
                                  _LiveDistanceBadge(
                                    distanceMeters: _distanceMeters!,
                                    radiusMeters: event.radiusMeters,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StatTile(
                                        icon: Icons.verified_outlined,
                                        label: 'Check-in',
                                        value: isOpen ? 'Active' : 'Closed',
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _StatTile(
                                        icon: Icons.schedule_rounded,
                                        label: 'Starts',
                                        value: formatTimeOnly(localStart),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _StatTile(
                                        icon: Icons.flag_outlined,
                                        label: 'Ends',
                                        value: formatTimeOnly(localEnd),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          const SectionHeader(title: 'Schedule'),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: GlassCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'From',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        formatDateTime(localStart),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: GlassCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'To',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        formatDateTime(localEnd),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          const SectionHeader(title: 'Venue geofence'),
                          const SizedBox(height: 10),
                          GeofenceMapView(
                            key: const Key('eventGeofenceMap'),
                            center: event.center,
                            radiusMeters: event.radiusMeters,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: alreadyAttended
                        ? const StatusBanner(
                            key: Key('doneAttendanceBanner'),
                            message: 'Done attendance',
                            isError: false,
                            isSuccess: true,
                            icon: Icons.check_circle_rounded,
                          )
                        : event.cancelled
                            ? const StatusBanner(
                                message: 'This event was cancelled.',
                                isError: true,
                              )
                            : isOpen
                                ? FilledButton.icon(
                                    key: const Key('checkInCtaButton'),
                                    onPressed: onCheckIn,
                                    icon: const Icon(
                                        Icons.qr_code_scanner_rounded),
                                    label: const Text('Scan QR to check in'),
                                  )
                                : StatusBanner(
                                    message:
                                        'Check-in is not open ($statusLabel).',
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

class _GeofenceDialPainter extends CustomPainter {
  const _GeofenceDialPainter({
    required this.progress,
    required this.arcColor,
    required this.isDark,
  });

  final double progress;
  final Color arcColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;

    final trackPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    const startAngle = -math.pi * 0.75;
    final sweepAngle = math.pi * 1.5 * progress;

    final arcPaint = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      arcPaint,
    );

    final endAngle = startAngle + sweepAngle;
    final knobCenter = Offset(
      center.dx + radius * math.cos(endAngle),
      center.dy + radius * math.sin(endAngle),
    );
    canvas.drawCircle(knobCenter, 7, Paint()..color = Colors.white);
    canvas.drawCircle(
      knobCenter,
      7,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_GeofenceDialPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.arcColor != arcColor ||
      oldDelegate.isDark != isDark;
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.9),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: isDark ? AppColors.textMuted : AppColors.slateMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _LiveDistanceBadge extends StatelessWidget {
  const _LiveDistanceBadge({
    required this.distanceMeters,
    required this.radiusMeters,
  });

  final double distanceMeters;
  final double radiusMeters;

  @override
  Widget build(BuildContext context) {
    final inside = distanceMeters <= radiusMeters;
    final color = inside ? AppColors.success : AppColors.warning;
    final label = inside
        ? 'Inside geofence · ${distanceMeters.round()} m away'
        : '${(distanceMeters - radiusMeters).round()} m outside area';

    return Container(
      key: const Key('liveDistanceBadge'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            inside ? Icons.my_location_rounded : Icons.location_off_outlined,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
