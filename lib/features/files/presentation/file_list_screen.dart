import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahkan/features/files/presentation/files_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:open_filex/open_filex.dart';

class FileListScreen extends ConsumerWidget {
  const FileListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(filesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('File Saya')),
      body:
          files.isEmpty
              ? const Center(child: Text('Tidak ada file yang ditandatangani.'))
              : ListView.builder(
                itemCount: files.length,
                itemBuilder: (context, index) {
                  final filePath = files[index];
                  final fileName = filePath.split('/').last;
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.picture_as_pdf,
                        color: Colors.redAccent,
                        size: 40,
                      ),
                      title: Text(
                        fileName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () async {
                        await OpenFilex.open(filePath);
                      },
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'share') {
                            Share.shareXFiles([XFile(filePath)]);
                          } else if (value == 'delete') {
                            showDialog(
                              context: context,
                              builder: (BuildContext dialogContext) {
                                return AlertDialog(
                                  title: const Text('Hapus File'),
                                  content: Text(
                                    'Anda yakin ingin menghapus "$fileName"? Tindakan ini tidak dapat diurungkan.',
                                  ),
                                  actions: <Widget>[
                                    TextButton(
                                      child: const Text('Batal'),
                                      onPressed:
                                          () =>
                                              Navigator.of(dialogContext).pop(),
                                    ),
                                    TextButton(
                                      child: const Text(
                                        'Hapus',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                      onPressed: () {
                                        ref
                                            .read(filesProvider.notifier)
                                            .deleteFile(filePath);
                                        Navigator.of(dialogContext).pop();
                                      },
                                    ),
                                  ],
                                );
                              },
                            );
                          }
                        },
                        itemBuilder:
                            (context) => [
                              const PopupMenuItem(
                                value: 'share',
                                child: Text('Bagikan'),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Hapus'),
                              ),
                            ],
                      ),
                    ),
                  );
                },
              ),
    );
  }
}
