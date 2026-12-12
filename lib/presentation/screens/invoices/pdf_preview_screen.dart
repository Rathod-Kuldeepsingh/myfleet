import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_file/open_file.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/invoice.dart';
import '../../../services/pdf_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_dialogs.dart';

class PdfPreviewScreen extends ConsumerStatefulWidget {
  final Invoice invoice;
  const PdfPreviewScreen({super.key, required this.invoice});

  @override
  ConsumerState<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends ConsumerState<PdfPreviewScreen> {
  final TransformationController _transformCtrl = TransformationController();
  final ScrollController _scrollCtrl = ScrollController();

  Uint8List? _pdfBytes;
  String? _pdfFilePath;
  List<PdfRaster> _pages = [];
  bool _loading = true;
  String? _error;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _loadPdfAndRasterize();
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _transformCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_pages.length <= 1 || !_scrollCtrl.hasClients) return;
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    if (maxScroll <= 0) return;
    final ratio = (_scrollCtrl.offset / maxScroll).clamp(0.0, 1.0);
    final page = (ratio * (_pages.length - 1)).round() + 1;
    if (page != _currentPage) {
      setState(() => _currentPage = page);
    }
  }

  Future<void> _loadPdfAndRasterize() async {
    try {
      final owner = ref.read(authProvider).user;
      final pdfSvc = ref.read(pdfServiceProvider);

      final sigConfig = await pdfSvc.loadSignatureConfig(widget.invoice.userId);
      final bytes = await pdfSvc.buildInvoicePdfBytes(
        widget.invoice,
        owner: owner,
        signatureBytes: sigConfig.signatureBytes,
        signatureMode: sigConfig.mode,
        signatoryName: sigConfig.signatoryName,
      );

      String? filePath = widget.invoice.pdfPath;
      try {
        final saved = await pdfSvc.saveInvoicePdf(widget.invoice, owner: owner);
        filePath = saved.path;
      } catch (_) {
        // Safe fallback if documents dir is unavailable in test environment
      }

      final rendered = <PdfRaster>[];
      await for (final page in Printing.raster(bytes, dpi: 180)) {
        rendered.add(page);
      }

      if (!mounted) return;
      setState(() {
        _pdfBytes = bytes;
        _pdfFilePath = filePath;
        _pages = rendered;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _chooseSignatureStyle() async {
    final pdfSvc = ref.read(pdfServiceProvider);
    final current = await pdfSvc.loadSignatureConfig(widget.invoice.userId);
    if (!mounted) return;

    final chosen = await showModalBottomSheet<SignatureDisplayMode>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Authorized Signatory Style',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Name Format (Recommended)'),
                subtitle: const Text('Shows signatory name above divider line'),
                trailing: current.mode == SignatureDisplayMode.name
                    ? const Icon(Icons.check_circle_rounded, color: AppColors.profit)
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(SignatureDisplayMode.name),
              ),
              if (current.signatureBytes != null && current.signatureBytes!.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.draw_outlined),
                  title: const Text('Drawn Signature'),
                  subtitle: const Text('Uses saved signature drawing from Profile'),
                  trailing: current.mode == SignatureDisplayMode.drawn
                      ? const Icon(Icons.check_circle_rounded, color: AppColors.profit)
                      : null,
                  onTap: () => Navigator.of(sheetCtx).pop(SignatureDisplayMode.drawn),
                ),
              ListTile(
                leading: const Icon(Icons.horizontal_rule_rounded),
                title: const Text('Nothing (Blank Line)'),
                subtitle: const Text('Leaves blank space above divider for manual sign'),
                trailing: current.mode == SignatureDisplayMode.none
                    ? const Icon(Icons.check_circle_rounded, color: AppColors.profit)
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(SignatureDisplayMode.none),
              ),
            ],
          ),
        ),
      ),
    );

    if (chosen == null || !mounted) return;
    await pdfSvc.saveSignatureConfig(
      widget.invoice.userId,
      mode: chosen,
      signatoryName: current.signatoryName,
    );
    setState(() => _loading = true);
    await _loadPdfAndRasterize();
  }

  Future<void> _sharePdf(BuildContext btnContext) async {
    final origin = btnContext.sharePositionOrigin;
    if (_pdfFilePath != null && await File(_pdfFilePath!).exists()) {
      await Share.shareXFiles(
        [XFile(_pdfFilePath!)],
        subject: 'Invoice #${widget.invoice.invoiceNumber}',
        sharePositionOrigin: origin,
      );
    } else if (_pdfBytes != null) {
      await Printing.sharePdf(
        bytes: _pdfBytes!,
        filename: 'Invoice_${widget.invoice.invoiceNumber}.pdf',
        bounds: origin,
      );
    }
  }

  Future<void> _printPdf() async {
    if (_pdfBytes == null) return;
    await Printing.layoutPdf(
      onLayout: (_) async => _pdfBytes!,
      name: 'Invoice_${widget.invoice.invoiceNumber}',
    );
  }

  Future<void> _openExternally() async {
    if (_pdfFilePath != null && await File(_pdfFilePath!).exists()) {
      try {
        final res = await OpenFile.open(_pdfFilePath!);
        if (res.type != ResultType.done && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res.message)),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('External viewer unavailable; rebuild app or use Share/Export.'),
            ),
          );
        }
      }
    }
  }

  void _toggleDoubleTapZoom() {
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    if (currentScale > 1.2) {
      _transformCtrl.value = Matrix4.identity();
    } else {
      _transformCtrl.value = Matrix4.diagonal3Values(2.0, 2.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = widget.invoice;
    const canvasBg = AppColors.darkBackground;
    const surfaceSlate = AppColors.darkSurface;

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: canvasBg,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              decoration: BoxDecoration(
                color: surfaceSlate,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: const Icon(Icons.chevron_left_rounded, color: Colors.white),
            ),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Invoice #${inv.invoiceNumber}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              inv.customerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Builder(
              builder: (btnCtx) => InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pdfBytes == null ? null : () => _sharePdf(btnCtx),
                child: Container(
                  width: 40,
                  decoration: BoxDecoration(
                    color: surfaceSlate,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Icon(Icons.share_rounded, size: 19, color: Colors.white),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8, right: 12),
            child: Container(
              width: 40,
              decoration: BoxDecoration(
                color: surfaceSlate,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 19, color: Colors.white),
                onSelected: (action) async {
                  switch (action) {
                    case 'signature':
                      await _chooseSignatureStyle();
                      break;
                    case 'print':
                      await _printPdf();
                      break;
                    case 'export':
                      if (_pdfBytes != null) {
                        await Printing.sharePdf(
                          bytes: _pdfBytes!,
                          filename: 'Invoice_${inv.invoiceNumber}.pdf',
                          bounds: context.sharePositionOrigin,
                        );
                      }
                      break;
                    case 'external':
                      await _openExternally();
                      break;
                    case 'reset_zoom':
                      _transformCtrl.value = Matrix4.identity();
                      break;
                  }
                },
                itemBuilder: (_) => [
                  appPopupMenuItem(
                    value: 'signature',
                    icon: Icons.draw_outlined,
                    label: 'Authorized Signature Style',
                  ),
                  appPopupMenuItem(
                    value: 'print',
                    icon: Icons.print_rounded,
                    label: 'Print Invoice',
                  ),
                  appPopupMenuItem(
                    value: 'export',
                    icon: Icons.download_rounded,
                    label: 'Save / Export PDF',
                  ),
                  appPopupMenuItem(
                    value: 'external',
                    icon: Icons.open_in_new_rounded,
                    label: 'Open in External App',
                  ),
                  appPopupMenuItem(
                    value: 'reset_zoom',
                    icon: Icons.zoom_out_map_rounded,
                    label: 'Reset Zoom',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          if (_loading)
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 12),
                  Text(
                    'Rendering PDF...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            )
          else if (_error != null)
            Center(
              child: Padding(
                padding: EdgeInsets.all(context.horizontalPadding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 42),
                    const SizedBox(height: 10),
                    Text(
                      'Could not render PDF preview:\n$_error',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            )
          else
            GestureDetector(
              onDoubleTap: _toggleDoubleTapZoom,
              child: InteractiveViewer(
                transformationController: _transformCtrl,
                minScale: 0.8,
                maxScale: 4.5,
                boundaryMargin: const EdgeInsets.all(40),
                child: ListView.separated(
                  controller: _scrollCtrl,
                  padding: EdgeInsets.fromLTRB(
                    context.isCompact ? 12 : context.horizontalPadding,
                    16,
                    context.isCompact ? 12 : context.horizontalPadding,
                    80 + context.safePadding.bottom,
                  ),
                  itemCount: _pages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final page = _pages[index];
                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: context.isCompact ? context.screenWidth : 760,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: AspectRatio(
                            aspectRatio: page.width / page.height,
                            child: Image(
                              image: PdfRasterImage(page),
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

          // Google Drive-style floating "Page X of Y" pill
          if (!_loading && _pages.isNotEmpty)
            Positioned(
              right: 16,
              bottom: 18 + context.safePadding.bottom,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: surfaceSlate.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  'Page $_currentPage of ${_pages.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
