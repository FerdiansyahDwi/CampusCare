import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/cloudinary_service.dart';
import '../../services/notification_service.dart';
import '../../services/offline_report_service.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/success_report_dialog.dart';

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

  late final Stream<ReportModel?> _remoteReportStream;
  late final Stream<List<ReportModel>> _localPendingStream;
  late ReportModel _currentReport;

  bool _isProcessing = false;
  bool _deletedBySelf = false;
  String _loadingMessage = 'Memproses...';

  @override
  void initState() {
    super.initState();
    _currentReport = widget.report;
    _remoteReportStream = _reportService.streamReportById(widget.report.id);
    final uid = FirebaseAuth.instance.currentUser?.uid ?? widget.report.userId;
    _localPendingStream = _offlineService.watchPendingReports(uid);
  }

  String _formatDateTime(DateTime date) {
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
    final dd = date.day.toString().padLeft(2, '0');
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '$dd ${months[date.month - 1]} ${date.year}, $hh.$mm WIB';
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

  Future<void> _showEditDialog(ReportModel report) async {
    final result = await showDialog<({String title, File? newImage})>(
      context: context,
      builder: (_) => _EditReportDialog(
        initialText: report.title,
        currentImageUrl: report.imageUrl,
        currentLocalPath: report.localImagePath,
      ),
    );

    if (result == null) return;
    final titleChanged = result.title != report.title;
    final imageChanged = result.newImage != null;
    if (!titleChanged && !imageChanged) return;

    final isOffline = report.isOfflinePending;
    setState(() {
      _isProcessing = true;
      _loadingMessage = imageChanged
          ? 'Memperbarui foto & keluhan...'
          : 'Menyimpan perubahan...';
    });

    try {
      if (isOffline) {
        await _offlineService.updateOfflineReport(
          reportId: report.id,
          newTitle: result.title,
          newImageFile: result.newImage,
        );
        final updatedLocal = await _offlineService.getPendingReportById(
          report.id,
        );
        if (!mounted) return;
        setState(() {
          _currentReport = updatedLocal ?? report.copyWith(title: result.title);
          _isProcessing = false;
        });
      } else {
        // Validasi status terbaru di Firestore (cegah edit bila admin sudah memproses)
        final latest = await _reportService
            .getReportById(report.id)
            .timeout(const Duration(seconds: 8));
        if (latest == null) {
          if (!mounted) return;
          setState(() => _isProcessing = false);
          _showFloatingSnack(
            'Laporan sudah tidak tersedia atau telah dihapus.',
            backgroundColor: Colors.orange.shade800,
          );
          return;
        }
        if (latest.status != 'Pending') {
          if (!mounted) return;
          setState(() {
            _currentReport = latest;
            _isProcessing = false;
          });
          _showFloatingSnack(
            'Laporan sudah berstatus "${latest.status}" sehingga tidak dapat diubah.',
            backgroundColor: Colors.orange.shade800,
          );
          return;
        }

        String? uploadedUrl;
        if (result.newImage != null) {
          uploadedUrl = await _cloudinaryService.uploadImage(result.newImage!);
        }

        await _reportService
            .updateReport(
              reportId: report.id,
              newTitle: result.title,
              newImageUrl: uploadedUrl,
            )
            .timeout(const Duration(seconds: 12));

        try {
          final uid = FirebaseAuth.instance.currentUser?.uid ?? report.userId;
          if (uid.isNotEmpty) {
            await NotificationService()
                .addNotification(
                  userId: uid,
                  reportId: report.id,
                  title: 'Laporan Diperbarui',
                  message: imageChanged
                      ? 'Foto dan deskripsi laporan di ${report.roomName} telah diperbarui.'
                      : 'Deskripsi laporan di ${report.roomName} diubah menjadi "${result.title}".',
                  type: 'edit',
                )
                .timeout(const Duration(seconds: 5));
          }
        } catch (_) {}

        if (!mounted) return;
        setState(() {
          _currentReport = latest.copyWith(
            title: result.title,
            imageUrl: uploadedUrl ?? latest.imageUrl,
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

  Future<void> _confirmDelete(ReportModel report) async {
    final isOffline = report.isOfflinePending;
    final deletedTitle = report.title;
    final deletedRoom = report.roomName;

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
        _deletedBySelf = true;
        await _offlineService.deleteOfflineReport(report.id);
      } else {
        // Validasi status terbaru sebelum hapus
        final latest = await _reportService
            .getReportById(report.id)
            .timeout(const Duration(seconds: 8));
        if (latest == null) {
          if (!mounted) return;
          setState(() => _isProcessing = false);
          _showFloatingSnack(
            'Laporan sudah tidak tersedia atau telah dihapus.',
          );
          Navigator.pop(context);
          return;
        }
        if (latest.status != 'Pending') {
          if (!mounted) return;
          setState(() {
            _currentReport = latest;
            _isProcessing = false;
          });
          _showFloatingSnack(
            'Laporan sudah berstatus "${latest.status}" sehingga tidak dapat dihapus.',
            backgroundColor: Colors.orange.shade800,
          );
          return;
        }

        _deletedBySelf = true;
        await _reportService
            .deleteReport(report.id)
            .timeout(const Duration(seconds: 12));

        try {
          final uid = FirebaseAuth.instance.currentUser?.uid ?? report.userId;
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
      _deletedBySelf = false;
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showFloatingSnack(
        'Gagal menghapus laporan: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _retrySyncNow(ReportModel report) async {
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
        report.id,
      );
      if (!mounted) return;

      setState(() => _isProcessing = false);

      if (stillPending == null) {
        await SuccessReportDialog.show(
          context,
          title: 'Laporan Terkirim',
          message:
              'Laporan offline "${report.title}" berhasil dikirim ke server.',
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

  Widget _buildDeletedState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.delete_outline_rounded,
              size: 56,
              color: Colors.grey.shade500,
            ),
            const SizedBox(height: 12),
            const Text(
              'Laporan Tidak Tersedia',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Laporan ini telah dihapus atau tidak lagi tersimpan di server.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textGrey),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryTeal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailBody(ReportModel report) {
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
        case 'ditolak':
          statusColor = Colors.red.shade700;
          break;
        default:
          statusColor = Colors.amber.shade700;
      }
    }

    final bool showFollowUpCard =
        report.status == 'Diproses' ||
        report.status == 'Selesai' ||
        report.status == 'Ditolak' ||
        report.repairImageUrl.isNotEmpty ||
        report.adminNote.isNotEmpty ||
        report.handledByName.isNotEmpty;

    final Color followUpAccent = report.status == 'Selesai'
        ? Colors.green
        : report.status == 'Diproses'
        ? Colors.blue.shade700
        : report.status == 'Ditolak'
        ? Colors.red.shade700
        : Colors.amber.shade800;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: _buildDamageImage(report),
          ),
          const SizedBox(height: 18),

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
                      onPressed: _isProcessing
                          ? null
                          : () => _retrySyncNow(report),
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

          // Kartu Informasi Ruangan, Status & Keluhan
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
                          color: AppColors.primaryTeal.withValues(alpha: 0.1),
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
                const SizedBox(height: 4),
                Text(
                  'Dilaporkan: ${_formatDateTime(report.createdAt)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),

          // Kartu Tindak Lanjut & Identitas Petugas/Admin
          if (showFollowUpCard) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: followUpAccent.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        report.status == 'Selesai'
                            ? Icons.verified_rounded
                            : report.status == 'Diproses'
                            ? Icons.handyman_rounded
                            : report.status == 'Ditolak'
                            ? Icons.cancel_outlined
                            : Icons.update_rounded,
                        color: followUpAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Tindak Lanjut & Bukti Perbaikan',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                  if (report.handledByName.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: followUpAccent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.admin_panel_settings_rounded,
                            size: 20,
                            color: followUpAccent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ditangani oleh: ${report.handledByName}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  report.updatedAt != null
                                      ? '${report.handledByRole.isNotEmpty ? report.handledByRole : 'Admin Sarpras'} • Diperbarui ${_formatDateTime(report.updatedAt!)}'
                                      : (report.handledByRole.isNotEmpty
                                            ? report.handledByRole
                                            : 'Admin Sarpras'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (report.adminNote.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Catatan Petugas:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textGrey,
                      ),
                    ),
                    const SizedBox(height: 4),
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
                      onTap: () =>
                          _showPhotoPreview(imageUrl: report.repairImageUrl),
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

          // Tombol Aksi Mahasiswa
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
                          ? 'Mode riwayat (hanya lihat). Anda hanya dapat melihat detail laporan tanpa mengubah atau menghapus.'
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
                    onPressed: _isProcessing
                        ? null
                        : () => _showEditDialog(report),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryTeal,
                      side: const BorderSide(color: AppColors.primaryTeal),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit Laporan'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () => _confirmDelete(report),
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
    );
  }

  @override
  Widget build(BuildContext context) {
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
        body: StreamBuilder<ReportModel?>(
          stream: _remoteReportStream,
          builder: (context, remoteSnap) {
            return StreamBuilder<List<ReportModel>>(
              stream: _localPendingStream,
              builder: (context, localSnap) {
                ReportModel? localMatch;
                for (final item in (localSnap.data ?? const <ReportModel>[])) {
                  if (item.id == widget.report.id) {
                    localMatch = item;
                    break;
                  }
                }

                final remoteReport = remoteSnap.data;
                final bool remoteConfirmedDeleted =
                    !widget.report.isOfflinePending &&
                    !_currentReport.isOfflinePending &&
                    remoteSnap.connectionState == ConnectionState.active &&
                    !remoteSnap.hasError &&
                    remoteReport == null &&
                    localMatch == null &&
                    !_deletedBySelf &&
                    !_isProcessing;

                if (remoteConfirmedDeleted) {
                  return _buildDeletedState();
                }

                final ReportModel activeReport =
                    remoteReport ?? localMatch ?? _currentReport;
                _currentReport = activeReport;

                return _buildDetailBody(activeReport);
              },
            );
          },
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
