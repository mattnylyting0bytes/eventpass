import 'package:flutter/material.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _email = TextEditingController();
  bool _sending = false;
  String? _message;
  bool _failed = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _message = null;
    });
    try {
      final status = await widget.auth.requestPasswordReset(_email.text);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _failed = status != PasswordResetStatus.sent;
        _message = status == PasswordResetStatus.sent
            ? 'If that email has an account, we sent a reset link.'
            : 'Enter a valid email address.';
      });
    } catch (e) {
      debugPrint('Password reset failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _sending = false;
        _failed = true;
        _message = 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = _message;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Reset your password',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Enter your account email and we will send a reset link.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 20),
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            key: const Key('resetEmail'),
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                          ),
                          if (message != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              message,
                              key: const Key('resetMessage'),
                              style: TextStyle(
                                color: _failed ? scheme.error : scheme.primary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          FilledButton(
                            key: const Key('resetButton'),
                            onPressed: _sending ? null : _send,
                            child: _sending
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Send reset link'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
