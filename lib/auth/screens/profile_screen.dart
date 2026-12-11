import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/material.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/profile_photo.dart';
import 'package:eventpass/auth/web_camera.dart';
import 'package:eventpass/core/security_incident.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/terms_dialog.dart';

/// Displays the signed-in user's account info, password reset, and sign-out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.roleLabel,
    required this.onSignOut,
    this.auth,
    this.incidents,
    this.profilePhotos,
    this.pickPhoto,
    this.onToggleTheme,
    this.showAppBar = true,
    this.now = DateTime.now,
  });

  final AppUser user;
  final String roleLabel;
  final Future<void> Function() onSignOut;
  final AuthService? auth;
  final IncidentRepository? incidents;
  final ProfilePhotoRepository? profilePhotos;
  final ProfilePhotoPicker? pickPhoto;
  final VoidCallback? onToggleTheme;
  final bool showAppBar;
  final DateTime Function() now;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _sendingReset = false;
  bool _signingOut = false;
  bool _updatingPhoto = false;
  Uint8List? _photoBytes;

  @override
  void initState() {
    super.initState();
    _loadPhoto();
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid ||
        oldWidget.profilePhotos != widget.profilePhotos) {
      _loadPhoto();
    }
  }

  Future<void> _loadPhoto() async {
    final repo = widget.profilePhotos;
    if (repo == null) return;
    try {
      final bytes = await repo.loadPhoto(widget.user.uid);
      if (!mounted) return;
      setState(() => _photoBytes = bytes);
    } catch (e) {
      debugPrint('Loading profile photo failed: ${e.runtimeType}');
    }
  }

  Future<void> _openPhotoOptions() async {
    if (_updatingPhoto) return;
    final hasPhoto = _photoBytes != null;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('takeProfilePhotoOption'),
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(sheetContext).pop('camera'),
            ),
            ListTile(
              key: const Key('chooseGalleryPhotoOption'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(sheetContext).pop('gallery'),
            ),
            if (hasPhoto)
              ListTile(
                key: const Key('removeProfilePhotoOption'),
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
                title: Text(
                  'Remove photo',
                  style: TextStyle(
                    color: Theme.of(sheetContext).colorScheme.error,
                  ),
                ),
                onTap: () => Navigator.of(sheetContext).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'remove') {
      await _removePhoto();
    } else if (action == 'camera') {
      await _pickAndSavePhoto(ProfilePhotoSource.camera);
    } else if (action == 'gallery') {
      await _pickAndSavePhoto(ProfilePhotoSource.gallery);
    }
  }

  Future<void> _pickAndSavePhoto(ProfilePhotoSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _updatingPhoto = true);
    try {
      final customPicker = widget.pickPhoto;
      final Uint8List? picked;
      if (customPicker != null) {
        picked = await customPicker(source);
      } else if (kIsWeb && source == ProfilePhotoSource.camera) {
        picked = await capturePhotoWithWebCamera(context);
      } else {
        picked = await defaultPickProfilePhoto(source);
      }
      if (picked == null) return;
      final repo = widget.profilePhotos;
      if (repo != null) {
        await repo.savePhoto(widget.user.uid, picked);
      }
      if (!mounted) return;
      setState(() => _photoBytes = picked);
      messenger.showSnackBar(
        const SnackBar(content: Text('Profile photo updated.')),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      debugPrint('Profile photo update failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not update profile photo. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _updatingPhoto = true);
    try {
      final repo = widget.profilePhotos;
      if (repo != null) {
        await repo.deletePhoto(widget.user.uid);
      }
      if (!mounted) return;
      setState(() => _photoBytes = null);
      messenger.showSnackBar(
        const SnackBar(content: Text('Profile photo removed.')),
      );
    } catch (e) {
      debugPrint('Profile photo delete failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not remove profile photo. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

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

  Future<void> _reportIncident() async {
    final repo = widget.incidents;
    if (repo == null) return;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (_) => _ReportIncidentDialog(
        user: widget.user,
        repository: repo,
        now: widget.now,
      ),
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Security report submitted to administrators.'),
        ),
      );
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
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        GestureDetector(
                          onTap: _openPhotoOptions,
                          child: CircleAvatar(
                            key: const Key('profileAvatar'),
                            radius: 32,
                            backgroundColor: AppColors.primary,
                            backgroundImage: _photoBytes != null
                                ? MemoryImage(_photoBytes!)
                                : null,
                            child: _photoBytes == null
                                ? Text(
                                    initial,
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        if (_updatingPhoto)
                          const SizedBox(
                            width: 64,
                            height: 64,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: Material(
                            color: AppColors.navyBadge,
                            shape: const CircleBorder(),
                            child: InkWell(
                              key: const Key('changeProfilePhotoButton'),
                              customBorder: const CircleBorder(),
                              onTap: _openPhotoOptions,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.camera_alt_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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
              const SizedBox(height: 14),
              GlassCard(
                key: const Key('profilePrivacyNotice'),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Security & privacy',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Keep your password private, sign out on shared devices, and never share check-in codes or spoof your GPS location. Report suspicious activity to an administrator.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: ListTile(
                  key: const Key('profileTermsButton'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.description_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Terms & Conditions'),
                  subtitle: const Text('Usage rules and privacy terms'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showTermsAndConditionsDialog(context),
                ),
              ),
              if (widget.incidents != null) ...[
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: ListTile(
                    key: const Key('reportIncidentButton'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.report_problem_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Report security issue'),
                    subtitle: const Text(
                      'Flag unauthorized access or suspicious activity',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _reportIncident,
                  ),
                ),
              ],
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

class _ReportIncidentDialog extends StatefulWidget {
  const _ReportIncidentDialog({
    required this.user,
    required this.repository,
    required this.now,
  });

  final AppUser user;
  final IncidentRepository repository;
  final DateTime Function() now;

  @override
  State<_ReportIncidentDialog> createState() => _ReportIncidentDialogState();
}

class _ReportIncidentDialogState extends State<_ReportIncidentDialog> {
  final TextEditingController _description = TextEditingController();
  IncidentCategory _category = IncidentCategory.suspiciousActivity;
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String clean;
    try {
      clean = SecurityIncident.validateDescription(_description.text);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.repository.submit(
        SecurityIncident(
          id: '',
          reporterUid: widget.user.uid,
          reporterEmail: widget.user.email,
          category: _category,
          description: clean,
          status: IncidentStatus.open,
          createdAt: widget.now().toUtc(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('Incident submit failed: ${e.runtimeType}');
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not submit report. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report security issue'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<IncidentCategory>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final c in IncidentCategory.values)
                DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: _submitting
                ? null
                : (value) {
                    if (value != null) setState(() => _category = value);
                  },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('incidentDescriptionField'),
            controller: _description,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'What happened?',
              hintText: 'Describe unauthorized access or suspicious activity',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed:
              _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('submitIncidentButton'),
          onPressed: _submitting ? null : _submit,
          child: Text(_submitting ? 'Sending...' : 'Submit'),
        ),
      ],
    );
  }
}
