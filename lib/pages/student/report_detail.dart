import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/notification_service.dart';
import '../../services/offline_report_service.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/success_report_dialog.dart';

import 'package:image_picker/image_picker.dart';

import '../../services/cloudinary_service.dart';

class ReportDetailPage extends StatefulWidget {
  final ReportModel report;
  final bool isReadOnly;

  const ReportDetailPage({
    super.key,
    required this.report,
    this.isReadOnly = false,
  });

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  final _reportService = ReportService();
  final _offlineService = OfflineReportService.instance;
  final _cloudinaryService = CloudinaryService();
  late ReportModel _currentReport;
  bool _isProcessing = false;
  String _loadingMessage = 'Memproses...';

  @override
  void initState() {
    super.initState();
    _currentReport = widget.report;
  }

  void _showFloatingSnack(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: backgroundColor,
        ),
      );
  }

  void _showPhotoPreview({String? imageUrl, String? localPath}) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: InteractiveViewer(
                child: localPath != null && localPath.isNotEmpty
                    ? Image.file(
                        File(localPath),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => _buildPreviewError(),
                      )
                    : Image.network(
                        imageUrl ?? '',
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => _buildPreviewError(),
                      ),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const CircleAvatar(
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewError() {
    return Container(
      color: Colors.black54,
      padding: const EdgeInsets.all(24),
      child: const Text(
        'Gagal memuat foto (periksa koneksi internet).',
        style: TextStyle(color: Colors.white),
      ),
    );
  }

  Future<void> _showEditDialog() async {
    final result = await showDialog<({String title, File? newImage})>(
      context: context,
      builder: (_) => _EditReportDialog(
        initialText: _currentReport.title,
        currentImageUrl: _currentReport.imageUrl,
        currentLocalPath: _currentReport.localImagePath,
      ),
    );

    if (result == null) return;
    final titleChanged = result.title != _currentReport.title;
    final imageChanged = result.newImage != null;
    if (!titleChanged && !imageChanged) return;

    final isOffline = _currentReport.isOfflinePending;
    setState(() {
      _isProcessing = true;
      _loadingMessage = imageChanged
          ? 'Memperbarui foto & keluhan...'
          : 'Menyimpan perubahan...';
    });

    try {
      if (isOffline) {
        await _offlineService.updateOfflineReport(
          reportId: _currentReport.id,
          newTitle: result.title,
          newImageFile: result.newImage,
        );
        final updatedLocal = await _offlineService.getPendingReportById(
          _currentReport.id,
        );
        if (!mounted) return;
        setState(() {
          _currentReport =
              updatedLocal ?? _currentReport.copyWith(title: result.title);
          _isProcessing = false;
        });
      } else {
        String? uploadedUrl;
        if (result.newImage != null) {
          uploadedUrl = await _cloudinaryService.uploadImage(result.newImage!);
        }

        await _reportService
            .updateReport(
              reportId: _currentReport.id,
              newTitle: result.title,
              newImageUrl: uploadedUrl,
            )
            .timeout(const Duration(seconds: 12));

        try {
          final uid =
              FirebaseAuth.instance.currentUser?.uid ?? _currentReport.userId;
          if (uid.isNotEmpty) {
            await NotificationService()
                .addNotification(
                  userId: uid,
                  reportId: _currentReport.id,
                  title: 'Laporan Diperbarui',
                  message: imageChanged
                      ? 'Foto dan deskripsi laporan di ${_currentReport.roomName} telah diperbarui.'
                      : 'Deskripsi laporan di ${_currentReport.roomName} diubah menjadi "${result.title}".',
                  type: 'edit',
                )
                .timeout(const Duration(seconds: 5));
          }
        } catch (_) {}

        if (!mounted) return;
        setState(() {
          _currentReport = _currentReport.copyWith(
            title: result.title,
            imageUrl: uploadedUrl ?? _currentReport.imageUrl,
          );
          _isProcessing = false;
        });
      }

      await SuccessReportDialog.show(
        context,
        title: 'Laporan Diperbarui',
        message: imageChanged
            ? 'Foto bukti dan deskripsi keluhan berhasil diperbarui.'
            : 'Deskripsi keluhan berhasil diubah menjadi "${result.title}".',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showFloatingSnack(
        'Gagal memperbarui laporan: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _confirmDelete() async {
    final isOffline = _currentReport.isOfflinePending;
    final deletedTitle = _currentReport.title;
    final deletedRoom = _currentReport.roomName;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isOffline ? 'Hapus Laporan Offline?' : 'Hapus Laporan?'),
        content: Text(
          isOffline
              ? 'Laporan ini belum terkirim dan akan dihapus dari antrean lokal HP kamu.'
              : 'Laporan kerusakan ini akan dibatalkan dan dihapus permanen dari sistem.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Menghapus laporan...';
    });

    try {
      if (isOffline) {
        await _offlineService.deleteOfflineReport(_currentReport.id);
      } else {
        await _reportService
            .deleteReport(_currentReport.id)
            .timeout(const Duration(seconds: 12));

        // Kirim notifikasi sistem & riwayat notif (tanpa reportId agar tidak tertaut ke doc terhapus)
        try {
          final uid =
              FirebaseAuth.instance.currentUser?.uid ?? _currentReport.userId;
          if (uid.isNotEmpty) {
            await NotificationService()
                .addNotification(
                  userId: uid,
                  reportId: '',
                  title: 'Laporan Dihapus',
                  message:
                      'Laporan "$deletedTitle" di $deletedRoom berhasil dihapus.',
                  type: 'delete',
                )
                .timeout(const Duration(seconds: 5));
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() => _isProcessing = false);

      await SuccessReportDialog.show(
        context,
        title: isOffline ? 'Laporan Offline Dihapus' : 'Laporan Dihapus',
        message: isOffline
            ? 'Laporan "$deletedTitle" berhasil dihapus dari antrean offline.'
            : 'Laporan "$deletedTitle" berhasil dibatalkan dan dihapus permanen.',
      );

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showFloatingSnack(
        'Gagal menghapus laporan: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _retrySyncNow() async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Mengirim laporan ke server...';
    });

    try {
      final hasNet = await _offlineService.hasInternetConnection();
      if (!hasNet) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        _showFloatingSnack('Masih belum ada koneksi internet.');
        return;
      }

      await _offlineService.syncPendingReports();
      final stillPending = await _offlineService.getPendingReportById(
        _currentReport.id,
      );
      if (!mounted) return;

      setState(() => _isProcessing = false);

      if (stillPending == null) {
        setState(() {
          _currentReport = _currentReport.copyWith(
            status: 'Pending',
            isOfflinePending: false,
            syncStatus: 'synced',
            syncError: '',
          );
        });
        await SuccessReportDialog.show(
          context,
          title: 'Laporan Terkirim',
          message:
              'Laporan offline "${_currentReport.title}" berhasil dikirim ke server.',
        );
      } else {
        setState(() => _currentReport = stillPending);
        _showFloatingSnack(
          stillPending.syncError.isNotEmpty
              ? stillPending.syncError
              : 'Pengiriman belum selesai. Coba lagi sebentar.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showFloatingSnack('Gagal mengirim ulang: $e');
    }
  }

  Widget _buildDamageImage(ReportModel report) {
    final hasLocalFile =
        report.localImagePath.isNotEmpty &&
        File(report.localImagePath).existsSync();

    if (hasLocalFile) {
      return GestureDetector(
        onTap: () => _showPhotoPreview(localPath: report.localImagePath),
        child: Image.file(
          File(report.localImagePath),
          height: 220,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildImagePlaceholder(),
        ),
      );
    }

    if (report.imageUrl.isNotEmpty) {
      return GestureDetector(
        onTap: () => _showPhotoPreview(imageUrl: report.imageUrl),
        child: Image.network(
          report.imageUrl,
          height: 220,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildImagePlaceholder(
            message: 'Gagal memuat foto (mungkin sedang offline)',
          ),
        ),
      );
    }

    return _buildImagePlaceholder();
  }

  @override
  Widget build(BuildContext context) {
    final report = _currentReport;
    final bool isOfflinePending = report.isOfflinePending;
    final bool isPending = report.status == 'Pending';

    Color statusColor;
    if (isOfflinePending) {
      statusColor = report.syncStatus == 'failed'
          ? Colors.red.shade700
          : const Color(0xFF455A64);
    } else {
      switch (report.status.trim().toLowerCase()) {
        case 'diproses':
          statusColor = Colors.blue.shade700;
          break;
        case 'selesai':
          statusColor = Colors.green;
          break;
        default:
          statusColor = Colors.amber.shade700;
      }
    }

    return CampusCareLoadingOverlay(
      isLoading: _isProcessing,
      message: _loadingMessage,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Detail Laporan'),
          backgroundColor: AppColors.primaryTeal,
          foregroundColor: Colors.white,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Foto Bukti Kerusakan (ketuk untuk zoom fullscreen)
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: _buildDamageImage(report),
              ),
              const SizedBox(height: 18),

              // Banner status offline bila belum terkirim (tetap aktif meski dari Riwayat)
              if (isOfflinePending) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFFD54F)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            report.syncStatus == 'failed'
                                ? Icons.error_outline_rounded
                                : Icons.cloud_off_rounded,
                            color: const Color(0xFFE65100),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Laporan Belum Terkirim',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: Color(0xFF7B3F00),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        report.syncError.isNotEmpty ? report.syncError : 'Laporan tersimpan di HP ini dan akan dikirim otomatis begitu koneksi internet tersedia.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF795548),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 38,
                        child: ElevatedButton.icon(
                          onPressed: _isProcessing ? null : _retrySyncNow,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryTeal,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.sync_rounded, size: 17),
                          label: const Text(
                            'Kirim Ulang Sekarang',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 2. Kartu Informasi Ruangan, Status & Keluhan
              Container(
                padding: const EdgeInsets.all(18),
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
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryTeal.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${report.roomName} (${report.roomCode})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryTeal,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            report.status,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Kategori: ${report.category}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      report.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const Divider(height: 24),
                    Text(
                      report.nim.isNotEmpty
                          ? 'Pelapor: ${report.userName} (${report.nim})'
                          : 'Pelapor: ${report.userName}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Bukti Perbaikan Admin (Muncul jika sudah Selesai / ada catatan)
              if (report.status == 'Selesai' ||
                  report.repairImageUrl.isNotEmpty ||
                  report.adminNote.isNotEmpty) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.green.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            color: Colors.green,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Tindak Lanjut & Bukti Perbaikan',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                      if (report.adminNote.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          report.adminNote,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textDark,
                          ),
                        ),
                      ],
                      if (report.repairImageUrl.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => _showPhotoPreview(
                            imageUrl: report.repairImageUrl,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              report.repairImageUrl,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _buildImagePlaceholder(
                                message: 'Gagal memuat foto perbaikan',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // 4. Tombol Aksi Mahasiswa
              if (widget.isReadOnly) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.visibility_outlined,
                        color: AppColors.textGrey,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          (isOfflinePending || isPending)
                              ? 'Mode riwayat (hanya lihat). Untuk mengedit keluhan, buka dari halaman Home. Untuk menghapus, gunakan menu Pilih / Hapus Semua di halaman Riwayat.'
                              : 'Mode riwayat (hanya lihat). Laporan berstatus "${report.status}" tidak dapat diubah.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (isOfflinePending || isPending) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isProcessing ? null : _showEditDialog,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryTeal,
                          side: const BorderSide(color: AppColors.primaryTeal),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Keluhan'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isProcessing ? null : _confirmDelete,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        color: AppColors.textGrey,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Laporan sudah berstatus "${report.status}" sehingga tidak dapat diubah atau dihapus.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImagePlaceholder({String message = 'Tidak ada lampiran foto'}) {
    return Container(
      height: 180,
      color: Colors.grey.shade200,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.image_not_supported_outlined,
            size: 42,
            color: AppColors.textGrey,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
          ),
        ],
      ),
    );
  }
}

class _EditReportDialog extends StatefulWidget {
  final String initialText;
  final String currentImageUrl;
  final String currentLocalPath;

  const _EditReportDialog({
    required this.initialText,
    required this.currentImageUrl,
    required this.currentLocalPath,
  });

  @override
  State<_EditReportDialog> createState() => _EditReportDialogState();
}

class _EditReportDialogState extends State<_EditReportDialog> {
  late final TextEditingController _controller;
  final _picker = ImagePicker();
  File? _pickedImage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 75,
      maxWidth: 1280,
    );
    if (picked != null && mounted) {
      setState(() => _pickedImage = File(picked.path));
    }
  }

  Widget _buildPreview() {
    if (_pickedImage != null) {
      return Image.file(_pickedImage!, fit: BoxFit.cover);
    }
    if (widget.currentLocalPath.isNotEmpty &&
        File(widget.currentLocalPath).existsSync()) {
      return Image.file(File(widget.currentLocalPath), fit: BoxFit.cover);
    }
    if (widget.currentImageUrl.isNotEmpty) {
      return Image.network(widget.currentImageUrl, fit: BoxFit.cover);
    }
    return const Center(
      child: Icon(Icons.image_outlined, color: AppColors.textGrey, size: 32),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Laporan'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 130,
                color: Colors.grey.shade200,
                child: _buildPreview(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: const Text('Kamera', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 16),
                    label: const Text('Galeri', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Masukkan detail kerusakan...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            final text = _controller.text.trim();
            if (text.isNotEmpty) {
              Navigator.pop(context, (title: text, newImage: _pickedImage));
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryTeal,
            foregroundColor: Colors.white,
          ),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
