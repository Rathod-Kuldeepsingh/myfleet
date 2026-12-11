import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/sync_backup.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/sync_badge.dart';

class SyncStatusScreen extends ConsumerStatefulWidget {
  const SyncStatusScreen({super.key});

  @override
  ConsumerState<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

class _SyncStatusScreenState extends ConsumerState<SyncStatusScreen> {
  final Set<String> _dismissedHistoryIds = <String>{};

  String _queueItemTitle(SyncQueueItem item) {
    final base = '${item.entityType.toUpperCase()} • ${item.operation}';
    if (item.entityType != 'pdf') return base;
    try {
      final decoded = jsonDecode(item.payloadJson);
      if (decoded is Map && decoded['invoice_number'] != null) {
        return 'PDF (#${decoded['invoice_number']}) • ${item.operation}';
      }
    } catch (_) {}
    return base;
  }

  Future<void> _deleteSingleLog(String userId, String recordId) async {
    await ref.read(syncDaoProvider).deleteBackupHistoryItem(userId, recordId);
    ref.invalidate(syncStatusProvider);
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Backup log deleted.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(syncStatusProvider);
    final manualSyncState = ref.watch(manualSyncControllerProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync & Backup Status'),
        actions: [
          IconButton(
            tooltip: 'Re-upload Local PDFs',
            icon: const Icon(Icons.cloud_upload_outlined),
            onPressed: manualSyncState.isLoading
                ? null
                : () async {
                    final result = await ref
                        .read(manualSyncControllerProvider.notifier)
                        .reuploadLocalPdfs();
                    if (context.mounted && result != null) {
                      ScaffoldMessenger.of(context)
                        ..removeCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(result.message)),
                        );
                    }
                  },
          ),
          IconButton(
            tooltip: 'Sync Now',
            icon: const Icon(Icons.sync),
            onPressed: manualSyncState.isLoading
                ? null
                : () => ref.read(manualSyncControllerProvider.notifier).syncNow(),
          ),
        ],
      ),
      body: overviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (overview) {
          final visibleHistory = overview.history
              .where((rec) => !_dismissedHistoryIds.contains(rec.id))
              .toList();

          return ResponsiveConstrained(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                context.horizontalPadding,
                16,
                context.horizontalPadding,
                24 + context.safePadding.bottom,
              ),
              children: [
                Card(
                  child: ListTile(
                    leading: Icon(
                      overview.pendingCount == 0
                          ? Icons.cloud_done
                          : Icons.cloud_upload,
                    ),
                    title: Text(
                      overview.pendingCount == 0
                          ? 'All local data synced'
                          : '${overview.pendingCount} item(s) waiting for sync',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'SQLite remains primary; failed items automatically retry when online.',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Sync Queue (${overview.queueItems.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (overview.queueItems.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Sync queue is empty.'),
                    ),
                  )
                else
                  ...overview.queueItems.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          title: Text(_queueItemTitle(item)),
                          subtitle: Text(
                            item.lastError != null
                                ? 'Retries: ${item.retryCount} • ${item.lastError}'
                                : 'Updated: ${Formatters.dateTime(item.updatedAt.toLocal())}',
                          ),
                          trailing: SyncBadge(state: item.status),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Backup History (${visibleHistory.length})',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (visibleHistory.isNotEmpty && user != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.expense,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          final confirmed = await showClearBackupHistoryDialog(
                            context,
                            count: visibleHistory.length,
                          );
                          if (!confirmed || !context.mounted) return;
                          setState(() {
                            _dismissedHistoryIds.addAll(
                              visibleHistory.map((e) => e.id),
                            );
                          });
                          await ref
                              .read(syncDaoProvider)
                              .clearBackupHistory(user.id);
                          ref.invalidate(syncStatusProvider);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..removeCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text('Backup log history cleared.'),
                                ),
                              );
                          }
                        },
                        icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                        label: const Text('Clear All'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (visibleHistory.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('No cloud backups recorded yet.'),
                    ),
                  )
                else
                  ...visibleHistory.map(
                    (rec) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Dismissible(
                        key: ValueKey('backup_log_${rec.id}'),
                        direction: user != null
                            ? DismissDirection.endToStart
                            : DismissDirection.none,
                        background: Container(
                          decoration: BoxDecoration(
                            color: AppColors.expense,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.delete_sweep_rounded,
                                color: Colors.white,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Delete',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        onDismissed: (_) {
                          if (user == null) return;
                          setState(() => _dismissedHistoryIds.add(rec.id));
                          _deleteSingleLog(user.id, rec.id);
                        },
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: const Icon(Icons.history),
                            title: Text('${rec.backupType} • ${rec.status}'),
                            subtitle: Text(
                              '${rec.itemsCount} items • ${Formatters.bytes(rec.totalBytes)}\n${Formatters.dateTime(rec.createdAt.toLocal())}',
                            ),
                            isThreeLine: true,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
