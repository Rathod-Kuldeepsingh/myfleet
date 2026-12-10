import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/sync_badge.dart';

class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(syncStatusProvider);
    final manualSyncState = ref.watch(manualSyncControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync & Backup Status'),
        actions: [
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
        data: (overview) => ResponsiveConstrained(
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
                      title: Text('${item.entityType.toUpperCase()} • ${item.operation}'),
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
            Text(
              'Backup History (${overview.history.length})',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (overview.history.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('No cloud backups recorded yet.'),
                ),
              )
            else
              ...overview.history.map(
                (rec) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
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
          ],
          ),
        ),
      ),
    );
  }
}
