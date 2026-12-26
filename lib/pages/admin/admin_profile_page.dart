import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';
import '../../services/offline_report_service.dart';
import '../../services/realtime_notification_watcher.dart';
import '../../services/user_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/success_report_dialog.dart';
import '../auth/login_page.dart';
import 'admin_guide_page.dart';
import 'admin_report_statistics_page.dart';

class AdminProfilePage extends StatefulWidget {
  const AdminProfilePage({super.key});

  @override
  State<AdminProfilePage> createState() => _AdminProfilePageState();
}

class _AdminProfilePageState extends State<AdminProfilePage> {
  final OfflineReportService _offlineService = OfflineReportService.instance;

  User? _currentUser;
  Stream<UserModel?>? _profileStream;
  bool _isProcessing = false;
  String _loadingMessage = 'Memproses...';

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    if (_currentUser != null) {
      _profileStream = UserService().streamUserProfile(_currentUser!.uid);
    }
  }

  void _showSnack(String message, {Color? backgroundColor}) {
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

  String _mapResetError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-not-found':
        return 'Akun dengan email tersebut tidak ditemukan.';
      case 'too-many-requests':
        return 'Terlalu banyak permintaan. Coba beberapa saat lagi.';
      case 'network-request-failed':
        return 'Koneksi jaringan bermasalah. Periksa internet kamu.';
      default:
        return e.message ?? 'Gagal mengirim email reset password.';
    }
  }

  Future<void> _handleSendResetPassword(String email) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      _showSnack(
        'Email akun tidak valid untuk reset password.',
        backgroundColor: Colors.redAccent,
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Memeriksa koneksi...';
    });

    try {
      final hasNet = await _offlineService.hasInternetConnection();
      if (!hasNet) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        _showSnack(
          'Tidak ada koneksi internet. Periksa jaringan kamu.',
          backgroundColor: Colors.orange.shade800,
        );
        return;
      }

      setState(() => _loadingMessage = 'Mengirim email reset password...');

      await FirebaseAuth.instance
          .sendPasswordResetEmail(email: cleanEmail)
          .timeout(const Duration(seconds: 15));

      try {
        await NotificationService()
            .showLocalPopup(
              title: 'Email Reset Password Terkirim',
              body:
                  'Link reset password telah dikirim ke $cleanEmail. Silakan cek kotak masuk atau folder spam.',
            )
            .timeout(const Duration(seconds: 5));
      } catch (_) {}

      if (!mounted) return;
      setState(() => _isProcessing = false);

      await SuccessReportDialog.show(
        context,
        title: 'Email Reset Terkirim',
        message:
            'Link reset password telah dikirim ke $cleanEmail. Silakan cek kotak masuk atau folder spam email kamu.',
      );
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showSnack(
        'Waktu koneksi habis saat mengirim email reset. Coba lagi.',
        backgroundColor: Colors.orange.shade800,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showSnack(_mapResetError(e), backgroundColor: Colors.redAccent);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showSnack(
        'Terjadi kesalahan saat mengirim email reset.',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Keluar Akun'),
        content: const Text('Apakah kamu yakin ingin keluar dari CampusCare?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Matikan watcher & bersihkan listener sebelum sesi Firebase dicabut
    RealtimeNotificationWatcher.instance.stopAll();

    await AuthService().signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  Future<void> _showAccessRightsSheet({
    required String displayName,
    required String email,
    required String uid,
  }) async {
    const permissions = [
      'Melihat & memfilter seluruh laporan mahasiswa',
      'Mengubah status & mengunggah foto bukti perbaikan',
      'Menambah ruangan & mencetak stiker QR',
      'Mengelola pengumuman & info kampus',
    ];

    String? resetError;

    final shouldSendReset = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          void onTapResetPassword() {
            final cleanEmail = email.trim();
            if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
              setSheetState(() {
                resetError = 'Email akun tidak valid untuk reset password.';
              });
              return;
            }
            Navigator.pop(sheetCtx, true);
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3F2F0),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: AppColors.primaryTeal,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hak Akses & Keamanan',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textDark,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Detail izin aktif untuk akun petugas ini',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Ringkasan identitas akun
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.primaryTeal.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow('Nama', displayName),
                        const Divider(height: 16),
                        _buildInfoRow('Role Aktif', 'Admin Sarpras Kampus'),
                        const Divider(height: 16),
                        _buildInfoRow('Email', email),
                        const Divider(height: 16),
                        _buildInfoRow('ID Akun', uid.isNotEmpty ? uid : '-'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Daftar Izin yang Dimiliki',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...permissions.map(
                    (perm) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: Color(0xFF2E7D32),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              perm,
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: AppColors.textDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (resetError != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDE2E2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        resetError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFC0392B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing ? null : onTapResetPassword,
                      icon: const Icon(Icons.lock_reset_rounded, size: 20),
                      label: const Text(
                        'Kirim Email Reset Password',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTeal,
                        side: const BorderSide(color: AppColors.primaryTeal),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (shouldSendReset == true && mounted) {
      await _handleSendResetPassword(email);
    }
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const softRedBg = Color(0xFFFDE2E2);
    const redText = Color(0xFFC0392B);

    return CampusCareLoadingOverlay(
      isLoading: _isProcessing,
      message: _loadingMessage,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: CampusPatternBackground(
          child: StreamBuilder<UserModel?>(
            stream: _profileStream,
            builder: (context, snapshot) {
              final profile = snapshot.data;
              final displayName = profile?.name.isNotEmpty == true
                  ? profile!.name
                  : (_currentUser?.displayName ?? 'Admin Sarpras');
              final email = profile?.email.isNotEmpty == true
                  ? profile!.email
                  : (_currentUser?.email ?? 'admin@stmikppkia.ac.id');
              final nim = profile?.nim.isNotEmpty == true
                  ? profile!.nim
                  : 'SARPRAS';
              final photoUrl =
                  profile?.photoUrl ?? _currentUser?.photoURL ?? '';
              final uid = _currentUser?.uid ?? '';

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
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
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
                                  icon: Icons.bar_chart_rounded,
                                  title: 'Statistik Laporan',
                                  subtitle:
                                      'Ringkasan, tren & ruangan terbanyak',
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const AdminReportStatisticsPage(),
                                      ),
                                    );
                                  },
                                ),
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                ),
                                _buildMenuItem(
                                  icon: Icons.verified_user_outlined,
                                  title: 'Hak Akses Akun',
                                  subtitle: 'Role: Admin Sarpras Kampus',
                                  onTap: () => _showAccessRightsSheet(
                                    displayName: displayName,
                                    email: email,
                                    uid: uid,
                                  ),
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
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const AdminGuidePage(),
                                      ),
                                    );
                                  },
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
                              onPressed: _isProcessing ? null : _handleLogout,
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
