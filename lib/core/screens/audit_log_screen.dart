import 'package:flutter/material.dart';
import 'package:eventpass/core/audit_log.dart';
import 'package:eventpass/core/date_format.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';

enum _AuditFilter { all, suspicious, auth, events, checkIn }

/// Admin screen for reviewing audit logs and suspicious activity.
class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({
    super.key,
    required this.repository,
  });

  final AuditLogRepository repository;

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  late Future<List<AuditLogEntry>> _future;
  _AuditFilter _filter = _AuditFilter.all;
  String _query = '';
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _future = widget.repository.listLogs();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = widget.repository.listLogs();
    });
  }

  List<AuditLogEntry> _applyFilters(List<AuditLogEntry> logs) {
    final q = _query.trim().toLowerCase();
    return logs.where((entry) {
      final matchesFilter = switch (_filter) {
        _AuditFilter.all => true,
        _AuditFilter.suspicious => entry.suspicious,
        _AuditFilter.auth => entry.category == AuditCategory.auth,
        _AuditFilter.events => entry.category == AuditCategory.events,
        _AuditFilter.checkIn => entry.category == AuditCategory.checkIn,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return entry.actorEmail.toLowerCase().contains(q) ||
          entry.action.toLowerCase().contains(q) ||
          entry.details.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audit logs'),
        actions: [
          IconButton(
            key: const Key('refreshAuditLogs'),
            tooltip: 'Refresh',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: FutureBuilder<List<AuditLogEntry>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingView();
              }
              if (snapshot.hasError) {
                return ErrorView(
                  message: 'Could not load audit logs.',
                  onRetry: _reload,
                );
              }
              final all = snapshot.data ?? const <AuditLogEntry>[];
              final filtered = _applyFilters(all);

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: TextField(
                          key: const Key('auditSearch'),
                          controller: _search,
                          decoration: const InputDecoration(
                            hintText: 'Search by email, action, or details',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                          onChanged: (value) => setState(() => _query = value),
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            for (final item in const [
                              (_AuditFilter.all, 'All', Key('auditFilterAll')),
                              (
                                _AuditFilter.suspicious,
                                'Suspicious',
                                Key('auditFilterSuspicious'),
                              ),
                              (_AuditFilter.auth, 'Auth', Key('auditFilterAuth')),
                              (
                                _AuditFilter.events,
                                'Events',
                                Key('auditFilterEvents'),
                              ),
                              (
                                _AuditFilter.checkIn,
                                'Check-in',
                                Key('auditFilterCheckIn'),
                              ),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  key: item.$3,
                                  label: Text(item.$2),
                                  selected: _filter == item.$1,
                                  onSelected: (_) =>
                                      setState(() => _filter = item.$1),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: filtered.isEmpty
                            ? const EmptyView(
                                icon: Icons.fact_check_outlined,
                                message: 'No matching audit logs',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final entry = filtered[index];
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
                                                entry.action,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ),
                                            if (entry.suspicious)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.error
                                                      .withValues(alpha: 0.16),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: const Text(
                                                  'Suspicious',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.error,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          entry.details,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '${entry.actorEmail} · ${formatDateTime(entry.createdAt.toLocal())}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.textMuted,
                                              ),
                                        ),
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
