import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/info_service.dart';

class AdminInfoPage extends StatelessWidget {
  const AdminInfoPage({super.key});

  void _showAddInfoDialog(BuildContext context, InfoService infoService) {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Info / Pengumuman'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Judul Info',
                hintText: 'Contoh: Jadwal Perbaikan AC Gedung A',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: contentCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Isi Berita / Informasi',
                hintText: 'Tuliskan detail informasi untuk mahasiswa...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryTeal,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty ||
                  contentCtrl.text.trim().isEmpty) return;
              await infoService.addInfo(
                title: titleCtrl.text,
                content: contentCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Terbitkan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final infoService = InfoService();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Kelola Info Kampus'),
        backgroundColor: AppColors.primaryTeal,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddInfoDialog(context, infoService),
        backgroundColor: AppColors.primaryTeal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Info'),
      ),
      body: StreamBuilder<List<CampusInfoModel>>(
        stream: infoService.streamInfos(),
        builder: (context, snapshot) {
          final infos = snapshot.data ?? [];
          if (infos.isEmpty) {
            return const Center(
              child: Text(
                'Belum ada info atau pengumuman',
                style: TextStyle(color: AppColors.textGrey),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: infos.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final info = infos[index];
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            info.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.redAccent,
                            size: 20,
                          ),
                          onPressed: () => infoService.deleteInfo(info.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      info.content,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}