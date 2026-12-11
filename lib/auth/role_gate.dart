import 'package:flutter/material.dart';

import 'package:eventpass/auth/access_management.dart';
import 'package:eventpass/auth/admin_repository.dart';
import 'package:eventpass/auth/auth.dart';

class RoleGate extends StatefulWidget {
  const RoleGate({
    super.key,
    required this.user,
    required this.admins,
    required this.adminBuilder,
    required this.studentBuilder,
    this.accessManager,
    this.onSignOut,
    this.allowAdmin = true,
    this.onAdminBlocked,
  });

  final AppUser user;
  final AdminRepository admins;
  final WidgetBuilder adminBuilder;
  final WidgetBuilder studentBuilder;
  final AccessManagementRepository? accessManager;
  final Future<void> Function()? onSignOut;
  final bool allowAdmin;
  final VoidCallback? onAdminBlocked;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late Future<({bool isAdmin, bool disabled})> _check = _load();
  bool _reportedAdminBlock = false;

  Future<({bool isAdmin, bool disabled})> _load() async {
    final access = widget.accessManager;
    final disabled = access == null
        ? false
        : await access.isDisabled(widget.user.uid);
    if (disabled) {
      return (isAdmin: false, disabled: true);
    }
    final isAdmin = await widget.admins.isAdmin(widget.user.uid);
    return (isAdmin: isAdmin, disabled: false);
  }

  void _retry() {
    setState(() {
      _check = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({bool isAdmin, bool disabled})>(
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
        final result = snapshot.requireData;
        if (result.disabled) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.block_rounded, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Access suspended',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your account access has been suspended. Contact an administrator.',
                      textAlign: TextAlign.center,
                    ),
                    if (widget.onSignOut != null) ...[
                      const SizedBox(height: 16),
                      OutlinedButton(
                        key: const Key('suspendedSignOutButton'),
                        onPressed: widget.onSignOut,
                        child: const Text('Sign out'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        if (result.isAdmin && !widget.allowAdmin) {
          if (!_reportedAdminBlock) {
            _reportedAdminBlock = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              widget.onAdminBlocked?.call();
            });
          }
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.phonelink_erase_rounded, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Admin access restricted',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Administrator accounts cannot be accessed on Android or mobile devices. Please sign in from a desktop web browser.',
                      textAlign: TextAlign.center,
                    ),
                    if (widget.onSignOut != null) ...[
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('restrictedDeviceSignOutButton'),
                        onPressed: widget.onSignOut,
                        child: const Text('Sign out'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        return result.isAdmin
            ? widget.adminBuilder(context)
            : widget.studentBuilder(context);
      },
    );
  }
}
