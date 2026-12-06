import 'package:flutter/material.dart';
import 'auth.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({
    super.key,
    required this.user,
    required this.onSignOut,
    required this.qrBuilder,
    required this.createEventBuilder,
    required this.editEventBuilder,
    required this.attendanceBuilder,
  });

  final AppUser user;
  final Future<void> Function() onSignOut;
  final WidgetBuilder qrBuilder;
  final WidgetBuilder createEventBuilder;
  final WidgetBuilder editEventBuilder;
  final WidgetBuilder attendanceBuilder;

  Future<void> _signOut(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await onSignOut();
    } catch (e) {
      debugPrint('Sign-out failed: ${e.runtimeType}');
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admin')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Admin: ${user.email}'),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('showQrButton'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: qrBuilder),
              ),
              child: const Text('Show event QR'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('createEventButton'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: createEventBuilder),
              ),
              child: const Text('Create event'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('editEventButton'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: editEventBuilder),
              ),
              child: const Text('Edit event'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('viewAttendanceButton'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: attendanceBuilder),
              ),
              child: const Text('View attendance'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('adminSignOutButton'),
              onPressed: () => _signOut(context),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}