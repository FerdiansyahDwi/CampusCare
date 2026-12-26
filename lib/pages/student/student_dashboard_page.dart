import 'package:campus_care/services/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/realtime_notification_watcher.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/smooth_tab_view.dart';
import '../../widgets/student/dashboard_header.dart';
import '../../widgets/student/facility_category_grid.dart';
import '../../widgets/student/recent_reports_section.dart';
import '../../widgets/student/student_bottom_nav.dart';
import 'campus_info_page.dart';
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
                  physics: const ClampingScrollPhysics(),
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
                      // Sembunyikan grid kategori saat sedang mencari agar hasil langsung terlihat
                      ValueListenableBuilder<String>(
                        valueListenable: _searchQuery,
                        builder: (context, query, _) {
                          if (query.trim().isNotEmpty) {
                            return const SizedBox.shrink();
                          }
                          return const Column(
                            children: [
                              FacilityCategoryGrid(),
                              SizedBox(height: 20),
                            ],
                          );
                        },
                      ),
                      StreamBuilder<List<ReportModel>>(
                        stream: _reportsStream,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: CircularProgressIndicator(
                                  color: AppColors.primaryTeal,
                                ),
                              ),
                            );
                          }

                          final allReports = snapshot.data ?? [];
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
                                        color: AppColors.primaryTeal.withValues(
                                          alpha: 0.45,
                                        ),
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
