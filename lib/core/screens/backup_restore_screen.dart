import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:eventpass/core/backup_service.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';

/// Admin screen for exporting JSON backups and restoring events.
class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({
    super.key,
    required this.service,
  });

  final BackupService service;

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final TextEditingController _restoreController = TextEditingController();
  bool _exporting = false;
  bool _restoring = false;
  BackupExportSummary? _lastExport;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _restoreController.dispose();
    super.dispose();
  }

  Future<void> _exportBackup() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _statusMessage = null;
      _isError = false;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final summary = await widget.service.exportBackup();
      await Clipboard.setData(ClipboardData(text: summary.json));
      if (!mounted) return;
      setState(() {
        _lastExport = summary;
        _statusMessage =
            'Backup copied (${summary.eventCount} events, ${summary.attendanceCount} check-ins).';
      });
      messenger.showSnackBar(
        const SnackBar(content: Text('Backup JSON copied to clipboard.')),
      );
    } catch (e) {
      debugPrint('Backup export failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Could not create backup. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _restoreEvents() async {
    if (_restoring) return;
    final raw = _restoreController.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _isError = true;
        _statusMessage = 'Paste a backup JSON before restoring.';
      });
      return;
    }
    setState(() {
      _restoring = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final result = await widget.service.restoreEventsFromJson(raw);
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Restored ${result.restoredEvents} events (${result.skippedEvents} skipped).';
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = e.message;
      });
    } catch (e) {
      debugPrint('Backup restore failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Could not restore backup. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _lastExport;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GlassCard(
                      highlighted: true,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Export database backup',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Exports all events and attendance records as JSON and copies it to your clipboard.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            key: const Key('createBackupButton'),
                            onPressed: _exporting ? null : _exportBackup,
                            icon: const Icon(Icons.download_rounded),
                            label: Text(
                              _exporting
                                  ? 'Creating backup...'
                                  : 'Create & copy backup',
                            ),
                          ),
                          if (last != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Last export: ${last.eventCount} events, ${last.attendanceCount} attendance records.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    GlassCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Restore events from backup',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Paste a previously exported EventPass JSON backup to restore or update events.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('restoreJsonField'),
                            controller: _restoreController,
                            maxLines: 6,
                            decoration: const InputDecoration(
                              hintText: '{ "version": 1, "events": [...] }',
                            ),
                          ),
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            key: const Key('restoreBackupButton'),
                            onPressed: _restoring ? null : _restoreEvents,
                            icon: const Icon(Icons.restore_rounded),
                            label: Text(
                              _restoring ? 'Restoring...' : 'Restore events',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 14),
                      GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          _statusMessage!,
                          key: const Key('backupStatusMessage'),
                          style: TextStyle(
                            color: _isError
                                ? Theme.of(context).colorScheme.error
                                : AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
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
