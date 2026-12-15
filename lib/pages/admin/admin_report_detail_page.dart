import 'package:flutter/material.dart';
import '../../core/app_colors.dart';

class AdminReportDetailPage extends StatefulWidget {
  final Map report;

  const AdminReportDetailPage({super.key, required this.report});

  @override
  State<AdminReportDetailPage> createState() => _AdminReportDetailPageState();
}

class _AdminReportDetailPageState extends State<AdminReportDetailPage> {
  late String _selectedStatus;
  final TextEditingController _noteController = TextEditingController();
  bool _hasRepairPhoto = false;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.report['status'] ?? 'Pending';
    _noteController.text = widget.report['adminNote'] ?? '';
    _hasRepairPhoto = (widget.report['repairImageUrl'] ?? '').isNotEmpty;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _handleSaveRepair() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Simulasi Simpan: Status diubah menjadi "$_selectedStatus"',
        ),
        backgroundColor: AppColors.primaryTeal,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Detail & Tindak Lanjut',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primaryTeal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          // 1. KARTU DETAIL KERUSAKAN DARI MAHASISWA
          _buildDamageInfoCard(),
          const SizedBox(height: 18),

          // 2. KARTU KONTROL UPDATE STATUS
          _buildStatusControlCard(),
          const SizedBox(height: 18),

          // 3. KARTU UPLOAD FOTO BUKTI PERBAIKAN
          _buildRepairPhotoCard(),
          const SizedBox(height: 18),

          // 4. KARTU CATATAN TEKNISI / ADMIN
          _buildTechnicianNoteCard(),
          const SizedBox(height: 24),

          // 5. TOMBOL SIMPAN UTAMA
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _handleSaveRepair,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryTeal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text(
                'Simpan & Beri Tahu Pelapor',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDamageInfoCard() {
    final status = widget.report['status'] ?? 'Pending';
    Color badgeBg;
    Color badgeText;
    if (status == 'Diproses') {
      badgeBg = const Color(0xFFE3F2FD);
      badgeText = const Color(0xFF1565C0);
    } else if (status == 'Selesai') {
      badgeBg = const Color(0xFFE8F5E9);
      badgeText = const Color(0xFF2E7D32);
    } else {
      badgeBg = const Color(0xFFFFF3E0);
      badgeText = const Color(0xFFE65100);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Pratinjau Foto Kerusakan
          Container(
            height: 170,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.primaryTeal.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(
                  Icons.photo_camera_back_rounded,
                  size: 42,
                  color: AppColors.primaryTeal,
                ),
                SizedBox(height: 6),
                Text(
                  'Foto Bukti Kerusakan dari Pelapor',
                  style: TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Baris Ruangan & Badge Status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  widget.report['room'] ?? 'Ruangan Kampus',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryTeal,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: badgeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Kategori & Deskripsi Keluhan
          Text(
            widget.report['category'] ?? 'Fasilitas Umum',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.report['title'] ?? '-',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textDark,
              height: 1.4,
            ),
          ),
          const Divider(height: 24),

          // Info Pelapor & Waktu
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: AppColors.textGrey,
              ),
              const SizedBox(width: 6),
              Text(
                'Dilaporkan oleh ${widget.report['reporter'] ?? '-'} • ${widget.report['time'] ?? '-'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textGrey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusControlCard() {
    final statuses = ['Pending', 'Diproses', 'Selesai'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ubah Status Perbaikan',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: statuses.map((status) {
              final isSelected = _selectedStatus == status;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    onTap: () => setState(() => _selectedStatus = status),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primaryTeal
                            : AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryTeal
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color:
                                isSelected ? Colors.white : AppColors.textDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRepairPhotoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Foto Bukti Perbaikan',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              if (_hasRepairPhoto)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Terlampir',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 140,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: _hasRepairPhoto
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 38,
                        color: Color(0xFF2E7D32),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Foto bukti perbaikan siap diunggah',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 34,
                        color: AppColors.textGrey,
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Belum ada foto bukti perbaikan',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                setState(() => _hasRepairPhoto = !_hasRepairPhoto);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryTeal,
                side: const BorderSide(color: AppColors.primaryTeal),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: Text(
                _hasRepairPhoto
                    ? 'Ganti / Hapus Foto Bukti'
                    : 'Ambil / Pilih Foto Bukti',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTechnicianNoteCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Catatan Petugas Sarpras',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText:
                  'Contoh: Kapasitor AC sudah diganti dan suhu ruangan kembali normal...',
              hintStyle: const TextStyle(fontSize: 12.5),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}