import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/app_colors.dart';
import '../../services/notification_service.dart';
import '../../services/offline_report_service.dart';
import '../../services/realtime_notification_watcher.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/success_report_dialog.dart';
import '../auth/login_page.dart';

class StudentProfilePage extends StatefulWidget {
  const StudentProfilePage({super.key});

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  final _usersRef = FirebaseFirestore.instance.collection('users');
  final OfflineReportService _offlineService = OfflineReportService.instance;

  bool _isProcessing = false;
  String _loadingMessage = 'Memproses...';

  User? get _user => FirebaseAuth.instance.currentUser;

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

  Future<void> _showEditProfileDialog(
    String currentName,
    String currentNim,
  ) async {
    final result = await showDialog<({String name, String nim})>(
      context: context,
      builder: (_) =>
          _EditProfileDialog(initialName: currentName, initialNim: currentNim),
    );

    if (result == null) return;

    final newName = result.name;
    final newNim = result.nim;
    final nameChanged = newName != currentName.trim();
    final nimChanged = newNim != currentNim.trim();
    if (!nameChanged && !nimChanged) return;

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

      final currentUser = _user;
      final uid = currentUser?.uid;
      if (uid == null) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        _showSnack(
          'Sesi login tidak ditemukan. Silakan login kembali.',
          backgroundColor: Colors.redAccent,
        );
        return;
      }

      setState(() => _loadingMessage = 'Menyimpan perubahan profil...');

      await _usersRef
          .doc(uid)
          .set({
            'name': newName,
            'nim': newNim,
            'email': currentUser?.email ?? '',
            'role': 'student',
          }, SetOptions(merge: true))
          .timeout(const Duration(seconds: 12));

      if (nameChanged) {
        await currentUser
            ?.updateDisplayName(newName)
            .timeout(const Duration(seconds: 10));
      }

      String notifMessage;
      final nimDisplay = newNim.isNotEmpty ? newNim : '-';
      if (nameChanged && nimChanged) {
        notifMessage =
            'Nama lengkap diubah menjadi "$newName" dan NIM menjadi "$nimDisplay".';
      } else if (nameChanged) {
        notifMessage = 'Nama lengkap berhasil diubah menjadi "$newName".';
      } else {
        notifMessage = 'NIM berhasil diubah menjadi "$nimDisplay".';
      }

      // type: 'edit' agar tidak dobel di RealtimeNotificationWatcher
      try {
        await NotificationService()
            .addNotification(
              userId: uid,
              reportId: '',
              title: 'Profil Diperbarui',
              message: notifMessage,
              type: 'edit',
            )
            .timeout(const Duration(seconds: 6));
      } catch (_) {}

      if (!mounted) return;
      setState(() => _isProcessing = false);

      await SuccessReportDialog.show(
        context,
        title: 'Profil Diperbarui',
        message: notifMessage,
      );
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showSnack(
        'Waktu koneksi habis saat menyimpan profil. Coba lagi.',
        backgroundColor: Colors.orange.shade800,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showSnack(
        'Gagal memperbarui profil: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _logout() async {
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

    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _user;
    final uid = currentUser?.uid;

    return CampusCareLoadingOverlay(
      isLoading: _isProcessing,
      message: _loadingMessage,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: CampusPatternBackground(
          child: uid == null
              ? const Center(child: Text('Pengguna belum login'))
              : StreamBuilder<DocumentSnapshot>(
                  stream: _usersRef.doc(uid).snapshots(),
                  builder: (context, snapshot) {
                    final data = snapshot.data?.data() as Map<String, dynamic>?;
                    final name =
                        (data?['name'] as String?)?.trim().isNotEmpty == true
                        ? data!['name'] as String
                        : (currentUser?.displayName ?? 'Mahasiswa');
                    final nim = (data?['nim'] as String?)?.trim() ?? '';
                    final email =
                        (data?['email'] as String?)?.trim().isNotEmpty == true
                        ? data!['email'] as String
                        : (currentUser?.email ?? '-');
                    final photoUrl = currentUser?.photoURL;

                    return Column(
                      children: [
                        // Header Teal + Avatar
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                          decoration: const BoxDecoration(
                            color: AppColors.primaryTeal,
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(28),
                              bottomRight: Radius.circular(28),
                            ),
                          ),
                          child: SafeArea(
                            bottom: false,
                            child: Column(
                              children: [
                                const Text(
                                  'Profil Mahasiswa',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                CircleAvatar(
                                  radius: 42,
                                  backgroundColor: Colors.white,
                                  backgroundImage:
                                      photoUrl != null && photoUrl.isNotEmpty
                                      ? NetworkImage(photoUrl)
                                      : null,
                                  child: photoUrl == null || photoUrl.isEmpty
                                      ? Text(
                                          name.isNotEmpty
                                              ? name[0].toUpperCase()
                                              : 'M',
                                          style: const TextStyle(
                                            fontSize: 32,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryTeal,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  nim.isNotEmpty
                                      ? 'NIM: $nim'
                                      : 'NIM belum diisi',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        Expanded(
                          child: SingleChildScrollView(
                            physics: const ClampingScrollPhysics(),
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                // Kartu Informasi Akun
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardWhite,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    children: [
                                      _infoTile(
                                        Icons.person_outline_rounded,
                                        'Nama Lengkap',
                                        name,
                                      ),
                                      const Divider(height: 24),
                                      _infoTile(
                                        Icons.badge_outlined,
                                        'NIM',
                                        nim.isNotEmpty ? nim : 'Belum diatur',
                                      ),
                                      const Divider(height: 24),
                                      _infoTile(
                                        Icons.email_outlined,
                                        'Email Google',
                                        email,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // Tombol Ganti Nama & NIM
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton.icon(
                                    onPressed: _isProcessing
                                        ? null
                                        : () =>
                                              _showEditProfileDialog(name, nim),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primaryTeal,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: const Icon(Icons.edit_outlined),
                                    label: const Text(
                                      'Ganti Nama & NIM',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Tombol Logout
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: OutlinedButton.icon(
                                    onPressed: _isProcessing ? null : _logout,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.redAccent,
                                      side: const BorderSide(
                                        color: Colors.redAccent,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: const Icon(Icons.logout_rounded),
                                    label: const Text(
                                      'Logout',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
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

  Widget _infoTile(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primaryTeal.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primaryTeal, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textGrey,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  final String initialName;
  final String initialNim;

  const _EditProfileDialog({
    required this.initialName,
    required this.initialNim,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _nimController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _nimController = TextEditingController(text: widget.initialNim);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    super.dispose();
  }

  void _submit() {
    final newName = _nameController.text.trim();
    final newNim = _nimController.text.trim();
    if (newName.isEmpty) {
      setState(() => _errorText = 'Nama lengkap tidak boleh kosong.');
      return;
    }
    Navigator.pop(context, (name: newName, nim: newNim));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Edit Profil',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Nama Lengkap',
              prefixIcon: const Icon(Icons.person_outline_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nimController,
            decoration: InputDecoration(
              labelText: 'NIM',
              prefixIcon: const Icon(Icons.badge_outlined),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorText!,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.redAccent,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryTeal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
