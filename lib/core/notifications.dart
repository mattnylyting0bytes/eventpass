import 'package:flutter/material.dart';
import 'package:eventpass/events/event.dart';

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.icon,
    this.isAlert = false,
  });

  final String id;
  final String title;
  final String message;
  final IconData icon;
  final bool isAlert;
}

List<AppNotificationItem> buildStudentNotifications(
  List<Event> events,
  Set<String> attendedEventIds,
  DateTime now,
) {
  final items = <AppNotificationItem>[];
  final soonCutoff = now.add(const Duration(hours: 24));

  for (final event in sortedByStart(events)) {
    if (event.cancelled && !event.endsAt.isBefore(now)) {
      items.add(
        AppNotificationItem(
          id: 'cancelled_${event.id}',
          title: 'Event cancelled',
          message: '${event.name} was cancelled.',
          icon: Icons.cancel_outlined,
          isAlert: true,
        ),
      );
      continue;
    }
    if (!event.cancelled &&
        event.isActiveAt(now) &&
        !attendedEventIds.contains(event.id)) {
      items.add(
        AppNotificationItem(
          id: 'open_${event.id}',
          title: 'Open for check-in',
          message: '${event.name} is open now. Tap Check in when at the venue.',
          icon: Icons.qr_code_scanner_rounded,
        ),
      );
      continue;
    }
    if (!event.cancelled &&
        now.isBefore(event.startsAt) &&
        !event.startsAt.isAfter(soonCutoff)) {
      items.add(
        AppNotificationItem(
          id: 'upcoming_${event.id}',
          title: 'Upcoming event',
          message: '${event.name} starts within 24 hours.',
          icon: Icons.schedule_rounded,
        ),
      );
    }
  }
  return items;
}

List<AppNotificationItem> buildAdminNotifications(
  List<Event> events,
  DateTime now,
) {
  final items = <AppNotificationItem>[];
  for (final event in sortedByStart(events)) {
    if (!event.cancelled && event.isActiveAt(now)) {
      items.add(
        AppNotificationItem(
          id: 'admin_open_${event.id}',
          title: 'Active event',
          message: '${event.name} is currently open for attendance.',
          icon: Icons.qr_code_2_rounded,
        ),
      );
    } else if (event.cancelled && !event.endsAt.isBefore(now)) {
      items.add(
        AppNotificationItem(
          id: 'admin_cancelled_${event.id}',
          title: 'Cancelled event',
          message: '${event.name} is marked cancelled.',
          icon: Icons.cancel_outlined,
          isAlert: true,
        ),
      );
    }
  }
  return items;
}
