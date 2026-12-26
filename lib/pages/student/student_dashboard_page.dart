import 'package:campus_care/services/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/realtime_notification_watcher.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/campus_refresh_wrapper.dart';
import '../../widgets/smooth_tab_view.dart';
import '../../widgets/student/dashboard_header.dart';
import '../../widgets/student/facility_category_grid.dart';
import '../../widgets/student/recent_reports_section.dart';
import '../../widgets/student/student_bottom_nav.dart';
import 'campus_info_page.dart';
import 'category_reports_page.dart';
import 'create_report_page.dart';
import 'notifications_page.dart';
import 'report_detail.dart';
import 'scan_qr_page.dart';
import 'student_history_page.dart';
import 'student_profile_page.dart';

class StudentDashboardPage extends StatefulWidget {
  const StudentDashboardPage({super.key});

  @override
  State<StudentDashboardPage> createState() => _StudentDashboardPageState();
}

class _StudentDashboardPageState extends State<StudentDashboardPage> {
  final _reportService = ReportService();
  final ValueNotifier<bool> _isHeaderScrolled = ValueNotifier<bool>(false);
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _searchQuery = ValueNotifier<String>('');
  late final String _uid;
  late final Stream<List<ReportModel>> _reportsStream;
  late final List<Widget> _pages;
  List<ReportModel> _latestReports = [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _reportsStream = _reportService.streamUserReports(_uid);

    if (_uid.isNotEmpty) {
      RealtimeNotificationWatcher.instance.startStudentReplyWatcher(
        studentUid: _uid,
        onNotify: ({required id, required title, required body}) async {
          await NotificationService().showLocalPopup(title: title, body: body);
        },
      );
    }

    _pages = [
      _buildHomeBody(),
      StudentHistoryPage(onProfileTap: () => _selectTab(3)),
      const CampusInfoPage(),
      const StudentProfilePage(),
    ];
  }

