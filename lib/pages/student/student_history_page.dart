import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/report_model.dart';
import '../../services/offline_report_service.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/campus_refresh_wrapper.dart';
import '../../widgets/student/dashboard_header.dart';
import '../../widgets/success_report_dialog.dart';
import 'notifications_page.dart';
import 'report_detail.dart';
import 'student_profile_page.dart';

class StudentHistoryPage extends StatefulWidget {
  final VoidCallback? onProfileTap;
  const StudentHistoryPage({super.key, this.onProfileTap});

  @override
  State<StudentHistoryPage> createState() => _StudentHistoryPageState();
}

class _StudentHistoryPageState extends State<StudentHistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  final ReportService _reportService = ReportService();
  final OfflineReportService _offlineService = OfflineReportService.instance;
  late final Stream<List<ReportModel>> _reportsStream;

  String _selectedStatus = 'Semua';
  bool _isSyncingManual = false;
  bool _isSelectionMode = false;
  bool _isDeleting = false;
  String _loadingMessage = 'Menghapus laporan...';
  final Set<String> _selectedIds = {};

  final List<String> _filters = [
    'Semua',
    'Belum Terkirim',
    'Pending',
    'Diproses',
    'Selesai',
  ];

  @override
  void initState() {
    super.initState();
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _reportsStream = _reportService.streamUserReports(currentUid);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showFloatingSnack(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          backgroundColor: backgroundColor,
        ),
      );
  }

  Future<void> _handleRefresh() async {
    final results = await Future.wait([
      _offlineService.syncPendingReports(),
      Future<void>.delayed(const Duration(milliseconds: 500)),
    ]);
    final synced = results.first as int;
    if (!mounted || synced <= 0) return;
    await SuccessReportDialog.show(
      context,
      title: 'Sinkronisasi Berhasil',
      message: '$synced laporan offline berhasil dikirim ke server.',
    );
  }

  Future<void> _syncNow() async {
    if (_isSyncingManual) return;
    setState(() => _isSyncingManual = true);
    try {
      final hasNet = await _offlineService.hasInternetConnection();
      if (!hasNet) {
        _showFloatingSnack('Masih offline. Periksa koneksi internet kamu.');
        return;
      }

      final synced = await _offlineService.syncPendingReports();
      if (!mounted) return;
      if (synced > 0) {
        await SuccessReportDialog.show(
          context,
          title: 'Sinkronisasi Berhasil',
          message: '$synced laporan offline berhasil dikirim ke server.',
        );
      } else {
        _showFloatingSnack('Belum ada laporan yang berhasil dikirim.');
      }
    } finally {
      if (mounted) setState(() => _isSyncingManual = false);
    }
  }

  void _enterSelectionMode([String? initialReportId]) {
    setState(() {
      _isSelectionMode = true;
      if (initialReportId != null) {
        _selectedIds.add(initialReportId);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelect(String reportId) {
    setState(() {
      if (_selectedIds.contains(reportId)) {
        _selectedIds.remove(reportId);
      } else {
        _selectedIds.add(reportId);
      }
    });
  }

  void _toggleSelectAll(List<ReportModel> visibleReports) {
    final visibleIds = visibleReports.map((r) => r.id).toSet();
    final allSelected =
        visibleIds.isNotEmpty && _selectedIds.containsAll(visibleIds);

    setState(() {
      if (allSelected) {
        _selectedIds.removeAll(visibleIds);
      } else {
        _selectedIds.addAll(visibleIds);
      }
    });
  }

  Future<void> _confirmDeleteReports(
    List<ReportModel> targets, {
    required bool isDeleteAll,
  }) async {
    if (targets.isEmpty || _isDeleting) return;

    final activeCount = targets
        .where((r) => r.status == 'Pending' || r.status == 'Diproses')
        .length;

    final String warningExtra = activeCount > 0
        ? '\n\nCatatan: terdapat $activeCount laporan berstatus Pending/Diproses. Jika dihapus, laporan tersebut juga akan hilang dari sistem admin.'
        : '';

    final String contentText = isDeleteAll
        ? 'Sebanyak ${targets.length} laporan yang sedang tampil akan dihapus permanen.$warningExtra'
        : 'Sebanyak ${targets.length} laporan terpilih akan dihapus permanen.$warningExtra';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isDeleteAll
              ? 'Hapus Semua Laporan?'
              : 'Hapus ${targets.length} Laporan?',
        ),
        content: Text(contentText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    await _deleteReports(targets);
  }

  Future<void> _deleteReports(List<ReportModel> targets) async {
    if (targets.isEmpty || _isDeleting) return;

    final offlineTargets = targets.where((r) => r.isOfflinePending).toList();
    final remoteTargets = targets.where((r) => !r.isOfflinePending).toList();

    setState(() {
      _isDeleting = true;
      _loadingMessage = 'Menghapus ${targets.length} laporan...';
    });

    try {
      if (remoteTargets.isNotEmpty) {
        final hasNet = await _offlineService.hasInternetConnection();
        if (!hasNet) {
          if (!mounted) return;
          setState(() => _isDeleting = false);
          _showFloatingSnack(
            'Tidak ada internet. Laporan yang sudah terkirim butuh koneksi internet untuk dihapus.',
            backgroundColor: Colors.orange.shade800,
          );
          return;
        }
      }

      for (final item in offlineTargets) {
        await _offlineService.deleteOfflineReport(item.id);
      }

      const chunkSize = 450;
      for (var i = 0; i < remoteTargets.length; i += chunkSize) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (i + chunkSize < remoteTargets.length)
            ? i + chunkSize
            : remoteTargets.length;
        for (var j = i; j < end; j++) {
          final ref = FirebaseFirestore.instance
              .collection('reports')
              .doc(remoteTargets[j].id);
          batch.delete(ref);
        }
        await batch.commit().timeout(const Duration(seconds: 15));
      }

      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _isSelectionMode = false;
        _selectedIds.clear();
      });

      await SuccessReportDialog.show(
        context,
        title: 'Riwayat Dihapus',
        message: targets.length == 1
            ? '1 laporan berhasil dihapus.'
            : '${targets.length} laporan berhasil dihapus.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      _showFloatingSnack(
        'Gagal menghapus riwayat: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  List<ReportModel> _filterReports(List<ReportModel> reports) {
    final query = _searchController.text.toLowerCase().trim();

    return reports.where((report) {
      final matchesStatus = _selectedStatus == 'Semua'
          ? true
          : _selectedStatus == 'Belum Terkirim'
          ? report.isOfflinePending
          : report.status == _selectedStatus;

      final searchableText = [
        report.roomCode,
        report.roomName,
        report.title,
        report.userName,
        report.nim,
        report.category,
        report.status,
      ].join(' ').toLowerCase();

      final matchesSearch = searchableText.contains(query);
      return matchesStatus && matchesSearch;
    }).toList();
  }

  int _countStatus(List<ReportModel> reports, String status) {
    return reports.where((report) => report.status == status).length;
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
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}, $hour:$minute';
  }

  String _defaultNote(ReportModel report) {
    if (report.isOfflinePending) {
      if (report.syncStatus == 'syncing') {
        return 'Sedang mengirim ke server...';
      }
      if (report.syncStatus == 'failed') {
        return 'Gagal mengirim, ketuk untuk coba ulang';
      }
      return 'Menunggu koneksi internet';
    }
    switch (report.status) {
      case 'Pending':
        return 'Menunggu verifikasi';
      case 'Diproses':
        return 'Ditangani Teknisi';
      case 'Selesai':
        return 'Selesai diperbaiki';
      default:
        return '-';
    }
  }

  String _badgeLabel(ReportModel report) {
    if (report.isOfflinePending) {
      if (report.syncStatus == 'syncing') return 'Mengirim...';
      if (report.syncStatus == 'failed') return 'Gagal Kirim';
      return 'Belum Terkirim';
    }
    return report.status;
  }

  Color _statusColor(ReportModel report) {
    if (report.isOfflinePending) {
      if (report.syncStatus == 'failed') return const Color(0xFFB3261E);
      if (report.syncStatus == 'syncing') return const Color(0xFF134E4A);
      return const Color(0xFF455A64);
    }
    switch (report.status) {
      case 'Pending':
        return const Color(0xFF904D00);
      case 'Diproses':
        return const Color(0xFF0053DB);
      case 'Selesai':
        return const Color(0xFF006E2D);
      default:
        return Colors.grey;
    }
  }

  Color _statusBackground(ReportModel report) {
    if (report.isOfflinePending) {
      if (report.syncStatus == 'failed') return const Color(0xFFFDECEA);
      if (report.syncStatus == 'syncing') return const Color(0xFFE0F2F0);
      return const Color(0xFFE4E9ED);
    }
    switch (report.status) {
      case 'Pending':
        return const Color(0xFFFFDCC3);
      case 'Diproses':
        return const Color(0xFFDBE1FF);
      case 'Selesai':
        return const Color(0xFFC5FFC8);
      default:
        return Colors.grey.shade200;
    }
  }

  IconData _categoryIcon(String category) {
    final lower = category.toLowerCase();
    if (lower.startsWith('lainnya')) {
      return Icons.build_rounded;
    }
    if (lower.contains('ac') || lower.contains('pendingin')) {
      return Icons.ac_unit_rounded;
    }
    if (lower.contains('kursi') || lower.contains('meja')) {
      return Icons.chair_alt_rounded;
    }
    if (lower.contains('lampu')) {
      return Icons.lightbulb_outline_rounded;
    }
    if (lower.contains('proyektor') || lower.contains('tv')) {
      return Icons.connected_tv_rounded;
    }
    if (lower.contains('listrik') || lower.contains('stop kontak')) {
      return Icons.electrical_services_rounded;
    }
    return Icons.build_rounded;
  }

  Widget _buildCategoryIconBox(String category) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: const Color(0xFFD1E7E4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        _categoryIcon(category),
        size: 30,
        color: const Color(0xFF134E4A),
      ),
    );
  }

  Widget _buildThumbnail(ReportModel report) {
    if (report.localImagePath.isNotEmpty) {
      final file = File(report.localImagePath);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: 64,
          height: 64,
          cacheWidth: 180,
          gaplessPlayback: true,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildCategoryIconBox(report.category),
        );
      }
    }
    if (report.imageUrl.isNotEmpty) {
      return Image.network(
        report.imageUrl,
        width: 64,
        height: 64,
        cacheWidth: 180,
        gaplessPlayback: true,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildCategoryIconBox(report.category),
      );
    }
    return _buildCategoryIconBox(report.category);
  }

  Widget _buildSummaryCard(
    String title,
    int count,
    Color background,
    Color foreground,
  ) {
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedStatus = title;
            if (_isSelectionMode) {
              _selectedIds.clear();
            }
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: foreground,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineQueueBanner(int count) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFD54F)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: Color(0xFFE65100),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () => setState(() {
                _selectedStatus = 'Belum Terkirim';
                if (_isSelectionMode) {
                  _selectedIds.clear();
                }
              }),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count laporan belum terkirim',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF7B3F00),
                    ),
                  ),
                  const Text(
                    'Tersimpan lokal, otomatis terkirim saat online.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF8D6E63)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _isSyncingManual ? null : _syncNow,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF134E4A),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _isSyncingManual
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Kirim',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionActionBar({required List<ReportModel> visibleReports}) {
    final visibleIds = visibleReports.map((r) => r.id).toSet();
    final selectedVisible = visibleReports
        .where((r) => _selectedIds.contains(r.id))
        .toList();
    final allVisibleSelected =
        visibleIds.isNotEmpty && selectedVisible.length == visibleIds.length;
    final bool isDeleteAllAction =
        selectedVisible.isEmpty || allVisibleSelected;
    final List<ReportModel> deleteTargets = isDeleteAllAction
        ? visibleReports
        : selectedVisible;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF134E4A).withValues(alpha: 0.16),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF134E4A).withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _exitSelectionMode,
            tooltip: 'Batal pilih',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: const EdgeInsets.all(6),
            icon: const Icon(
              Icons.close_rounded,
              size: 20,
              color: Color(0xFF191C1D),
            ),
          ),
          Expanded(
            child: Text(
              selectedVisible.isEmpty
                  ? 'Pilih item'
                  : '${selectedVisible.length} dipilih',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: Color(0xFF134E4A),
              ),
            ),
          ),
          TextButton(
            onPressed: visibleReports.isEmpty
                ? null
                : () => _toggleSelectAll(visibleReports),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF134E4A),
              visualDensity: VisualDensity.compact,
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              allVisibleSelected ? 'Lepas' : 'Pilih Semua',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
          ElevatedButton.icon(
            onPressed: deleteTargets.isEmpty
                ? null
                : () => _confirmDeleteReports(
                    deleteTargets,
                    isDeleteAll: isDeleteAllAction,
                  ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.grey.shade300,
              disabledForegroundColor: Colors.grey.shade600,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            icon: Icon(
              isDeleteAllAction
                  ? Icons.delete_sweep_outlined
                  : Icons.delete_outline_rounded,
              size: 15,
            ),
            label: Text(
              isDeleteAllAction
                  ? 'Hapus Semua'
                  : 'Hapus (${selectedVisible.length})',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportCard(ReportModel report) {
    final statusColor = _statusColor(report);
    final isSelected = _selectedIds.contains(report.id);
    final roomDisplay = report.roomName.isNotEmpty
        ? '${report.roomCode} • ${report.roomName}'
        : report.roomCode;
    final noteText = report.adminNote.isNotEmpty
        ? report.adminNote
        : _defaultNote(report);
    final reporterText = report.nim.isNotEmpty
        ? 'Pelapor: ${report.userName} (${report.nim})'
        : 'Pelapor: ${report.userName}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: isSelected ? const Color(0xFFEAF5F3) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        shadowColor: const Color(0xFF134E4A).withValues(alpha: 0.08),
        elevation: 1,
        child: InkWell(
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelect(report.id);
            } else {
              // Riwayat hanya lihat (Edit hanya melalui halaman Home)
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ReportDetailPage(report: report, isReadOnly: true),
                ),
              );
            }
          },
          onLongPress: () {
            if (!_isSelectionMode) {
              HapticFeedback.selectionClick();
              _enterSelectionMode(report.id);
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF134E4A)
                    : report.isOfflinePending
                    ? const Color(0xFF455A64).withValues(alpha: 0.28)
                    : Colors.transparent,
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isSelectionMode) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 18, right: 10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF134E4A)
                            : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF134E4A)
                              : Colors.grey.shade400,
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
                ],
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _buildThumbnail(report),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              roomDisplay,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF134E4A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _statusBackground(report),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (report.isOfflinePending) ...[
                                  Icon(
                                    report.syncStatus == 'failed'
                                        ? Icons.error_outline_rounded
                                        : Icons.cloud_off_rounded,
                                    size: 11,
                                    color: statusColor,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  _badgeLabel(report),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text(
                        report.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF191C1D),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        reporterText,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF606967),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_formatDate(report.createdAt)} • $noteText',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF606967),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: CampusCareLoadingOverlay(
        isLoading: _isDeleting,
        message: _loadingMessage,
        child: Scaffold(
          backgroundColor: const Color(0xFFF6F8F8),
          body: CampusPatternBackground(
            child: Column(
              children: [
                // Header fullscreen sampai status bar
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  decoration: const BoxDecoration(
                    color: Color(0xFF134E4A),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(24),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x33134E4A),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'STMIK PPKIA Campus',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFD1E7E4),
                                    ),
                                  ),
                                  SizedBox(height: 5),
                                  Text(
                                    'Riwayat Laporan',
                                    style: TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DashboardActionButtons(
                              onNotificationTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const NotificationsPage(),
                                  ),
                                );
                              },
                              onProfileTap:
                                  widget.onProfileTap ??
                                  () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const StudentProfilePage(),
                                      ),
                                    );
                                  },
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _searchController,
                          builder: (context, value, _) {
                            return TextField(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: 'Cari ruangan atau kerusakan...',
                                hintStyle: const TextStyle(fontSize: 12),
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: value.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 19,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {});
                                          FocusScope.of(context).unfocus();
                                        },
                                      )
                                    : null,
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(30),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // Main content (gabungan Firestore + antrean offline SQLite)
                Expanded(
                  child: StreamBuilder<List<ReportModel>>(
                    stream: _reportsStream,
                    builder: (context, snapshot) {
                      if (!snapshot.hasData &&
                          snapshot.connectionState == ConnectionState.waiting) {
                        return const SingleChildScrollView(
                          physics: NeverScrollableScrollPhysics(),
                          child: ReportListSkeleton(
                            itemCount: 5,
                            padding: EdgeInsets.fromLTRB(16, 16, 16, 112),
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Gagal memuat riwayat laporan: ${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFF606967)),
                            ),
                          ),
                        );
                      }

                      final myReports = snapshot.data ?? [];
                      final offlineCount = myReports
                          .where((r) => r.isOfflinePending)
                          .length;
                      final filteredReports = _filterReports(myReports);

                      return Column(
                        children: [
                          // Kartu bar seleksi melayang (muncul saat Pilih / tekan lama)
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, animation) =>
                                SizeTransition(
                                  sizeFactor: animation,
                                  axisAlignment: -1.0,
                                  child: FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                                ),
                            child: _isSelectionMode
                                ? Padding(
                                    key: const ValueKey(
                                      'history_selection_bar',
                                    ),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      12,
                                      16,
                                      0,
                                    ),
                                    child: _buildSelectionActionBar(
                                      visibleReports: filteredReports,
                                    ),
                                  )
                                : const SizedBox.shrink(
                                    key: ValueKey('history_selection_empty'),
                                  ),
                          ),
                          Expanded(
                            child: CampusRefreshWrapper(
                              topOffset: 10,
                              onRefresh: _handleRefresh,
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(
                                  parent: ClampingScrollPhysics(),
                                ),
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  112,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (offlineCount > 0)
                                      _buildOfflineQueueBanner(offlineCount),

                                    // Summary cards
                                    Row(
                                      children: [
                                        _buildSummaryCard(
                                          'Pending',
                                          _countStatus(myReports, 'Pending'),
                                          const Color(0xFFFFEBD9),
                                          const Color(0xFF904D00),
                                        ),
                                        const SizedBox(width: 8),
                                        _buildSummaryCard(
                                          'Diproses',
                                          _countStatus(myReports, 'Diproses'),
                                          const Color(0xFFE2E8FF),
                                          const Color(0xFF0053DB),
                                        ),
                                        const SizedBox(width: 8),
                                        _buildSummaryCard(
                                          'Selesai',
                                          _countStatus(myReports, 'Selesai'),
                                          const Color(0xFFDDF8DF),
                                          const Color(0xFF006E2D),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 20),

                                    // Filter chips
                                    SizedBox(
                                      height: 42,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        physics: const ClampingScrollPhysics(),
                                        itemCount: _filters.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(width: 8),
                                        itemBuilder: (context, index) {
                                          final filter = _filters[index];
                                          final selected =
                                              _selectedStatus == filter;
                                          final label =
                                              filter == 'Belum Terkirim' &&
                                                  offlineCount > 0
                                              ? '$filter ($offlineCount)'
                                              : filter;

                                          return ChoiceChip(
                                            label: Text(label),
                                            selected: selected,
                                            onSelected: (_) {
                                              setState(() {
                                                _selectedStatus = filter;
                                                if (_isSelectionMode) {
                                                  _selectedIds.clear();
                                                }
                                              });
                                            },
                                            selectedColor: const Color(
                                              0xFF134E4A,
                                            ),
                                            backgroundColor: Colors.white,
                                            labelStyle: TextStyle(
                                              color: selected
                                                  ? Colors.white
                                                  : const Color(0xFF404847),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            side: BorderSide(
                                              color: selected
                                                  ? const Color(0xFF134E4A)
                                                  : const Color(0xFFDBE4E2),
                                            ),
                                            showCheckmark: false,
                                          );
                                        },
                                      ),
                                    ),

                                    const SizedBox(height: 20),

                                    // Heading bersih + 1 tombol Pilih saja
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Riwayat Laporan Saya',
                                                style: TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${filteredReports.length} laporan',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF606967),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (filteredReports.isNotEmpty &&
                                            !_isSelectionMode)
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _enterSelectionMode(),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(
                                                0xFF134E4A,
                                              ),
                                              backgroundColor: Colors.white,
                                              side: BorderSide(
                                                color: const Color(0xFF134E4A)
                                                    .withValues(alpha: 0.35),
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 7,
                                                  ),
                                              minimumSize: const Size(0, 34),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.checklist_rounded,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              'Pilih',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),

                                    const SizedBox(height: 14),

                                    // Report cards
                                    if (filteredReports.isNotEmpty)
                                      ...filteredReports.map(_buildReportCard)
                                    else
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(28),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: const Column(
                                          children: [
                                            CircleAvatar(
                                              radius: 26,
                                              backgroundColor: Color(
                                                0xFFE0F2F0,
                                              ),
                                              child: Icon(
                                                Icons.history,
                                                color: Color(0xFF134E4A),
                                                size: 28,
                                              ),
                                            ),
                                            SizedBox(height: 12),
                                            Text(
                                              'Tidak ada laporan ditemukan',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                            SizedBox(height: 6),
                                            Text(
                                              'Coba ubah filter status atau kata kunci pencarian Anda.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF606967),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
