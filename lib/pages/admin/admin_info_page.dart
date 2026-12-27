import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/fcm_service.dart';
import '../../services/info_service.dart';
import '../../services/offline_report_service.dart';
import '../../services/realtime_notification_watcher.dart';
import '../../services/user_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_refresh_wrapper.dart';
import '../../widgets/success_report_dialog.dart';

class AdminInfoPage extends StatefulWidget {
  const AdminInfoPage({super.key});

  @override
  State<AdminInfoPage> createState() => _AdminInfoPageState();
}

class _AdminInfoPageState extends State<AdminInfoPage> {
  final InfoService _infoService = InfoService();
  final UserService _userService = UserService();
  final OfflineReportService _offlineService = OfflineReportService.instance;
  late final Stream<List<CampusInfoModel>> _infosStream;

  bool _isProcessing = false;
  String _loadingMessage = 'Memproses...';

  @override
  void initState() {
    super.initState();
    _infosStream = _infoService.streamInfos();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  String _formatDateTime(DateTime date) {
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
    final dd = date.day.toString().padLeft(2, '0');
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '$dd ${months[date.month - 1]} ${date.year} • $hh.$mm WIB';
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

  Future<String> _resolveAdminName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 'Admin Sarpras';

    String name = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : 'Admin Sarpras';

    try {
      final profile = await _userService
          .getUserProfile(user.uid)
          .timeout(const Duration(seconds: 6));
      if (profile != null && profile.name.trim().isNotEmpty) {
        name = profile.name.trim();
      }
    } catch (_) {}

    return name;
  }

  Future<void> _openInfoFormDialog({CampusInfoModel? existing}) async {
    final isEdit = existing != null;
    final result = await showDialog<({String title, String content})>(
      context: context,
      builder: (_) => _InfoFormDialog(
        dialogTitle: isEdit ? 'Edit Info Kampus' : 'Tambah Info / Pengumuman',
        submitLabel: isEdit ? 'Simpan' : 'Terbitkan',
        initialTitle: existing?.title ?? '',
        initialContent: existing?.content ?? '',
      ),
    );

    if (result == null) return;
    if (isEdit &&
        result.title == existing.title &&
        result.content == existing.content) {
      return;
    }

    setState(() {
      _isProcessing = true;
      _loadingMessage = isEdit
          ? 'Menyimpan perubahan info...'
          : 'Menerbitkan info kampus...';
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

      final adminName = await _resolveAdminName();

      if (isEdit) {
        await _infoService
            .updateInfo(
              id: existing.id,
              title: result.title,
              content: result.content,
              updatedBy: adminName,
            )
            .timeout(const Duration(seconds: 12));

        if (!mounted) return;
        setState(() => _isProcessing = false);

        await SuccessReportDialog.show(
          context,
          title: 'Info Diperbarui',
          message: 'Pengumuman "${result.title}" berhasil diperbarui.',
        );
      } else {
        final infoId = await _infoService
            .addInfo(
              title: result.title,
              content: result.content,
              author: adminName,
            )
            .timeout(const Duration(seconds: 12));

        // Kirim notifikasi ke semua akun mahasiswa (terpisah agar error notif tidak membatalkan info)
        int notifiedCount = 0;
        try {
          notifiedCount =
              await RealtimeNotificationWatcher.sendCampusInfoNotification(
                infoId: infoId,
                title: result.title,
                content: result.content,
                author: adminName,
              ).timeout(const Duration(seconds: 12));
        } catch (_) {}

        // Broadcast push notif FCM ke topic campus_info (semua perangkat mahasiswa)
        bool pushSent = false;
        try {
          pushSent = await FcmService.instance
              .notifyCampusInfo(infoId: infoId)
              .timeout(const Duration(seconds: 8));
        } catch (_) {}

        if (!mounted) return;
        setState(() => _isProcessing = false);

        await SuccessReportDialog.show(
          context,
          title: 'Info Diterbitkan',
          message: notifiedCount > 0
              ? 'Pengumuman "${result.title}" berhasil diterbitkan dan notifikasi dikirim ke $notifiedCount mahasiswa.'
              : (pushSent
                    ? 'Pengumuman "${result.title}" berhasil diterbitkan dan notifikasi push telah dikirim.'
                    : 'Pengumuman "${result.title}" berhasil diterbitkan.'),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showSnack(
        'Gagal menyimpan info kampus: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _confirmDeleteInfo(CampusInfoModel info) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Info Kampus?'),
        content: Text(
          'Yakin ingin menghapus pengumuman "${info.title}"? Informasi ini juga akan hilang dari halaman Info mahasiswa.',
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

    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Menghapus info kampus...';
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

      await _infoService
          .deleteInfo(info.id)
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;
      setState(() => _isProcessing = false);

      await SuccessReportDialog.show(
        context,
        title: 'Info Dihapus',
        message: 'Pengumuman "${info.title}" berhasil dihapus.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      _showSnack(
        'Gagal menghapus info kampus: $e',
        backgroundColor: Colors.redAccent,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return CampusCareLoadingOverlay(
      isLoading: _isProcessing,
      message: _loadingMessage,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Kelola Info Kampus'),
          backgroundColor: AppColors.primaryTeal,
          foregroundColor: Colors.white,
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _isProcessing ? null : () => _openInfoFormDialog(),
          backgroundColor: AppColors.primaryTeal,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Tambah Info'),
        ),
        body: StreamBuilder<List<CampusInfoModel>>(
          stream: _infosStream,
          builder: (context, snapshot) {
            if (!snapshot.hasData &&
                snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CampusCareLoader(
                  size: 54,
                  message: 'Memuat info kampus...',
                ),
              );
            }

            final infos = snapshot.data ?? [];
            return CampusRefreshWrapper(
              topOffset: 10,
              onRefresh: _handleRefresh,
              child: infos.isEmpty
                  ? LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: ClampingScrollPhysics(),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: const Center(
                            child: Text(
                              'Belum ada info atau pengumuman',
                              style: TextStyle(color: AppColors.textGrey),
                            ),
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                      itemCount: infos.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final info = infos[index];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.cardWhite,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      info.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit info',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 34,
                                      minHeight: 34,
                                    ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: AppColors.primaryTeal,
                                      size: 20,
                                    ),
                                    onPressed: _isProcessing
                                        ? null
                                        : () => _openInfoFormDialog(
                                            existing: info,
                                          ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus info',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 34,
                                      minHeight: 34,
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: Colors.redAccent,
                                      size: 20,
                                    ),
                                    onPressed: _isProcessing
                                        ? null
                                        : () => _confirmDeleteInfo(info),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                info.content,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textGrey,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                info.updatedAt != null
                                    ? '${info.author} • ${_formatDateTime(info.createdAt)} (Diedit${info.updatedBy.isNotEmpty ? ' oleh ${info.updatedBy}' : ''})'
                                    : '${info.author} • ${_formatDateTime(info.createdAt)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryTeal.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _InfoFormDialog extends StatefulWidget {
  final String dialogTitle;
  final String submitLabel;
  final String initialTitle;
  final String initialContent;

  const _InfoFormDialog({
    required this.dialogTitle,
    required this.submitLabel,
    required this.initialTitle,
    required this.initialContent,
  });

  @override
  State<_InfoFormDialog> createState() => _InfoFormDialogState();
}

class _InfoFormDialogState extends State<_InfoFormDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _contentCtrl = TextEditingController(text: widget.initialContent);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();
    if (title.isEmpty || content.isEmpty) {
      setState(() => _errorText = 'Judul dan isi informasi wajib diisi.');
      return;
    }
    Navigator.pop(context, (title: title, content: content));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.dialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Judul Info',
                hintText: 'Contoh: Jadwal Perbaikan AC Gedung A',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentCtrl,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Isi Berita / Informasi',
                hintText: 'Tuliskan detail informasi untuk mahasiswa...',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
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
          ),
          onPressed: _submit,
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}
