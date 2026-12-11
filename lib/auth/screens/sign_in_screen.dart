import 'package:flutter/material.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/forgot_password_screen.dart';
import 'package:eventpass/auth/screens/sign_up_screen.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/terms_dialog.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.auth,
    required this.onSignedIn,
    this.onToggleTheme,
  });

  final AuthService auth;
  final void Function(AppUser user) onSignedIn;
  final VoidCallback? onToggleTheme;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _openSignUp() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SignUpScreen(
          auth: widget.auth,
          onSignedIn: widget.onSignedIn,
        ),
      ),
    );
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ForgotPasswordScreen(auth: widget.auth),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.auth.signIn(
        email: _email.text,
        password: _password.text,
      );
      if (!mounted) return;

      final user = result.user;
      if (result.status == SignInStatus.success && user != null) {
        setState(() => _loading = false);
        widget.onSignedIn(user);
        return;
      }
      setState(() {
        _loading = false;
        _error = result.status == SignInStatus.invalidInput
            ? 'Enter a valid email and a password.'
            : 'Wrong email or password.';
      });
    } catch (e) {
      debugPrint('Sign-in failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorText = _error;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final toggleTheme = widget.onToggleTheme;
    return Scaffold(
      body: AmbientBackground(
        child: SafeArea(
          child: Stack(
            children: [
              if (toggleTheme != null)
                Positioned(
                  top: 8,
                  right: 12,
                  child: IconButton(
                    key: const Key('themeToggleButton'),
                    tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
                    onPressed: toggleTheme,
                    icon: Icon(
                      isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                  ),
                ),
              Center(
                child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.28),
                              blurRadius: 24,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.asset(
                            'images/eventpass_logo.png',
                            key: const Key('appLogoImage'),
                            width: 76,
                            height: 76,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 36,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'EventPass',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Check in to university events with QR and location.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 28),
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            key: const Key('email'),
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('password'),
                            controller: _password,
                            obscureText: _obscurePassword,
                            enableSuggestions: false,
                            autocorrect: false,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                key: const Key('togglePasswordVisibility'),
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                          if (errorText != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              errorText,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            key: const Key('signInButton'),
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Sign in'),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            key: const Key('forgotPasswordLink'),
                            onPressed: _loading ? null : _openForgotPassword,
                            child: const Text('Forgot password?'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      key: const Key('signUpLink'),
                      onPressed: _loading ? null : _openSignUp,
                      child: const Text('Create account'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('signInTermsButton'),
                      onPressed: () => showTermsAndConditionsDialog(context),
                      child: const Text('Terms & Conditions'),
                    ),
                  ],
                ),
              ),
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }
}
