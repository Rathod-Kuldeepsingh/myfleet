import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/storage_restore.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/app_dialogs.dart';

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
    final newMb = await showQuotaConfigDialog(context, initialMb: currentMb);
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
      final confirmCleanup = await showReclaimCloudSpaceDialog(
        context,
        savePath: savePath,
      );
      if (confirmCleanup) {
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

          return ResponsiveConstrained(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                context.horizontalPadding,
                16,
                context.horizontalPadding,
                24 + context.safePadding.bottom,
              ),
              children: [
              // Usage Overview Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              info.warningLevel.label,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: warningColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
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
            ),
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
          Expanded(
            child: Text(key, style: const TextStyle(color: Colors.grey)),
          ),
          const SizedBox(width: 12),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
