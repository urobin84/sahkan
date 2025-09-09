import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahkan/features/signer/presentation/signature_provider.dart';
import 'package:sahkan/features/settings/presentation/signature_pad_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Future<void> _pickImageFromFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg'],
    );
    if (result != null) {
      final String? filePath = result.files.single.path;
      ref.read(signatureFilePathProvider.notifier).state = filePath;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gambar tanda tangan berhasil diunggah!')),
      );
    }
  }

  Future<void> _drawSignature() async {
    final result = await Navigator.push<String?>(
      context,
      MaterialPageRoute(builder: (context) => const SignaturePadScreen()),
    );
    if (result != null) {
      ref.read(signatureFilePathProvider.notifier).state = result;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tanda tangan berhasil digambar!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final signatureFilePath = ref.watch(signatureFilePathProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Tanda Tangan')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Pilih metode untuk menambahkan tanda tangan Anda:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _pickImageFromFile,
              icon: const Icon(Icons.photo_library),
              label: const Text('Unggah dari File'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _drawSignature,
              icon: const Icon(Icons.brush),
              label: const Text('Gambar Tanda Tangan'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 32),
            if (signatureFilePath != null)
              Column(
                children: [
                  const Text(
                    'Pratinjau Tanda Tangan:',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: InteractiveViewer(
                        boundaryMargin: const EdgeInsets.all(double.infinity),
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Image.file(
                          File(signatureFilePath),
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
