import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_colors.dart';
import '../../services/offline_report_service.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/campus_refresh_wrapper.dart';
import '../../widgets/success_report_dialog.dart';
import 'report_detail.dart';
import 'campus_info_page.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final ReportService _reportService = ReportService();
  final OfflineReportService _offlineService = OfflineReportService.instance;
  late final String _uid;
  Stream<QuerySnapshot>? _notifStream;
  ScaffoldMessengerState? _messenger;

  String? _openingNotifId;
  bool _isMarkingAll = false;
  bool _isSelectionMode = false;
  bool _isDeleting = false;
  String _loadingMessage = 'Menghapus notifikasi...';
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (_uid.isNotEmpty) {
      _notifStream = FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: _uid)
          .snapshots();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    _messenger?.hideCurrentSnackBar();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }

  String _formatDateTime(DateTime date) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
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
    final dayName = days[date.weekday - 1];
    final d = date.day.toString().padLeft(2, '0');
    final m = months[date.month - 1];
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '$dayName, $d $m ${date.year} • $hh.$mm WIB';
  }

  DateTime _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return DateTime.now();
  }

  void _showSnack(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: backgroundColor,
        ),
      );
  }

  void _enterSelectionMode([String? initialNotifId]) {
    setState(() {
      _isSelectionMode = true;
      if (initialNotifId != null) {
        _selectedIds.add(initialNotifId);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelect(String notifId) {
    setState(() {
      if (_selectedIds.contains(notifId)) {
        _selectedIds.remove(notifId);
      } else {
        _selectedIds.add(notifId);
      }
    });
  }

  void _toggleSelectAll(List<DocumentSnapshot> allDocs) {
    final allIds = allDocs.map((d) => d.id).toSet();
    final allSelected = allIds.isNotEmpty && _selectedIds.containsAll(allIds);

    setState(() {
      if (allSelected) {
        _selectedIds.removeAll(allIds);
      } else {
        _selectedIds.addAll(allIds);
      }
    });
  }

  Future<void> _markAsRead(DocumentSnapshot doc) async {
    try {
      final data = doc.data() as Map<String, dynamic>?;
      if (data?['isRead'] == false) {
        await doc.reference.update({'isRead': true});
      }
    } catch (_) {}
  }

  Future<void> _markAllAsRead(
    List<DocumentSnapshot> unreadDocs, {
    bool exitSelectionAfter = false,
  }) async {
    if (_isMarkingAll || unreadDocs.isEmpty) return;

    setState(() => _isMarkingAll = true);
    try {
      const chunkSize = 450;
      for (var i = 0; i < unreadDocs.length; i += chunkSize) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (i + chunkSize < unreadDocs.length)
            ? i + chunkSize
            : unreadDocs.length;
        for (var j = i; j < end; j++) {
          batch.update(unreadDocs[j].reference, {'isRead': true});
        }
        await batch.commit().timeout(const Duration(seconds: 15));
      }

      if (!mounted) return;
      if (exitSelectionAfter) {
        setState(() {
          _isSelectionMode = false;
          _selectedIds.clear();
        });
      }
      await SuccessReportDialog.show(
        context,
        title: 'Sudah Dibaca',
        message: unreadDocs.length == 1
            ? '1 notifikasi berhasil ditandai sudah dibaca.'
            : '${unreadDocs.length} notifikasi berhasil ditandai sudah dibaca.',
      );
    } catch (_) {
      _showSnack('Gagal menandai notifikasi. Coba lagi.');
    } finally {
      if (mounted) {
        setState(() => _isMarkingAll = false);
      }
    }
  }

  Future<void> _confirmDeleteNotifications(
    List<DocumentSnapshot> targets, {
    required bool isDeleteAll,
  }) async {
    if (targets.isEmpty || _isDeleting) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isDeleteAll
              ? 'Hapus Semua Notifikasi?'
              : 'Hapus ${targets.length} Notifikasi?',
        ),
        content: Text(
          isDeleteAll
              ? 'Sebanyak ${targets.length} notifikasi akan dihapus permanen dari daftar notifikasi Anda.'
              : 'Sebanyak ${targets.length} notifikasi terpilih akan dihapus permanen.',
        ),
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
    await _deleteNotifications(targets);
  }

  Future<void> _deleteNotifications(List<DocumentSnapshot> targets) async {
    if (targets.isEmpty || _isDeleting) return;

    setState(() {
      _isDeleting = true;
      _loadingMessage = 'Menghapus ${targets.length} notifikasi...';
    });

    try {
      final hasNet = await _offlineService.hasInternetConnection();
      if (!hasNet) {
        if (!mounted) return;
        setState(() => _isDeleting = false);
        _showSnack(
          'Tidak ada internet. Periksa koneksi kamu untuk menghapus notifikasi.',
          backgroundColor: Colors.orange.shade800,
        );
        return;
      }

      const chunkSize = 450;
      for (var i = 0; i < targets.length; i += chunkSize) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (i + chunkSize < targets.length)
            ? i + chunkSize
            : targets.length;
        for (var j = i; j < end; j++) {
          batch.delete(targets[j].reference);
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
        title: 'Notifikasi Dihapus',
        message: targets.length == 1
            ? '1 notifikasi berhasil dihapus.'
            : '${targets.length} notifikasi berhasil dihapus.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      _showSnack(
        'Gagal menghapus notifikasi: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _handleNotificationTap(
    DocumentSnapshot doc,
    Map<String, dynamic> data,
  ) async {
    if (_isSelectionMode) {
      _toggleSelect(doc.id);
      return;
    }

    if (_openingNotifId != null) return;

    unawaited(_markAsRead(doc));

    final type = (data['type'] ?? '').toString();
    if (type == 'campus_info') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CampusInfoPage(showBackButton: true)),
      );
      return;
    }

    final reportId = (data['reportId'] ?? '').toString().trim();
    if (reportId.isEmpty) {
      _showSnack('Notifikasi lama ini belum tertaut ke detail laporan.');
      return;
    }

    setState(() => _openingNotifId = doc.id);
    try {
      final report = await _reportService.getReportById(reportId);
      if (!mounted) return;

      if (report == null) {
        _showSnack('Laporan sudah tidak tersedia atau telah dihapus.');
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ReportDetailPage(report: report)),
      );
    } catch (_) {
      _showSnack('Gagal membuka detail laporan. Coba lagi.');
    } finally {
      if (mounted) {
        setState(() => _openingNotifId = null);
      }
    }
  }

  void _showPhotoPreview(BuildContext context, String imageUrl) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: InteractiveViewer(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Container(
                    color: Colors.black54,
                    padding: const EdgeInsets.all(24),
                    child: const Text(
                      'Gagal memuat foto bukti.',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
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

  Widget _buildNormalHeader({
    required List<DocumentSnapshot> allDocs,
    required List<DocumentSnapshot> unreadDocs,
  }) {
    final showMarkButton = unreadDocs.isNotEmpty || _isMarkingAll;

    return Row(
      key: const ValueKey('notif_normal_header'),
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        const SizedBox(width: 2),
        const Expanded(
          child: Text(
            'Notifikasi',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: showMarkButton
              ? Material(
                  key: const ValueKey('mark_all_btn'),
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _isMarkingAll
                        ? null
                        : () => _markAllAsRead(unreadDocs),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isMarkingAll)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          else
                            const Icon(
                              Icons.done_all_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          const SizedBox(width: 5),
                          const Text(
                            'Tandai dibaca',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('no_mark_all')),
        ),
        if (allDocs.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: 'Menu notifikasi',
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              if (value == 'select') {
                _enterSelectionMode();
              } else if (value == 'delete_all') {
                _confirmDeleteNotifications(allDocs, isDeleteAll: true);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem<String>(
                value: 'select',
                child: Row(
                  children: [
                    Icon(
                      Icons.checklist_rounded,
                      size: 19,
                      color: AppColors.primaryTeal,
                    ),
                    SizedBox(width: 10),
                    Text('Pilih notifikasi', style: TextStyle(fontSize: 13.5)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'delete_all',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_sweep_outlined,
                      size: 19,
                      color: Colors.red.shade600,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Hapus semua',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.red.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildSelectionHeader({
    required List<DocumentSnapshot> allDocs,
    required List<DocumentSnapshot> selectedDocs,
  }) {
    final allSelected =
        allDocs.isNotEmpty && selectedDocs.length == allDocs.length;

    return Row(
      key: const ValueKey('notif_selection_header'),
      children: [
        IconButton(
          onPressed: _exitSelectionMode,
          tooltip: 'Batal pilih',
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: Text(
            selectedDocs.isEmpty
                ? 'Pilih notifikasi'
                : '${selectedDocs.length} dipilih',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Material(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: allDocs.isEmpty ? null : () => _toggleSelectAll(allDocs),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    allSelected
                        ? Icons.deselect_rounded
                        : Icons.select_all_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    allSelected ? 'Lepas' : 'Pilih Semua',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader({
    required List<DocumentSnapshot> allDocs,
    required List<DocumentSnapshot> unreadDocs,
    required List<DocumentSnapshot> selectedDocs,
  }) {
    final bool showSelection = _isSelectionMode && allDocs.isNotEmpty;

    return Container(
      padding: EdgeInsets.fromLTRB(10, 10, showSelection ? 16 : 8, 12),
      decoration: BoxDecoration(
        color: AppColors.primaryTeal,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryTeal.withValues(alpha: 0.20),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: showSelection
              ? _buildSelectionHeader(
                  allDocs: allDocs,
                  selectedDocs: selectedDocs,
                )
              : _buildNormalHeader(allDocs: allDocs, unreadDocs: unreadDocs),
        ),
      ),
    );
  }

  Widget _buildSelectionBottomBar({
    required List<DocumentSnapshot> allDocs,
    required List<DocumentSnapshot> selectedDocs,
  }) {
    final unreadSelected = selectedDocs.where((doc) {
      final data = doc.data() as Map<String, dynamic>?;
      return data?['isRead'] == false;
    }).toList();
    final allSelected =
        allDocs.isNotEmpty && selectedDocs.length == allDocs.length;
    final bool isDeleteAllAction = selectedDocs.isEmpty || allSelected;
    final List<DocumentSnapshot> deleteTargets = isDeleteAllAction
        ? allDocs
        : selectedDocs;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppColors.primaryTeal.withValues(alpha: 0.14)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              if (unreadSelected.isNotEmpty) ...[
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _isMarkingAll
                          ? null
                          : () => _markAllAsRead(
                              unreadSelected,
                              exitSelectionAfter: true,
                            ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTeal,
                        side: const BorderSide(color: AppColors.primaryTeal),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: const Text(
                        'Tandai dibaca',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: deleteTargets.isEmpty
                        ? null
                        : () => _confirmDeleteNotifications(
                            deleteTargets,
                            isDeleteAll: isDeleteAllAction,
                          ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      isDeleteAllAction
                          ? Icons.delete_sweep_outlined
                          : Icons.delete_outline_rounded,
                      size: 19,
                    ),
                    label: Text(
                      isDeleteAllAction
                          ? 'Hapus Semua (${allDocs.length})'
                          : 'Hapus (${selectedDocs.length})',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_uid.isEmpty || _notifStream == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: CampusPatternBackground(
          child: Column(
            children: [
              _buildHeader(
                allDocs: const [],
                unreadDocs: const [],
                selectedDocs: const [],
              ),
              const Expanded(
                child: Center(
                  child: Text(
                    'Silakan login untuk melihat notifikasi.',
                    style: TextStyle(color: AppColors.textGrey),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _notifStream,
      builder: (context, snapshot) {
        final docs = <DocumentSnapshot>[...(snapshot.data?.docs ?? const [])];
        docs.sort((a, b) {
          final aMap = a.data() as Map<String, dynamic>?;
          final bMap = b.data() as Map<String, dynamic>?;
          return _parseDate(bMap?['createdAt'])
              .compareTo(_parseDate(aMap?['createdAt']));
        });

        final unreadDocs = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>?;
          return data?['isRead'] == false;
        }).toList();

        final selectedDocs = docs
            .where((doc) => _selectedIds.contains(doc.id))
            .toList();
        final showSelectionBar = _isSelectionMode && docs.isNotEmpty;

        return PopScope(
          canPop: !showSelectionBar,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && showSelectionBar) {
              _exitSelectionMode();
            }
          },
          child: CampusCareLoadingOverlay(
            isLoading: _isDeleting,
            message: _loadingMessage,
            child: Scaffold(
              backgroundColor: AppColors.background,
              bottomNavigationBar: showSelectionBar
                  ? _buildSelectionBottomBar(
                      allDocs: docs,
                      selectedDocs: selectedDocs,
                    )
                  : null,
              body: CampusPatternBackground(
                child: Column(
                  children: [
                    _buildHeader(
                      allDocs: docs,
                      unreadDocs: unreadDocs,
                      selectedDocs: selectedDocs,
                    ),
                    Expanded(
                      child: snapshot.hasError
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'Gagal memuat notifikasi.',
                                  style: TextStyle(color: AppColors.textGrey),
                                ),
                              ),
                            )
                          : (!snapshot.hasData &&
                                snapshot.connectionState ==
                                    ConnectionState.waiting)
                          ? const SingleChildScrollView(
                              physics: NeverScrollableScrollPhysics(),
                              child: ReportListSkeleton(
                                itemCount: 5,
                                padding: EdgeInsets.fromLTRB(16, 16, 16, 28),
                              ),
                            )
                          : CampusRefreshWrapper(
                              topOffset: 10,
                              onRefresh: _handleRefresh,
                              child: docs.isEmpty
                                  ? LayoutBuilder(
                                      builder: (context, constraints) =>
                                          SingleChildScrollView(
                                            physics:
                                                const AlwaysScrollableScrollPhysics(
                                                  parent:
                                                      ClampingScrollPhysics(),
                                                ),
                                            child: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                minHeight:
                                                    constraints.maxHeight,
                                              ),
                                              child: Center(
                                                child: Padding(
                                                  padding: const EdgeInsets.all(
                                                    32,
                                                  ),
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons
                                                            .notifications_none_rounded,
                                                        size: 56,
                                                        color: AppColors
                                                            .primaryTeal
                                                            .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                      ),
                                                      const SizedBox(
                                                        height: 12,
                                                      ),
                                                      const Text(
                                                        'Belum ada notifikasi',
                                                        style: TextStyle(
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: AppColors
                                                              .textDark,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      const Text(
                                                        'Kabar laporan terkirim dan balasan dari petugas akan muncul di sini.',
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          color: AppColors
                                                              .textGrey,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                    )
                                  : ListView.separated(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(
                                            parent: ClampingScrollPhysics(),
                                          ),
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        16,
                                        16,
                                        28,
                                      ),
                                      itemCount: docs.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 12),
                                      itemBuilder: (context, index) {
                                        final doc = docs[index];
                                        final data =
                                            (doc.data()
                                                as Map<String, dynamic>?) ??
                                            {};
                                        return _buildNotificationCard(
                                          context,
                                          doc,
                                          data,
                                        );
                                      },
                                    ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    DocumentSnapshot doc,
    Map<String, dynamic> data,
  ) {
    final title = (data['title'] ?? 'Notifikasi').toString();
    final message = (data['message'] ?? data['body'] ?? '').toString();
    final type = (data['type'] ?? 'report_sent').toString();
    final status = (data['status'] ?? '').toString();
    final reportId = (data['reportId'] ?? '').toString().trim();
    final adminNote = (data['adminNote'] ?? '').toString().trim();
    final photoUrl =
        (data['adminPhotoUrl'] ??
                data['proofImageUrl'] ??
                data['afterImageUrl'] ??
                '')
            .toString()
            .trim();
    final isRead = data['isRead'] != false;
    final createdAt = _parseDate(data['createdAt']);
    final isOpening = _openingNotifId == doc.id;
    final hasReportLink = reportId.isNotEmpty || type == 'campus_info';
    final isSelected = _selectedIds.contains(doc.id);

    final bool isAdminReply =
        type == 'status_update' || status.isNotEmpty || adminNote.isNotEmpty;

    IconData iconData = Icons.send_rounded;
    Color iconBg = const Color(0xFFE3F2F0);
    Color iconColor = AppColors.primaryTeal;
    Color? badgeBg;
    Color? badgeText;

    if (isAdminReply) {
      if (status == 'Diproses') {
        iconData = Icons.handyman_rounded;
        iconBg = const Color(0xFFE3F2FD);
        iconColor = const Color(0xFF1565C0);
        badgeBg = const Color(0xFFE3F2FD);
        badgeText = const Color(0xFF1565C0);
      } else if (status == 'Selesai') {
        iconData = Icons.check_circle_rounded;
        iconBg = const Color(0xFFE8F5E9);
        iconColor = const Color(0xFF2E7D32);
        badgeBg = const Color(0xFFE8F5E9);
        badgeText = const Color(0xFF2E7D32);
      } else {
        iconData = Icons.update_rounded;
        iconBg = const Color(0xFFFFF3E0);
        iconColor = const Color(0xFFE65100);
        badgeBg = const Color(0xFFFFF3E0);
        badgeText = const Color(0xFFE65100);
      }
    } else if (type == 'campus_info') {
        iconData = Icons.campaign_rounded;
        iconBg = const Color(0xFFFFF8E1);
        iconColor = const Color(0xFFE65100);
        badgeBg = const Color(0xFFFFF8E1);
        badgeText = const Color(0xFFE65100);
      }

    final Color cardBg = isSelected
        ? const Color(0xFFEAF5F3)
        : isRead
        ? Colors.white
        : const Color(0xFFF3FAF9);

    final Color borderColor = isSelected
        ? AppColors.primaryTeal
        : isRead
        ? Colors.grey.shade200
        : AppColors.primaryTeal.withValues(alpha: 0.28);

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(16),
      elevation: isSelected ? 1.5 : 0.5,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _handleNotificationTap(doc, data),
        onLongPress: () {
          if (!_isSelectionMode) {
            HapticFeedback.selectionClick();
            _enterSelectionMode(doc.id);
          }
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isSelectionMode) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10, right: 10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primaryTeal : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primaryTeal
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
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(iconData, color: iconColor, size: 22),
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
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                        if (status.isNotEmpty &&
                            badgeBg != null &&
                            badgeText != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: badgeText,
                              ),
                            ),
                          ),
                        if (!isRead && !_isSelectionMode) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryTeal,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      message,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppColors.textGrey,
                      ),
                    ),
                    if (adminNote.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F9F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.primaryTeal.withValues(
                              alpha: 0.16,
                            ),
                          ),
                        ),
                        child: Text(
                          'Catatan Admin: $adminNote',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textDark,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    if (photoUrl.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _isSelectionMode
                            ? () => _toggleSelect(doc.id)
                            : () => _showPhotoPreview(context, photoUrl),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                photoUrl,
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                                cacheWidth: 160,
                                errorBuilder: (_, _, _) => Container(
                                  width: 52,
                                  height: 52,
                                  color: Colors.grey.shade200,
                                  child: const Icon(
                                    Icons.broken_image_outlined,
                                    size: 20,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Foto bukti dari petugas\nKetuk untuk memperbesar',
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.35,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryTeal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatDateTime(createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                        if (!_isSelectionMode) ...[
                          if (isOpening)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primaryTeal,
                              ),
                            )
                          else if (hasReportLink)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  type == 'campus_info'
                                      ? 'Lihat info'
                                      : 'Lihat laporan',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryTeal,
                                  ),
                                ),
                                SizedBox(width: 2),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 15,
                                  color: AppColors.primaryTeal,
                                ),
                              ],
                            ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