  @override
  void dispose() {
    RealtimeNotificationWatcher.instance.stopStudent();
    _isHeaderScrolled.dispose();
    _searchController.dispose();
    _searchQuery.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  void _selectTab(int index) {
    if (index != _selectedIndex) {
      setState(() => _selectedIndex = index);
    }
  }

  Future<void> _openQrScanner() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScanQrPage()),
    );

    if (result != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CreateReportPage(room: result)),
      );
    }
  }

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsPage()),
    );
  }

  void _openCategoryReports({
    required String key,
    required String label,
    required IconData icon,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryReportsPage(
          categoryKey: key,
          categoryLabel: label,
          categoryIcon: icon,
        ),
      ),
    );
  }

  List<String> _extractCustomCategories(List<ReportModel> reports) {
    final seen = <String>{};
    final result = <String>[];
    for (final r in reports) {
      final cat = r.category.trim();
      if (cat.toLowerCase().startsWith('lainnya - ')) {
        final custom = cat.substring('lainnya - '.length).trim();
        final lower = custom.toLowerCase();
        if (custom.isNotEmpty && seen.add(lower)) {
          result.add(custom);
        }
      }
    }
    return result;
  }

  void _openAllCategoriesSheet() {
    final allItems = [...kPrimaryFacilityCategories, kOtherFacilityCategory];
    final customFacilities = _extractCustomCategories(_latestReports);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Semua Kategori Fasilitas',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih kategori untuk melihat seluruh laporan terkait.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: allItems.map((item) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _openCategoryReports(
                        key: item.key,
                        label: item.label,
                        icon: item.icon,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lightTeal,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.icon,
                            size: 18,
                            color: AppColors.primaryTeal,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.label,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (customFacilities.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'Fasilitas Lainnya yang Pernah Dilaporkan',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: customFacilities.map((name) {
                    return ActionChip(
                      avatar: const Icon(
                        Icons.label_outline_rounded,
                        size: 16,
                        color: AppColors.primaryTeal,
                      ),
                      label: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                      backgroundColor: AppColors.background,
                      side: BorderSide(
                        color: AppColors.primaryTeal.withValues(alpha: 0.25),
                      ),
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        _openCategoryReports(
                          key: name,
                          label: name,
                          icon: Icons.label_outline_rounded,
                        );
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildHomeBody() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Column(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: _isHeaderScrolled,
            builder: (context, isScrolled, _) {
              return DashboardTopBar(
                onNotificationTap: _openNotifications,
                onProfileTap: () => _selectTab(3),
                showBorder: isScrolled,
              );
            },
          ),
          Expanded(
            child: CampusPatternBackground(
              child: CampusRefreshWrapper(
                topOffset: 10,
                onRefresh: _handleRefresh,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification.metrics.axis == Axis.vertical) {
                      final scrolled = notification.metrics.pixels > 4;
                      if (scrolled != _isHeaderScrolled.value) {
                        _isHeaderScrolled.value = scrolled;
                      }
                    }
                    return false;
                  },
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: ClampingScrollPhysics(),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DashboardBannerSection(
                          onScanTap: _openQrScanner,
                          searchController: _searchController,
                          onSearchChanged: (value) {
                            _searchQuery.value = value;
                          },
                        ),
                        const SizedBox(height: 20),
                        ValueListenableBuilder<String>(
                          valueListenable: _searchQuery,
                          builder: (context, query, _) {
                            if (query.trim().isNotEmpty) {
                              return const SizedBox.shrink();
                            }
                            return Column(
                              children: [
                                FacilityCategoryGrid(
                                  onCategoryTap: (item) => _openCategoryReports(
                                    key: item.key,
                                    label: item.label,
                                    icon: item.icon,
                                  ),
                                  onMoreTap: _openAllCategoriesSheet,
                                ),
                                const SizedBox(height: 20),
                              ],
                            );
                          },
                        ),
                        StreamBuilder<List<ReportModel>>(
                          stream: _reportsStream,
                          builder: (context, snapshot) {
                            if (!snapshot.hasData &&
                                snapshot.connectionState ==
                                    ConnectionState.waiting) {
                              return const ReportListSkeleton(itemCount: 3);
                            }

                            final allReports = snapshot.data ?? [];
                            _latestReports = allReports;

                            return ValueListenableBuilder<String>(
                              valueListenable: _searchQuery,
                              builder: (context, query, _) {
                                final q = query.trim().toLowerCase();
                                final filteredReports = q.isEmpty
                                    ? allReports
                                    : allReports.where((r) {
                                        return r.title.toLowerCase().contains(
                                              q,
                                            ) ||
                                            r.roomName.toLowerCase().contains(
                                              q,
                                            ) ||
                                            r.roomCode.toLowerCase().contains(
                                              q,
                                            ) ||
                                            r.category.toLowerCase().contains(
                                              q,
                                            ) ||
                                            r.status.toLowerCase().contains(q);
                                      }).toList();

                                if (q.isNotEmpty && filteredReports.isEmpty) {
                                  return Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                    ),
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: AppColors.cardWhite,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.search_off_rounded,
                                          size: 42,
                                          color: AppColors.primaryTeal
                                              .withValues(alpha: 0.45),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'Laporan "$query" tidak ditemukan',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        const Text(
                                          'Coba kata kunci judul, ruangan, kode ruang, atau status lain.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textGrey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }

                                final mappedReports = filteredReports.map((r) {
                                  return {
                                    'room': '${r.roomName} • ${r.roomCode}',
                                    'title': r.title,
                                    'category': r.category,
                                    'date': _formatDate(r.createdAt),
                                    'status': r.status,
                                    'imageUrl': r.imageUrl,
                                  };
                                }).toList();

                                return RecentReportsSection(
                                  reports: mappedReports,
                                  onViewAllTap: () => _selectTab(1),
                                  onReportTap: (index) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ReportDetailPage(
                                          report: filteredReports[index],
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 112),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: AppColors.background,
      body: SmoothTabView(
        currentIndex: _selectedIndex,
        backgroundColor: AppColors.background,
        children: _pages,
      ),
      bottomNavigationBar: StudentBottomNav(
        selectedIndex: _selectedIndex,
        onItemSelected: _selectTab,
        onScanTap: _openQrScanner,
      ),
    );
  }
}
