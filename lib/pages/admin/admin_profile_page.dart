import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../widgets/campus_pattern_background.dart';
import '../auth/login_page.dart';
import '../../services/realtime_notification_watcher.dart';

class AdminProfilePage extends StatelessWidget {
  const AdminProfilePage({super.key});

  Future<void> _handleLogout(BuildContext context) async {
    // Matikan watcher & bersihkan listener sebelum sesi Firebase dicabut
    RealtimeNotificationWatcher.instance.stopAll();
    
    await AuthService().signOut();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    const softRedBg = Color(0xFFFDE2E2);
    const redText = Color(0xFFC0392B);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CampusPatternBackground(
        child: StreamBuilder<UserModel?>(
          stream: currentUser != null
              ? UserService().streamUserProfile(currentUser.uid)
              : null,
          builder: (context, snapshot) {
            final profile = snapshot.data;
            final displayName = profile?.name.isNotEmpty == true
                ? profile!.name
                : (currentUser?.displayName ?? 'Admin Sarpras');
            final email = profile?.email.isNotEmpty == true
                ? profile!.email
                : (currentUser?.email ?? 'admin@stmikppkia.ac.id');
            final nim = profile?.nim.isNotEmpty == true
                ? profile!.nim
                : 'SARPRAS';
            final photoUrl = profile?.photoUrl ?? currentUser?.photoURL ?? '';

            return Column(
              children: [
                // Header Profil Admin
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(
                    top: 56,
                    bottom: 28,
                    left: 20,
                    right: 20,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.primaryTeal,
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(28),
                      bottomRight: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.white70,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 42,
                          backgroundColor: Colors.white,
                          backgroundImage: photoUrl.isNotEmpty
                              ? NetworkImage(photoUrl)
                              : null,
                          child: photoUrl.isEmpty
                              ? const Icon(
                                  Icons.admin_panel_settings_rounded,
                                  size: 46,
                                  color: AppColors.primaryTeal,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        displayName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD5E6E4),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Petugas · Admin Sarpras',
                          style: TextStyle(
                            color: AppColors.primaryTeal,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$nim  •  $email',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),

                // Menu & Tombol Keluar
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.cardWhite,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              _buildMenuItem(
                                icon: Icons.verified_user_outlined,
                                title: 'Hak Akses Akun',
                                subtitle: 'Role: Admin Sarpras Kampus',
                                onTap: () {},
                              ),
                              const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                              _buildMenuItem(
                                icon: Icons.help_outline_rounded,
                                title: 'Panduan Petugas',
                                subtitle:
                                    'Cara tindak lanjut laporan & cetak QR',
                                onTap: () {},
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Tombol Logout Firebase
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: TextButton.icon(
                            onPressed: () => _handleLogout(context),
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: redText,
                            ),
                            label: const Text(
                              'Keluar dari Akun',
                              style: TextStyle(
                                color: redText,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              backgroundColor: softRedBg,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFFE3F2F0),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primaryTeal, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: AppColors.textDark,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
            )
          : null,
      trailing: const Icon(Icons.chevron_right, color: Colors.black45),
      onTap: onTap,
    );
  }
}
