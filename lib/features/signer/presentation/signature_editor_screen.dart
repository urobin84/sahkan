import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' hide PdfDocument;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart';
import 'package:sahkan/features/files/presentation/files_provider.dart';
import 'package:sahkan/features/signer/presentation/signature_provider.dart';
import 'package:share_plus/share_plus.dart';

class SignatureEditorScreen extends ConsumerStatefulWidget {
  final PdfController pdfController;
  final String pdfPath;

  const SignatureEditorScreen({
    Key? key,
    required this.pdfController,
    required this.pdfPath,
  }) : super(key: key);

  @override
  ConsumerState<SignatureEditorScreen> createState() =>
      _SignatureEditorScreenState();
}

class _SignatureEditorScreenState extends ConsumerState<SignatureEditorScreen> {
  final GlobalKey _stackKey = GlobalKey();
  // Koordinat awal dan ukuran tanda tangan
  Offset _signaturePosition = const Offset(50, 50);
  double _signatureSize = 100;
  bool _showGuides = true;

  @override
  Widget build(BuildContext context) {
    final signatureFilePath = ref.watch(signatureFilePathProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tempatkan Tanda Tangan'),
        actions: [
          // Tombol untuk menonaktifkan/mengaktifkan garis bantu
          IconButton(
            icon: Icon(_showGuides ? Icons.grid_off : Icons.grid_on),
            onPressed: () {
              setState(() {
                _showGuides = !_showGuides;
              });
            },
          ),
          // Tombol Selesai
          IconButton(
            icon: const Icon(Icons.done),
            onPressed: () async {
              if (signatureFilePath != null) {
                await _saveSignedPdf(signatureFilePath);
                Navigator.pop(context);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Pilih atau gambar tanda tangan terlebih dahulu.',
                    ),
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: InteractiveViewer(
        boundaryMargin: const EdgeInsets.all(20.0),
        minScale: 0.5,
        maxScale: 4.0,
        child: Stack(
          key: _stackKey,
          children: [
            // Layer 1: PDF Viewer
            PdfView(controller: widget.pdfController),
            // Layer 2: Garis Bantu (Guides)
            if (_showGuides) _buildGuides(),
            // Layer 3: Tanda Tangan yang Bisa Digeser
            if (signatureFilePath != null)
              Positioned(
                left: _signaturePosition.dx,
                top: _signaturePosition.dy,
                child: GestureDetector(
                  onPanUpdate: (details) {
                    setState(() {
                      _signaturePosition += details.delta;
                    });
                  },
                  child: Image.file(
                    File(signatureFilePath),
                    width: _signatureSize,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuides() {
    return IgnorePointer(
      child: Center(
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.red.withOpacity(0.5), width: 1.0),
          ),
          child: CustomPaint(
            painter: GridPainter(),
            child: const SizedBox(width: 300, height: 200),
          ),
        ),
      ),
    );
  }

  // Fungsi untuk menyimpan PDF yang sudah ditandatangani
  Future<void> _saveSignedPdf(String signatureFilePath) async {
    final stackContext = _stackKey.currentContext;
    if (stackContext == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Gagal menyimpan: Area PDF tidak ditemukan.')),
        );
      }
      return;
    }
    final box = stackContext.findRenderObject() as RenderBox;
    final viewSize = box.size;

    PdfDocument? originalPdf;
    try {
      final originalPdfBytes = await File(widget.pdfPath).readAsBytes();
      originalPdf = await PdfDocument.openData(originalPdfBytes);

      final signatureImageBytes = await File(signatureFilePath).readAsBytes();
      final signaturePdfImage = pw.MemoryImage(signatureImageBytes);

      final newPdf = pw.Document();
      final currentPageNum = widget.pdfController.page;

      for (int i = 1; i <= originalPdf.pagesCount; i++) {
        final page = await originalPdf.getPage(i);
        try {
          final pageImage =
              await page.render(width: page.width, height: page.height);
          if (pageImage == null) continue;

          final pageFormat =
              PdfPageFormat(page.width, page.height, marginAll: 0);

          newPdf.addPage(
            pw.Page(
              pageFormat: pageFormat,
              build: (pw.Context context) {
                final List<pw.Widget> stackChildren = [
                  pw.Image(pw.MemoryImage(pageImage.bytes)),
                ];

                if (i == currentPageNum) {
                  final pdfPageSize = Size(page.width, page.height);
                  final fittedSizes =
                      applyBoxFit(BoxFit.contain, pdfPageSize, viewSize);
                  final destinationSize = fittedSizes.destination;
                  final scale = destinationSize.width / pdfPageSize.width;
                  final offsetX = (viewSize.width - destinationSize.width) / 2;
                  final offsetY =
                      (viewSize.height - destinationSize.height) / 2;

                  final signatureXOnView = _signaturePosition.dx - offsetX;
                  final signatureYOnView = _signaturePosition.dy - offsetY;

                  final pdfX = signatureXOnView / scale;
                  final pdfY = signatureYOnView / scale;
                  final pdfSignatureSize = _signatureSize / scale;

                  stackChildren.add(
                    pw.Positioned(
                      left: pdfX,
                      top: pdfY,
                      child:
                          pw.Image(signaturePdfImage, width: pdfSignatureSize),
                    ),
                  );
                }
                return pw.Stack(children: stackChildren);
              },
            ),
          );
        } finally {
          await page.close();
        }
      }

      final outputDir = await getApplicationDocumentsDirectory();
      final fileName = 'signed_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final signedFile = File('${outputDir.path}/$fileName');
      await signedFile.writeAsBytes(await newPdf.save());

      ref.read(filesProvider.notifier).addFile(signedFile.path);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Dokumen berhasil ditandatangani dan disimpan!'),
          action: SnackBarAction(
            label: 'Bagikan',
            onPressed: () async {
              await Share.shareXFiles([XFile(signedFile.path)]);
            },
          ),
        ),
      );
    } catch (e, s) {
      debugPrint('Error saving PDF: $e\n$s');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan PDF: $e')),
      );
    } finally {
      await originalPdf?.close();
    }
  }
}

class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.red.withOpacity(0.3)
          ..strokeWidth = 0.5;

    // Garis horizontal
    for (double i = 0; i <= size.height; i += 20) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }
    // Garis vertikal
    for (double i = 0; i <= size.width; i += 20) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
