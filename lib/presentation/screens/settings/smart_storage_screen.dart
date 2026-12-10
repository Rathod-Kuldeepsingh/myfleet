import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/storage_restore.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';

class SmartStorageScreen extends ConsumerStatefulWidget {
  const SmartStorageScreen({super.key});

  @override
  ConsumerState<SmartStorageScreen> createState() => _SmartStorageScreenState();
}

class _SmartStorageScreenState extends ConsumerState<SmartStorageScreen> {
  bool _busy = false;

  Future<void> _editQuota() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final currentMb = (user.cloudQuotaBytes / (1024 * 1024)).round();
    final ctrl = TextEditingController(text: '$currentMb');
    final newMb = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Configure Cloud Storage Quota'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Cloud Quota (MB)',
            helperText: 'Adjust to match your Supabase plan quota',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = int.tryParse(ctrl.text.trim());
              if (val != null && val >= 50) Navigator.pop(ctx, val);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newMb != null) {
      final bytes = newMb * 1024 * 1024;
      await ref.read(userDaoProvider).updateQuotaAndRetention(
            userId: user.id,
            cloudQuotaBytes: bytes,
          );
      await ref
          .read(authProvider.notifier)
          .updateProfile(user.copyWith(cloudQuotaBytes: bytes));
      ref.invalidate(storageInfoProvider);
    }
  }

  Future<void> _triggerZipArchiving() async {
    setState(() => _busy = true);
    try {
      final user = ref.read(authProvider).user;
      final res = await ref.read(apiServiceProvider).createStorageArchive(
            olderThanDays: 30,
            deleteOriginalsAfterVerify: user?.autoRetentionEnabled ?? false,
          );
      ref.invalidate(storageInfoProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Archiving complete.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Archive error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadAndConfirmCleanup(ArchiveMetadata arch) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      final archiveDir = await ref.read(pdfServiceProvider).getArchiveDirectory(user.id);
      final savePath = p.join(archiveDir.path, arch.archiveName);
      await ref.read(apiServiceProvider).downloadArchiveZip(
            archiveId: arch.id,
            savePath: savePath,
          );
      if (!mounted) return;
      final confirmCleanup = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Archive Downloaded & Verified'),
          content: Text(
            'Saved to:\n$savePath\n\nWould you like to remove the original cloud PDFs included in this archive to reclaim cloud space? Local PDFs will NEVER be deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Cloud PDFs'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reclaim Cloud Space'),
            ),
          ],
        ),
      );
      if (confirmCleanup == true) {
        await ref.read(apiServiceProvider).cleanupArchivedOriginals(
              archiveId: arch.id,
              confirmedByUser: true,
            );
      }
      ref.invalidate(storageInfoProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Action failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storageAsync = ref.watch(storageInfoProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Storage Manager'),
        actions: [
          IconButton(
            tooltip: 'Configure Quota',
            icon: const Icon(Icons.tune),
            onPressed: _editQuota,
          ),
        ],
      ),
      body: storageAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (info) {
          final warningColor = switch (info.warningLevel) {
            StorageWarningLevel.critical => AppColors.expense,
            StorageWarningLevel.recommendBackup => AppColors.warning,
            StorageWarningLevel.warning => Colors.amber.shade700,
            StorageWarningLevel.normal => AppColors.profit,
          };

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Usage Overview Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            info.warningLevel.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: warningColor,
                            ),
                          ),
                          Text(
                            '${info.usagePercentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: warningColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: info.usageRatio.clamp(0.0, 1.0),
                          minHeight: 10,
                          color: warningColor,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _kvRow(
                        'Cloud Storage Used',
                        Formatters.bytes(info.cloudStorageUsedBytes),
                      ),
                      _kvRow(
                        'Available Cloud Storage',
                        Formatters.bytes(info.availableBytes),
                      ),
                      _kvRow(
                        'Configured Cloud Quota',
                        Formatters.bytes(info.cloudQuotaBytes),
                      ),
                      _kvRow(
                        'Local Device Storage Used',
                        Formatters.bytes(info.localStorageUsedBytes),
                      ),
                      _kvRow('Total PDFs', '${info.pdfCount}'),
                      _kvRow('ZIP Archives', '${info.zipArchiveCount}'),
                      _kvRow('Cloud Backup Status', info.cloudBackupStatus),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Threshold Guidance
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Threshold Policy',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      const Text('• 70%: Storage Warning\n• 85%: Backup & Archive Recommendation\n• 95%: Critical Storage Alert'),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Automatic Cloud Retention Cleanup'),
                        subtitle: const Text(
                          'Only delete cloud originals after ZIP verification. Local PDFs are never auto-deleted.',
                        ),
                        value: user?.autoRetentionEnabled ?? false,
                        onChanged: user == null
                            ? null
                            : (val) async {
                                await ref.read(userDaoProvider).updateQuotaAndRetention(
                                      userId: user.id,
                                      autoRetentionEnabled: val,
                                    );
                                await ref.read(authProvider.notifier).updateProfile(
                                      user.copyWith(autoRetentionEnabled: val),
                                    );
                              },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              FilledButton.icon(
                onPressed: _busy ? null : _triggerZipArchiving,
                icon: const Icon(Icons.archive_outlined),
                label: Text(
                  _busy ? 'Processing Archive...' : 'Archive Older Cloud PDFs to ZIP',
                ),
              ),
              const SizedBox(height: 18),

              Text(
                'Cloud ZIP Archives (${info.archives.length})',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (info.archives.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No monthly ZIP archives created yet.'),
                  ),
                )
              else
                ...info.archives.map(
                  (arch) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.folder_zip_outlined),
                        title: Text(arch.archiveName),
                        subtitle: Text(
                          'Month: ${arch.monthKey} • ${arch.pdfCount} PDFs • ${Formatters.bytes(arch.sizeBytes)}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Download & Manage Cloud Originals',
                          icon: const Icon(Icons.download_outlined),
                          onPressed: _busy ? null : () => _downloadAndConfirmCleanup(arch),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _kvRow(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(key, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
