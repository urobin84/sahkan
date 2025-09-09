import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdfx/pdfx.dart';
import 'package:sahkan/features/signer/presentation/signature_editor_screen.dart';

class UploaderScreen extends StatefulWidget {
  const UploaderScreen({super.key});

  @override
  State<UploaderScreen> createState() => _UploaderScreenState();
}

class _UploaderScreenState extends State<UploaderScreen> {
  PdfController? _pdfController;
  String? _filePath;

  Future<void> _pickPdfFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null) {
      _filePath = result.files.single.path!;
      setState(() {
        _pdfController = PdfController(
          document: PdfDocument.openFile(_filePath!),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tandatangan Digital'),
        actions: [
          if (_pdfController != null)
            IconButton(
              icon: const Icon(Icons.draw),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (context) => SignatureEditorScreen(
                          pdfController: _pdfController!,
                          pdfPath: _filePath!,
                        ),
                  ),
                );
              },
            ),
        ],
      ),
      body:
          _pdfController != null
              ? PdfView(controller: _pdfController!)
              : Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Silakan pilih file PDF untuk memulai.',
                      style: TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _pickPdfFile,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Unggah File PDF'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
    );
  }
}
