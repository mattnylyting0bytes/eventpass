import 'package:flutter/material.dart';
import 'package:eventpass/auth/access_management.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';

/// Admin screen for adjusting user roles and disabling/restoring access.
class AccessManagementScreen extends StatefulWidget {
  const AccessManagementScreen({
    super.key,
    required this.repository,
    required this.currentUid,
  });

  final AccessManagementRepository repository;
  final String currentUid;

  @override
  State<AccessManagementScreen> createState() => _AccessManagementScreenState();
}

class _AccessManagementScreenState extends State<AccessManagementScreen> {
  late Future<List<UserAccessRecord>> _future;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = widget.repository.listUsers();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = widget.repository.listUsers();
    });
  }

  Future<void> _toggleRole(UserAccessRecord user) async {
    final nextRole = user.isAdmin ? 'student' : 'admin';
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.repository.setRole(uid: user.uid, role: nextRole);
      if (!mounted) return;
      _reload();
      messenger.showSnackBar(
        SnackBar(content: Text('Updated ${user.email} to $nextRole.')),
      );
    } catch (e) {
      debugPrint('Role update failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update role.')),
      );
    }
  }

  Future<void> _toggleDisabled(UserAccessRecord user) async {
    final nextDisabled = !user.disabled;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.repository.setDisabled(
        uid: user.uid,
        disabled: nextDisabled,
      );
      if (!mounted) return;
      _reload();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            nextDisabled
                ? 'Access suspended for ${user.email}.'
                : 'Access restored for ${user.email}.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('Access update failed: ${e.runtimeType}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update user access.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Access management'),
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
          child: FutureBuilder<List<UserAccessRecord>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingView();
              }
              if (snapshot.hasError) {
                return ErrorView(
                  message: 'Could not load users.',
                  onRetry: _reload,
                );
              }
              final all = snapshot.data ?? const <UserAccessRecord>[];
              final q = _query.trim().toLowerCase();
              final visible = q.isEmpty
                  ? all
                  : all
                      .where((u) => u.email.toLowerCase().contains(q))
                      .toList();

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: TextField(
                          key: const Key('userAccessSearch'),
                          controller: _search,
                          decoration: const InputDecoration(
                            hintText: 'Search users by email',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                      Expanded(
                        child: visible.isEmpty
                            ? const EmptyView(
                                icon: Icons.people_outline_rounded,
                                message: 'No user accounts found.',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: visible.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final u = visible[index];
                                  final isSelf = u.uid == widget.currentUid;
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
                                                u.email,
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
                                              label: Text(u.role),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                            if (u.disabled) ...[
                                              const SizedBox(width: 6),
                                              const Chip(
                                                label: Text('Suspended'),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (!isSelf) ...[
                                          const SizedBox(height: 8),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              TextButton(
                                                key: Key('toggleRole_${u.uid}'),
                                                onPressed: () => _toggleRole(u),
                                                child: Text(
                                                  u.isAdmin
                                                      ? 'Make student'
                                                      : 'Make admin',
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              OutlinedButton(
                                                key: Key(
                                                  'toggleDisable_${u.uid}',
                                                ),
                                                onPressed: () =>
                                                    _toggleDisabled(u),
                                                child: Text(
                                                  u.disabled
                                                      ? 'Restore access'
                                                      : 'Suspend access',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ] else
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Text(
                                              'Current signed-in admin',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: AppColors.textMuted,
                                                  ),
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
