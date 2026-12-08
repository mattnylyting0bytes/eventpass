import 'package:flutter/material.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';

/// Displays the signed-in user's account info, password reset, and sign-out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.roleLabel,
    required this.onSignOut,
    this.auth,
    this.onToggleTheme,
    this.showAppBar = true,
  });

  final AppUser user;
  final String roleLabel;
  final Future<void> Function() onSignOut;
  final AuthService? auth;
  final VoidCallback? onToggleTheme;
  final bool showAppBar;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _sendingReset = false;
  bool _signingOut = false;

  Future<void> _sendPasswordReset() async {
    final auth = widget.auth;
    if (auth == null || _sendingReset) return;
    setState(() => _sendingReset = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await auth.requestPasswordReset(widget.user.email);
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Password reset email sent if an account exists.'),
        ),
      );
    } catch (e) {
      debugPrint('Profile password reset failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not send reset email. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _sendingReset = false);
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onSignOut();
    } catch (e) {
      debugPrint('Sign-out failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.user.email.isEmpty
        ? '?'
        : widget.user.email[0].toUpperCase();
    final content = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              GlassCard(
                highlighted: true,
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      widget.user.email,
                      key: const Key('profileEmail'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        widget.roleLabel,
                        key: const Key('profileRole'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (widget.onToggleTheme != null) ...[
                GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: SwitchListTile(
                    key: const Key('profileThemeToggle'),
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Theme.of(context).brightness == Brightness.dark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Dark mode'),
                    value: Theme.of(context).brightness == Brightness.dark,
                    onChanged: (_) => widget.onToggleTheme?.call(),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (widget.auth != null) ...[
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.lock_reset_rounded,
                      color: AppColors.primary,
                    ),
                    title: const Text('Reset password'),
                    subtitle: const Text('Send a password reset link to your email'),
                    trailing: _sendingReset
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: _sendingReset ? null : _sendPasswordReset,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              OutlinedButton.icon(
                key: const Key('profileSignOutButton'),
                onPressed: _signingOut ? null : _signOut,
                icon: const Icon(Icons.logout_rounded),
                label: Text(_signingOut ? 'Signing out...' : 'Sign out'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!widget.showAppBar) {
      return AmbientBackground(child: content);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(child: content),
    );
  }
}
