import 'package:flutter/material.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/security_incident.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';

/// Admin screen to review and resolve reported security incidents.
class IncidentListScreen extends StatefulWidget {
  const IncidentListScreen({
    super.key,
    required this.repository,
  });

  final IncidentRepository repository;

  @override
  State<IncidentListScreen> createState() => _IncidentListScreenState();
}

class _IncidentListScreenState extends State<IncidentListScreen> {
  late Future<List<SecurityIncident>> _future;
  bool _openOnly = true;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.listAll();
  }

  void _reload() {
    setState(() {
      _future = widget.repository.listAll();
    });
  }

  Future<void> _setStatus(SecurityIncident item, IncidentStatus status) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.repository.updateStatus(item.id, status);
      if (!mounted) return;
      _reload();
      messenger.showSnackBar(
        SnackBar(content: Text('Incident marked as ${status.label}.')),
      );
    } catch (e) {
      debugPrint('Update incident status failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update incident status.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Security incidents'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: FutureBuilder<List<SecurityIncident>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingView();
              }
              if (snapshot.hasError) {
                return ErrorView(
                  message: 'Could not load security incidents.',
                  onRetry: _reload,
                );
              }
              final all = snapshot.data ?? const <SecurityIncident>[];
              final visible = _openOnly
                  ? all.where((i) => i.status == IncidentStatus.open).toList()
                  : all;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            ChoiceChip(
                              key: const Key('incidentsFilterOpen'),
                              label: const Text('Open'),
                              selected: _openOnly,
                              onSelected: (_) =>
                                  setState(() => _openOnly = true),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              key: const Key('incidentsFilterAll'),
                              label: const Text('All'),
                              selected: !_openOnly,
                              onSelected: (_) =>
                                  setState(() => _openOnly = false),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: visible.isEmpty
                            ? const EmptyView(
                                icon: Icons.shield_outlined,
                                message: 'No security incidents to review.',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: visible.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = visible[index];
                                  return GlassCard(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.category.label,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ),
                                            Chip(
                                              label: Text(item.status.label),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(item.description),
                                        const SizedBox(height: 6),
                                        Text(
                                          '${item.reporterEmail} · ${formatDateTime(item.createdAt.toLocal())}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.textMuted,
                                              ),
                                        ),
                                        if (item.status !=
                                            IncidentStatus.resolved) ...[
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              if (item.status ==
                                                  IncidentStatus.open)
                                                TextButton(
                                                  key: Key(
                                                    'reviewIncident_${item.id}',
                                                  ),
                                                  onPressed: () => _setStatus(
                                                    item,
                                                    IncidentStatus.reviewed,
                                                  ),
                                                  child: const Text(
                                                    'Mark reviewed',
                                                  ),
                                                ),
                                              const SizedBox(width: 8),
                                              FilledButton.tonal(
                                                key: Key(
                                                  'resolveIncident_${item.id}',
                                                ),
                                                onPressed: () => _setStatus(
                                                  item,
                                                  IncidentStatus.resolved,
                                                ),
                                                child: const Text('Resolve'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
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
