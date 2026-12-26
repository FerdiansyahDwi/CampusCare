import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/cloudinary_service.dart';
import '../../services/realtime_notification_watcher.dart';
import '../../services/report_service.dart';
import '../../widgets/success_report_dialog.dart';

class AdminReportDetailPage extends StatefulWidget {
  final ReportModel report;

  const AdminReportDetailPage({super.key, required this.report});

  @override
  State<AdminReportDetailPage> createState() => _AdminReportDetailPageState();
}

class _AdminReportDetailPageState extends State<AdminReportDetailPage> {
  final CloudinaryService _cloudinaryService = CloudinaryService();
  final ReportService _reportService = ReportService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _noteController = TextEditingController();

  late String _selectedStatus;
  late String _existingRepairImageUrl;
  File? _selectedRepairImage;
  bool _isSaving = false;
  String _loadingText = 'Menyimpan...';

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.report.status;
    _noteController.text = widget.report.adminNote;
    _existingRepairImageUrl = widget.report.repairImageUrl;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day} ${months[date.month - 1]} ${date.year}, $hour:$minute WIB';
  }

  Future<void> _pickRepairImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1280,
      );
      if (picked != null) {
        setState(() => _selectedRepairImage = File(picked.path));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih Foto Bukti Perbaikan',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: AppColors.primaryTeal,
                  ),
                ),
                title: const Text('Ambil Foto dari Kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickRepairImage(ImageSource.camera);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    color: AppColors.primaryTeal,
                  ),
                ),
                title: const Text('Pilih dari Galeri / File'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickRepairImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSaveRepair() async {
    setState(() {
      _isSaving = true;
      _loadingText = _selectedRepairImage != null
          ? 'Mengunggah foto...'
          : 'Menyimpan...';
    });

    try {
      String repairImageUrl = _existingRepairImageUrl;
      if (_selectedRepairImage != null) {
        repairImageUrl = await _cloudinaryService.uploadImage(
          _selectedRepairImage!,
        );
        if (!mounted) return;
        setState(() => _loadingText = 'Menyimpan perubahan...');
      }

      await _reportService.updateReportStatus(
        reportId: widget.report.id,
        newStatus: _selectedStatus,
        repairImageUrl: repairImageUrl,
        adminNote: _noteController.text.trim(),
      );

      // Kirim notifikasi balasan ke Firestore agar muncul di halaman Notifikasi
      // & memicu notif sistem di HP pelapor
      await RealtimeNotificationWatcher.sendAdminReplyNotification(
        userId: widget.report.userId,
        reportId: widget.report.id,
        reportTitle: widget.report.title,
        roomName: widget.report.roomName.isNotEmpty
            ? widget.report.roomName
            : 'Ruang ${widget.report.roomCode}',
        newStatus: _selectedStatus,
        adminNote: _noteController.text.trim(),
        adminPhotoUrl: repairImageUrl,
      );

      if (!mounted) return;
      await SuccessReportDialog.show(
        context,
        title: 'Status Berhasil Diperbarui!',
        message:
            'Laporan "${widget.report.title}" diubah menjadi "$_selectedStatus" dan notifikasi telah dikirim ke pelapor.',
        autoCloseDuration: const Duration(milliseconds: 2000),
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan perubahan: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          _buildDamageInfoCard(),
          const SizedBox(height: 18),
          _buildStatusControlCard(),
          const SizedBox(height: 18),
          _buildRepairPhotoCard(),
          const SizedBox(height: 18),
          _buildTechnicianNoteCard(),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _handleSaveRepair,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryTeal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                _isSaving ? _loadingText : 'Simpan & Beri Tahu Pelapor',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDamageInfoCard() {
    final status = widget.report.status;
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

    final roomTitle = widget.report.roomName.isNotEmpty
        ? '${widget.report.roomCode} • ${widget.report.roomName}'
        : widget.report.roomCode;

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
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: widget.report.imageUrl.isNotEmpty
                ? Image.network(
                    widget.report.imageUrl,
                    height: 185,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        _buildPhotoPlaceholder('Gagal memuat foto kerusakan'),
                  )
                : _buildPhotoPlaceholder(
                    'Tidak ada lampiran foto dari pelapor',
                  ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  roomTitle.isNotEmpty ? roomTitle : 'Ruangan Kampus',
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
          Text(
            widget.report.category,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.report.title,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textDark,
              height: 1.4,
            ),
          ),
          const Divider(height: 24),
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: AppColors.textGrey,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${widget.report.userName} (${widget.report.nim}) • ${_formatDate(widget.report.createdAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textGrey,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoPlaceholder(String label) {
    return Container(
      height: 165,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.primaryTeal.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.photo_camera_back_rounded,
            size: 40,
            color: AppColors.primaryTeal,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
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
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedStatus = status),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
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
                            color: isSelected
                                ? Colors.white
                                : AppColors.textDark,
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
    final hasNewPhoto = _selectedRepairImage != null;
    final hasExistingPhoto = _existingRepairImageUrl.isNotEmpty;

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
              if (hasNewPhoto || hasExistingPhoto)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: hasNewPhoto
                        ? const Color(0xFFFFF3E0)
                        : const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    hasNewPhoto ? 'Siap Diunggah' : 'Terlampir',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: hasNewPhoto
                          ? const Color(0xFFE65100)
                          : const Color(0xFF2E7D32),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasNewPhoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(
                _selectedRepairImage!,
                height: 185,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _isSaving
                      ? null
                      : () => setState(() => _selectedRepairImage = null),
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Batal'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                TextButton.icon(
                  onPressed: _isSaving ? null : _showImageSourceSheet,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Ganti Foto'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryTeal,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ] else if (hasExistingPhoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                _existingRepairImageUrl,
                height: 185,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    _buildPhotoPlaceholder('Gagal memuat foto bukti perbaikan'),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _isSaving ? null : _showImageSourceSheet,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Ganti Foto'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryTeal,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ] else
            InkWell(
              onTap: _isSaving ? null : _showImageSourceSheet,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primaryTeal.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3F2F0),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.add_a_photo_rounded,
                        size: 26,
                        color: AppColors.primaryTeal,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ambil Foto atau Pilih Galeri',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Foto bukti akan otomatis tersimpan di Cloudinary',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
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
              hintText: 'Contoh: Kapasitor AC sudah diganti dan suhu ruangan kembali normal...',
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
