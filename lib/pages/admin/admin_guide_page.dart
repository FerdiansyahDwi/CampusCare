import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../widgets/campus_pattern_background.dart';

class AdminGuidePage extends StatelessWidget {
  const AdminGuidePage({super.key});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (
        icon: Icons.inbox_rounded,
        title: '1. Pantau Laporan Masuk',
        body: 'Buka tab Dashboard untuk melihat ringkasan laporan secara real-time. Gunakan filter Semua, Pending, Diproses, atau Selesai agar prioritas penanganan lebih terarah. Saat laporan baru masuk, notifikasi sistem otomatis muncul dan langsung bisa diketuk untuk membuka detail laporan.',
      ),
      (
        icon: Icons.handyman_rounded,
        title: '2. Verifikasi & Ubah Status',
        body: 'Ketuk kartu laporan untuk melihat foto kerusakan, kategori fasilitas, lokasi ruang, dan identitas pelapor. Ubah status ke "Diproses" saat teknisi mulai menangani, lalu ke "Selesai" setelah perbaikan beres.',
      ),
      (
        icon: Icons.photo_camera_back_rounded,
        title: '3. Lampirkan Foto Bukti & Catatan',
        body: 'Tambahkan catatan singkat (misalnya komponen yang diganti) dan unggah foto bukti perbaikan sebelum menekan "Simpan & Beri Tahu Pelapor". Pelapor otomatis menerima notifikasi balasan beserta foto bukti.',
      ),
      (
        icon: Icons.qr_code_2_rounded,
        title: '4. Tambah Ruangan & Cetak Stiker QR',
        body: 'Di tab Ruangan, tekan "+ Add Room" untuk mendaftarkan kode ruangan baru (hanya huruf, angka, spasi, "-" atau "_"). Tekan "View / Print QR" lalu "Download PNG" untuk menyimpan stiker ke Galeri HP sebelum dicetak dan ditempel di pintu ruangan.',
      ),
      (
        icon: Icons.campaign_rounded,
        title: '5. Kelola Info & Pengumuman Kampus',
        body: 'Tekan ikon lonceng di kanan atas Dashboard Admin untuk membuat atau memperbarui pengumuman terkait jadwal perawatan fasilitas agar mahasiswa mengetahui informasi terbaru.',
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Panduan Petugas',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primaryTeal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: CampusPatternBackground(
        child: ListView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryTeal,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: Colors.white24,
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SOP Petugas Sarpras',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Panduan singkat tindak lanjut laporan & pengelolaan stiker QR CampusCare.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Keterangan Arti Status
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Arti Status Laporan',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildStatusLegend(
                    label: 'Pending',
                    desc: 'Laporan baru masuk dan menunggu pengecekan petugas.',
                    bg: const Color(0xFFFFF3E0),
                    fg: const Color(0xFFE65100),
                  ),
                  const SizedBox(height: 8),
                  _buildStatusLegend(
                    label: 'Diproses',
                    desc: 'Sedang diperiksa atau dikerjakan oleh teknisi.',
                    bg: const Color(0xFFE3F2FD),
                    fg: const Color(0xFF1565C0),
                  ),
                  const SizedBox(height: 8),
                  _buildStatusLegend(
                    label: 'Selesai',
                    desc: 'Fasilitas telah selesai diperbaiki dan siap digunakan.',
                    bg: const Color(0xFFE8F5E9),
                    fg: const Color(0xFF2E7D32),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Langkah Operasional',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
            ),

            ...steps.map(
              (step) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.lightTeal,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        step.icon,
                        color: AppColors.primaryTeal,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      step.title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedAlignment: Alignment.centerLeft,
                    children: [
                      Text(
                        step.body,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusLegend({
    required String label,
    required String desc,
    required Color bg,
    required Color fg,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 78,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            desc,
            style: const TextStyle(
              fontSize: 12,
              height: 1.35,
              color: AppColors.textGrey,
            ),
          ),
        ),
      ],
    );
  }
}
