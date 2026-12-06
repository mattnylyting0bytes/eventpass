import 'package:flutter/material.dart';
import 'auth.dart';

class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({
    super.key,
    required this.user,
    required this.onSignOut,
    required this.checkInBuilder,
    required this.historyBuilder,
  });

  final AppUser user;
  final Future<void> Function() onSignOut;
  final WidgetBuilder checkInBuilder;
  final WidgetBuilder historyBuilder;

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
      appBar: AppBar(title: const Text('Home')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Welcome, ${user.email}'),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('openCheckInButton'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: checkInBuilder),
              ),
              child: const Text('Go to check-in'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('openHistoryButton'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: historyBuilder),
              ),
              child: const Text('My history'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('signOutButton'),
              onPressed: () => _signOut(context),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}