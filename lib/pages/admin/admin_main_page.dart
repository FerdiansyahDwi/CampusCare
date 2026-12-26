import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/notification_service.dart';
import '../../services/realtime_notification_watcher.dart';
import '../../widgets/floating_notch_nav_bar.dart';
import '../../widgets/smooth_tab_view.dart';
import '../room_qr_management_page.dart';
import 'admin_dashboard_page.dart';
import 'admin_profile_page.dart';

class AdminMainPage extends StatefulWidget {
  const AdminMainPage({super.key});

  @override
  State<AdminMainPage> createState() => _AdminMainPageState();
}

class _AdminMainPageState extends State<AdminMainPage> {
  int _currentIndex = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();

    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (adminUid.isNotEmpty) {
      RealtimeNotificationWatcher.instance.startAdminReportWatcher(
        adminUid: adminUid,
        onNotify: ({required id, required title, required body}) async {
          await NotificationService().showLocalPopup(title: title, body: body);
        },
      );
    }

    _pages = [
      AdminDashboardPage(onProfileTap: () => _selectTab(2)),
      const RoomQrManagementPage(),
      const AdminProfilePage(),
    ];
  }

  @override
  void dispose() {
    RealtimeNotificationWatcher.instance.stopAdmin();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index != _currentIndex) {
      setState(() => _currentIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: AppColors.background,
      body: SmoothTabView(
        currentIndex: _currentIndex,
        backgroundColor: AppColors.background,
        children: _pages,
      ),
      bottomNavigationBar: FloatingNotchNavBar(
        selectedIndex: _currentIndex,
        onItemSelected: _selectTab,
        items: const [
          FloatingNotchItem(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard_rounded,
            label: 'Dashboard',
          ),
          FloatingNotchItem(
            icon: Icons.qr_code_2_outlined,
            activeIcon: Icons.qr_code_2_rounded,
            label: 'Ruangan',
          ),
          FloatingNotchItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
