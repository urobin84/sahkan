import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahkan/features/uploader/presentation/uploader_screen.dart';
import 'package:sahkan/features/settings/presentation/settings_screen.dart';
import 'package:sahkan/features/files/presentation/files_provider.dart';
import 'package:sahkan/features/files/presentation/file_list_screen.dart';

final selectedPageIndexProvider = StateProvider<int>((ref) => 0);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Memuat daftar file saat aplikasi dimulai
    ref.read(filesProvider.notifier).loadFiles();
  }

  final List<Widget> _pages = const [
    UploaderScreen(),
    FileListScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedPageIndex = ref.watch(selectedPageIndexProvider);

    return Scaffold(
      body: _pages[selectedPageIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedPageIndex,
        onTap: (index) {
          ref.read(selectedPageIndexProvider.notifier).state = index;
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.upload_file),
            label: 'Unggah',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list_alt),
            label: 'File Saya',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}
