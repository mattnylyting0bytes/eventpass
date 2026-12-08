import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:eventpass/codes/printable_slips_pdf.dart';
import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/codes/single_use_code_repository.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';
import 'package:eventpass/events/event.dart';

String buildPrintableSlipsText(String eventName, List<SingleUseCode> codes) {
  final unused = codes.where((c) => !c.isUsed).toList();
  final buffer = StringBuffer('$eventName - Single-Use Attendance Slips\n');
  for (var i = 0; i < unused.length; i++) {
    buffer.writeln('Slip #${i + 1}: ${unused[i].code}');
  }
  return buffer.toString();
}

/// Admin screen to generate, view, and copy printable single-use code slips.
class CodeSlipsScreen extends StatefulWidget {
  const CodeSlipsScreen({
    super.key,
    required this.event,
    required this.codes,
    this.now = DateTime.now,
  });

  final Event event;
  final SingleUseCodeRepository codes;
  final DateTime Function() now;

  @override
  State<CodeSlipsScreen> createState() => _CodeSlipsScreenState();
}

class _CodeSlipsScreenState extends State<CodeSlipsScreen> {
  late Future<List<SingleUseCode>> _future = _load();
  bool _generating = false;

  Future<List<SingleUseCode>> _load() async {
    try {
      return await widget.codes.listForEvent(widget.event.id);
    } catch (e) {
      debugPrint('Loading code slips failed: $e');
      rethrow;
    }
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _generate(int count) async {
    if (_generating) return;
    setState(() => _generating = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.codes.generateBatch(
        eventId: widget.event.id,
        count: count,
        now: widget.now(),
      );
      if (!mounted) return;
      _reload();
      messenger.showSnackBar(
        SnackBar(content: Text('Generated $count single-use code slips.')),
      );
    } catch (e) {
      debugPrint('Generating code slips failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not generate code slips.')),
      );
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _copySlips(List<SingleUseCode> codes) async {
    final text = buildPrintableSlipsText(widget.event.name, codes);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Printable code slips copied to clipboard.')),
    );
  }

  Future<void> _printSlipsPdf(List<SingleUseCode> codes) async {
    try {
      await Printing.layoutPdf(
        name: '${widget.event.name}_slips.pdf',
        onLayout: (_) => buildPrintableSlipsPdf(widget.event, codes),
      );
    } catch (e) {
      debugPrint('Printing code slips failed: ${e.runtimeType}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open print preview.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMuted : AppColors.slateMuted;
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.event.name} Slips'),
        actions: [
          IconButton(
            key: const Key('refreshSlipsButton'),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _reload,
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: FutureBuilder<List<SingleUseCode>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingView();
              }
              if (snapshot.hasError) {
                final err = snapshot.error;
                final isPermissionDenied =
                    err is FirebaseException && err.code == 'permission-denied';
                return ErrorView(
                  message: isPermissionDenied
                      ? 'Permission denied. Publish firestore.rules in Firebase Console and try again.'
                      : 'Could not load code slips.',
                  onRetry: _reload,
                );
              }
              final codes = snapshot.data ?? const <SingleUseCode>[];
              final unusedCount = codes.where((c) => !c.isUsed).length;
              final usedCount = codes.length - unusedCount;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: GlassCard(
                          highlighted: true,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${codes.length} slips · $unusedCount unused · $usedCount used',
                                    key: const Key('slipsSummary'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  FilledButton.icon(
                                    key: const Key('generate10Button'),
                                    onPressed: _generating
                                        ? null
                                        : () => _generate(10),
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('Generate 10'),
                                  ),
                                  OutlinedButton(
                                    key: const Key('generate25Button'),
                                    onPressed: _generating
                                        ? null
                                        : () => _generate(25),
                                    child: const Text('Generate 25'),
                                  ),
                                  if (unusedCount > 0) ...[
                                    OutlinedButton.icon(
                                      key: const Key('printSlipsPdfButton'),
                                      onPressed: () => _printSlipsPdf(codes),
                                      icon: const Icon(
                                        Icons.picture_as_pdf_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Print / Save PDF'),
                                    ),
                                    OutlinedButton.icon(
                                      key: const Key('copySlipsButton'),
                                      onPressed: () => _copySlips(codes),
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Copy slips'),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: codes.isEmpty
                            ? const EmptyView(
                                icon: Icons.confirmation_number_outlined,
                                message:
                                    'No code slips yet. Generate a batch above.',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: codes.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final item = codes[index];
                                  return GlassCard(
                                    padding: EdgeInsets.zero,
                                    borderRadius: 18,
                                    child: ListTile(
                                      key: Key('slip_${item.code}'),
                                      leading: Icon(
                                        item.isUsed
                                            ? Icons.check_circle_outline
                                            : Icons.confirmation_number_outlined,
                                        color: item.isUsed
                                            ? AppColors.success
                                            : AppColors.primary,
                                      ),
                                      title: Text(
                                        item.code,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.5,
                                        ),
                                      ),
                                      subtitle: Text(
                                        item.isUsed
                                            ? 'Used by ${item.usedByEmail ?? "student"}'
                                            : 'Unused slip',
                                        style: TextStyle(color: muted),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
