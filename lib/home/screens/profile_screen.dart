import 'package:flutter/material.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';

/// Account overview with password reset and sign-out actions.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.roleLabel,
    required this.onSignOut,
    this.auth,
  });

  final AppUser user;
  final String roleLabel;
  final Future<void> Function() onSignOut;
  final AuthService? auth;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _sendingReset = false;

  Future<void> _sendReset() async {
    final auth = widget.auth;
    if (auth == null || _sendingReset) return;
    setState(() => _sendingReset = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await auth.requestPasswordReset(widget.user.email);
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Password reset link sent to your email.')),
      );
    } catch (e) {
      debugPrint('Profile password reset failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not send reset email.')),
      );
    } finally {
      if (mounted) setState(() => _sendingReset = false);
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

  @override
  Widget build(BuildContext context) {
    final email = widget.user.email;
    final initial = email.isNotEmpty ? email[0].toUpperCase() : '?';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: AmbientBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              highlighted: true,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          email,
                          style: Theme.of(context).textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            widget.roleLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (widget.auth != null) ...[
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Security',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Send a password reset link to $email.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      key: const Key('profileResetPasswordButton'),
                      onPressed: _sendingReset ? null : _sendReset,
                      child: Text(
                        _sendingReset ? 'Sending...' : 'Send password reset email',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            OutlinedButton(
              key: const Key('profileSignOutButton'),
              onPressed: _signOut,
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
