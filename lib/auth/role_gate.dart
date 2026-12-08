import 'package:flutter/material.dart';

import 'package:eventpass/auth/admin_repository.dart';
import 'package:eventpass/auth/auth.dart';

class RoleGate extends StatefulWidget {
  const RoleGate({
    super.key,
    required this.user,
    required this.admins,
    required this.adminBuilder,
    required this.studentBuilder,
  });

  final AppUser user;
  final AdminRepository admins;
  final WidgetBuilder adminBuilder;
  final WidgetBuilder studentBuilder;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late Future<bool> _check = widget.admins.isAdmin(widget.user.uid);

  void _retry() {
    setState(() {
      _check = widget.admins.isAdmin(widget.user.uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _check,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Admin check failed: ${snapshot.error.runtimeType}');
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not check your account.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('retryButton'),
                    onPressed: _retry,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.requireData
            ? widget.adminBuilder(context)
            : widget.studentBuilder(context);
      },
    );
  }
}
