import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state_widget.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/sync_badge.dart';
import 'invoice_detail_screen.dart';
import 'invoice_form_screen.dart';
import 'pdf_preview_screen.dart';

class InvoicesScreen extends ConsumerWidget {
  const InvoicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoicesAsync = ref.watch(invoicesProvider);
    final filter = ref.watch(invoiceFilterProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoices'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton.filledTonal(
              tooltip: 'Create Invoice',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InvoiceFormScreen()),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'invoices_fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const InvoiceFormScreen()),
        ),
        icon: const Icon(Icons.receipt_long_rounded),
        label: const Text('New Invoice'),
      ),
      body: ResponsiveConstrained(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.horizontalPadding,
                8,
                context.horizontalPadding,
                8,
              ),
              child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search by invoice #, customer, guest, or vehicle...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (v) {
                ref.read(invoiceFilterProvider.notifier).state =
                    filter.copyWith(searchQuery: v);
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: context.horizontalPadding),
              children: ['All', ...AppConstants.paymentStatuses].map((status) {
                final selected = filter.paymentStatus == status;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(status),
                    selected: selected,
                    onSelected: (_) {
                      ref.read(invoiceFilterProvider.notifier).state =
                          filter.copyWith(paymentStatus: status);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: invoicesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (invoices) {
                if (invoices.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.description_outlined,
                    title: 'No Invoices Found',
                    message:
                        'Create an invoice to automatically generate a PDF locally and queue cloud backup.',
                    actionLabel: 'Create Invoice',
                    onAction: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const InvoiceFormScreen()),
                    ),
                  );
                }
                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    context.horizontalPadding,
                    6,
                    context.horizontalPadding,
                    88 + context.safePadding.bottom,
                  ),
                  itemCount: invoices.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final inv = invoices[index];
                    final isCompleted = inv.paymentStatus == 'Completed';
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => InvoiceDetailScreen(invoice: inv),
                          ),
                        ),
                        leading: IconBadge(
                          icon: Icons.receipt_long_rounded,
                          color: isCompleted ? AppColors.profit : AppColors.warning,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${inv.invoiceNumber} • ${inv.customerName}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              Formatters.currency(inv.totalAmount),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              '${inv.vehicleNumber} (${inv.vehicleType}) • ${Formatters.date(inv.invoiceDate)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (isCompleted
                                            ? AppColors.profit
                                            : AppColors.warning)
                                        .withValues(alpha: 0.11),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: (isCompleted
                                              ? AppColors.profit
                                              : AppColors.warning)
                                          .withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Text(
                                    inv.paymentStatus,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isCompleted
                                          ? AppColors.profit
                                          : AppColors.warning,
                                    ),
                                  ),
                                ),
                                SyncBadge(state: inv.syncStatus),
                                if (inv.pdfPath != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.expense.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.expense.withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.picture_as_pdf_rounded,
                                          size: 12,
                                          color: AppColors.expense,
                                        ),
                                        SizedBox(width: 3),
                                        Text(
                                          'PDF',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.expense,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'open_pdf') {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PdfPreviewScreen(invoice: inv),
                                ),
                              );
                            } else if (action == 'edit') {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => InvoiceFormScreen(existing: inv),
                                ),
                              );
                            } else if (action == 'delete' && user != null) {
                              final confirmed = await showDeleteInvoiceDialog(
                                context,
                                inv,
                              );
                              if (!confirmed || !context.mounted) return;
                              await ref
                                  .read(invoicesProvider.notifier)
                                  .deleteInvoice(user.id, inv.id);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context)
                                  ..removeCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Invoice #${inv.invoiceNumber} deleted from device & cloud.',
                                      ),
                                    ),
                                  );
                              }
                            }
                          },
                          itemBuilder: (_) => [
                            appPopupMenuItem(
                              value: 'open_pdf',
                              icon: Icons.picture_as_pdf_rounded,
                              label: 'Open PDF',
                            ),
                            appPopupMenuItem(
                              value: 'edit',
                              icon: Icons.edit_outlined,
                              label: 'Edit',
                            ),
                            appPopupMenuItem(
                              value: 'delete',
                              icon: Icons.delete_outline_rounded,
                              label: 'Delete',
                              color: AppColors.expense,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
        ),
      ),
    );
  }
}
