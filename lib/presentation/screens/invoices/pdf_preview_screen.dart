import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import '../../../domain/entities/invoice.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';

class PdfPreviewScreen extends ConsumerWidget {
  final Invoice invoice;
  const PdfPreviewScreen({super.key, required this.invoice});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(authProvider).user;
    return Scaffold(
      appBar: AppBar(title: Text('PDF • ${invoice.invoiceNumber}')),
      body: PdfPreview(
        build: (_) async {
          if (invoice.pdfPath != null && invoice.pdfPath!.isNotEmpty) {
            final file = File(invoice.pdfPath!);
            if (await file.exists()) {
              return file.readAsBytes();
            }
          }
          return ref.read(pdfServiceProvider).buildInvoicePdfBytes(
                invoice,
                owner: owner,
              );
        },
        pdfFileName: '${invoice.invoiceNumber}.pdf',
      ),
    );
  }
}
