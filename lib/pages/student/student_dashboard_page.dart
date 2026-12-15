import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../widgets/student/dashboard_header.dart';
import '../../widgets/student/facility_category_grid.dart';
import '../../widgets/student/recent_reports_section.dart';
import '../../widgets/student/student_bottom_nav.dart';
import 'campus_info_page.dart';
import 'notifications_page.dart';
import 'report_detail.dart';

class StudentDashboardPage extends StatefulWidget {
  const StudentDashboardPage({super.key});

  @override
  State<StudentDashboardPage> createState() => _StudentDashboardPageState();
}

class _StudentDashboardPageState extends State<StudentDashboardPage> {
  int _selectedIndex = 0;

  final List _dummyReports = [
    {
      'room': 'Ruang R-204 • Gedung A',
      'title': 'AC Bocor & Tidak Dingin',
      'category': 'AC',
      'date': '11 Des 2026',
      'status': 'Pending',
    },
    {
      'room': 'Lab Komputer 1',
      'title': '2 Kursi Patah Sandaran',
      'category': 'Kursi',
      'date': '09 Des 2026',
      'status': 'Diproses',
    },
    {
      'room': 'Ruang Teori 102',
      'title': 'Lampu Depan Papan Tulis Mati',
      'category': 'Lampu',
      'date': '05 Des 2026',
      'status': 'Selesai',
    },
  ];

  void _openQrScanner() {
    // Nanti diarahkan ke halaman QR Scanner
  }

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsPage()),
    );
  }

  Widget _buildHomeBody() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardHeader(
            onScanTap: _openQrScanner,
            onNotificationTap: _openNotifications,
          ),
          const SizedBox(height: 20),
          const FacilityCategoryGrid(),
          const SizedBox(height: 20),
          RecentReportsSection(
            reports: _dummyReports,
            onReportTap: (index) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReportDetailPage(
                    report: Map<String, String>.from(_dummyReports[index]),
                    onUpdateTitle: (newTitle) {
                      setState(() => _dummyReports[index]['title'] = newTitle);
                    },
                    onDeleteReport: () {
                      setState(() => _dummyReports.removeAt(index));
                    },
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      _buildHomeBody(),
      const Center(child: Text('Halaman Riwayat')),
      const CampusInfoPage(),
      const Center(child: Text('Halaman Profil')),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: pages[_selectedIndex],
      bottomNavigationBar: StudentBottomNav(
        selectedIndex: _selectedIndex,
        onItemSelected: (index) => setState(() => _selectedIndex = index),
        onScanTap: _openQrScanner,
      ),
    );
  }
}
