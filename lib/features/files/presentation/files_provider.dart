import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Provider yang akan digunakan untuk mengelola daftar file
final filesProvider = StateNotifierProvider<FilesNotifier, List<String>>((ref) {
  return FilesNotifier();
});

// StateNotifier untuk mengelola daftar file dan menyimpannya
class FilesNotifier extends StateNotifier<List<String>> {
  FilesNotifier() : super([]);

  // Fungsi untuk memuat daftar file dari shared preferences
  Future<void> loadFiles() async {
    final prefs = await SharedPreferences.getInstance();
    final fileList = prefs.getStringList('signed_pdfs') ?? [];
    state = fileList;
  }

  // Fungsi untuk menambahkan file baru ke daftar dan menyimpannya
  Future<void> addFile(String filePath) async {
    final prefs = await SharedPreferences.getInstance();
    final updatedList = [...state, filePath];
    state = updatedList;
    await prefs.setStringList('signed_pdfs', updatedList);
  }

  // Fungsi untuk menghapus file dari daftar dan dari penyimpanan
  Future<void> deleteFile(String filePath) async {
    try {
      // Hapus file dari penyimpanan perangkat
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
      // Hapus path file dari state dan SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final updatedList = state.where((path) => path != filePath).toList();
      state = updatedList;
      await prefs.setStringList('signed_pdfs', updatedList);
    } catch (e) {
      // Secara opsional, tangani atau catat kesalahan jika penghapusan file gagal
    }
  }
}
