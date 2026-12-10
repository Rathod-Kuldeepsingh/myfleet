import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../auth/profile_screen.dart';
import 'restore_backup_screen.dart';
import 'smart_storage_screen.dart';
import 'sync_status_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final syncStatus = ref.watch(syncStatusProvider).valueOrNull;
    final storageInfo = ref.watch(storageInfoProvider).valueOrNull;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // User Profile Card
          Card(
            child: ListTile(
              leading: CircleAvatar(
                radius: 22,
                child: Text(
                  (user?.fullName.isNotEmpty == true ? user!.fullName[0] : 'Q')
                      .toUpperCase(),
                ),
              ),
              title: Text(
                user?.fullName ?? 'Fleet Owner',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${user?.email ?? ''}\n${user?.companyName?.isNotEmpty == true ? user!.companyName! : "Tap to edit profile"}',
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Cloud & Sync Section
          Text(
            'Cloud Backup & Storage',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Cloud Backup'),
                  subtitle: const Text('Push pending local records and PDFs to cloud'),
                  trailing: const Icon(Icons.play_arrow_outlined),
                  onTap: () async {
                    final result = await ref
                        .read(manualSyncControllerProvider.notifier)
                        .syncNow();
                    if (context.mounted && result != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(result.message)),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.sync_outlined),
                  title: const Text('Sync Status'),
                  subtitle: Text(
                    syncStatus == null
                        ? 'Checking queue...'
                        : '${syncStatus.pendingCount} pending • ${syncStatus.history.length} recent backup logs',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SyncStatusScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: const Text('Smart Storage Manager'),
                  subtitle: Text(
                    storageInfo == null
                        ? 'Manage cloud quota, PDFs & ZIP archives'
                        : 'Local: ${Formatters.bytes(storageInfo.localStorageUsedBytes)} • Cloud: ${storageInfo.usagePercentage.toStringAsFixed(1)}%',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SmartStorageScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_outlined),
                  title: const Text('Restore Backup'),
                  subtitle: const Text('Restore vehicles, invoices, expenses & PDFs to this device'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RestoreBackupScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Appearance Section
          Text(
            'Appearance',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.brightness_6_outlined),
                      SizedBox(width: 12),
                      Text('Theme Mode'),
                    ],
                  ),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (set) {
                      ref.read(themeModeProvider.notifier).state = set.first;
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Logout Button (Preserves local SQLite records!)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent),
            ),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text(
                    'Your local SQLite records and PDFs will remain safely stored on this device for this account.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await ref.read(authProvider.notifier).signOut();
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
