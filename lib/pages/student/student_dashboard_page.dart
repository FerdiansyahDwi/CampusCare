import 'package:firebase_auth/firebase_auth.dart';

import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/report_service.dart';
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
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  int _selectedIndex = 0;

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
    return StreamBuilder<List<ReportModel>>(
      stream: _reportService.streamUserReports(_uid),
      builder: (context, snapshot) {
        final reports = snapshot.data ?? [];

        final mappedReports = reports.map((r) {
          return {
            'room': '${r.roomName} • ${r.roomCode}',
            'title': r.title,
            'category': r.category,
            'date': _formatDate(r.createdAt),
            'status': r.status,
            'imageUrl': r.imageUrl,
          };
        }).toList();

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardHeader(
                onScanTap: _openQrScanner,
                onNotificationTap: _openNotifications,
                onProfileTap: () => setState(() => _selectedIndex = 3),
              ),
              const SizedBox(height: 20),
              const FacilityCategoryGrid(),
              const SizedBox(height: 20),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(
                      color: AppColors.primaryTeal,
                    ),
                  ),
                )
              else
                RecentReportsSection(
                  reports: mappedReports,
                  onReportTap: (index) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ReportDetailPage(report: reports[index]),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      _buildHomeBody(),
      StudentHistoryPage(
        onProfileTap: () => setState(() => _selectedIndex = 3),
      ),
      const CampusInfoPage(),
      const StudentProfilePage(),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: pages[_selectedIndex],
      bottomNavigationBar: StudentBottomNav(
        selectedIndex: _selectedIndex,
        onItemSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        onScanTap: _openQrScanner,
      ),
    );
  }
}
