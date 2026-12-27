import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/cloudinary_service.dart';
import '../../services/fcm_service.dart';
import '../../services/notification_service.dart';
import '../../services/offline_report_service.dart';
import '../../services/report_service.dart';
import '../../services/room_service.dart';
import '../../services/user_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/success_report_dialog.dart';

class CreateReportPage extends StatefulWidget {
  final RoomData room;

  const CreateReportPage({super.key, required this.room});

  @override
  State<CreateReportPage> createState() => _CreateReportPageState();
}

class _CreateReportPageState extends State<CreateReportPage> {
  final _cloudinaryService = CloudinaryService();
  final _reportService = ReportService();
  final _userService = UserService();
  final _offlineService = OfflineReportService.instance;
  final _titleController = TextEditingController();
  final _customCategoryController = TextEditingController();
  final _picker = ImagePicker();

  final _categories = const [
    {'label': 'AC', 'icon': Icons.ac_unit_rounded},
    {'label': 'Kursi', 'icon': Icons.chair_outlined},
    {'label': 'Lampu', 'icon': Icons.lightbulb_outline_rounded},
    {'label': 'Proyektor', 'icon': Icons.videocam_outlined},
    {'label': 'Lainnya', 'icon': Icons.build_outlined},
  ];

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  String _selectedCategory = 'AC';
  File? _selectedImage;
  bool _isSubmitting = false;
  bool _isOffline = false;
  String _loadingMessage = 'Mengirim laporan...';

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((_) {
      _checkConnectivity();
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _titleController.dispose();
    _customCategoryController.dispose();
    super.dispose();
  }

  Future<void> _checkConnectivity() async {
    final online = await _offlineService.hasInternetConnection();
    if (!mounted) return;
    if (_isOffline == online) {
      setState(() => _isOffline = !online);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1280,
      );
      if (picked != null) {
        setState(() => _selectedImage = File(picked.path));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih Sumber Foto',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: AppColors.primaryTeal,
                  ),
                ),
                title: const Text('Ambil Foto dari Kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    color: AppColors.primaryTeal,
                  ),
                ),
                title: const Text('Pilih dari Galeri / File'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveOfflineAndClose({
    required String reportId,
    required User user,
    required String userName,
    required String nim,
    required String finalCategory,
    required String title,
    String existingImageUrl = '',
  }) async {
    if (mounted) {
      setState(() => _loadingMessage = 'Menyimpan laporan offline...');
    }

    await _offlineService.saveReportOffline(
      reportId: reportId,
      userId: user.uid,
      userName: userName,
      nim: nim,
      roomCode: widget.room.code,
      roomName: widget.room.roomName,
      category: finalCategory,
      title: title,
      imageFile: _selectedImage,
      existingImageUrl: existingImageUrl,
    );

    if (!mounted) return;
    await SuccessReportDialog.show(
      context,
      title: 'Disimpan Offline',
      message:
          'Tidak ada internet. Laporan "$title" berstatus "Belum Terkirim" dan akan dikirim otomatis saat koneksi kembali.',
      autoCloseDuration: const Duration(milliseconds: 2600),
    );
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _submitReport() async {
    final customFacility = _customCategoryController.text.trim();
    if (_selectedCategory == 'Lainnya' && customFacility.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mohon isi nama fasilitas yang ingin dilaporkan.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Deskripsi kerusakan wajib diisi')),
      );
      return;
    }

    if (_selectedImage == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Foto bukti kerusakan wajib dilampirkan.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final finalCategory = _selectedCategory == 'Lainnya'
        ? 'Lainnya - $customFacility'
        : _selectedCategory;

    setState(() {
      _isSubmitting = true;
      _loadingMessage = 'Memeriksa koneksi...';
    });

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isSubmitting = false);
      return;
    }

    final reportId = _reportService.generateReportId();
    String userName = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!.trim()
        : 'Mahasiswa';
    String nim = '';
    String uploadedImageUrl = '';

    try {
      // Ambil cache profil dulu supaya offline tetap punya nama & NIM
      final cachedProfile = await _offlineService.getCachedUserProfile(
        user.uid,
      );
      if (cachedProfile != null) {
        if (cachedProfile.name.trim().isNotEmpty) {
          userName = cachedProfile.name.trim();
        }
        if (cachedProfile.nim.trim().isNotEmpty) {
          nim = cachedProfile.nim.trim();
        }
      }

      final hasInternet = await _offlineService.hasInternetConnection();
      if (!hasInternet) {
        await _saveOfflineAndClose(
          reportId: reportId,
          user: user,
          userName: userName,
          nim: nim,
          finalCategory: finalCategory,
          title: title,
        );
        return;
      }

      // Online: perbarui profil terbaru dari Firestore & simpan ke cache lokal
      try {
        final profile = await _userService
            .getUserProfile(user.uid)
            .timeout(const Duration(seconds: 8));
        if (profile != null) {
          if (profile.name.trim().isNotEmpty) {
            userName = profile.name.trim();
          }
          if (profile.nim.trim().isNotEmpty) {
            nim = profile.nim.trim();
          }
          await _offlineService.cacheUserProfile(
            userId: user.uid,
            name: userName,
            nim: nim,
          );
        }
      } catch (_) {}

      // Upload foto ke Cloudinary bila ada
      if (_selectedImage != null) {
        if (mounted) {
          setState(() => _loadingMessage = 'Mengunggah foto bukti...');
        }
        uploadedImageUrl = await _cloudinaryService.uploadImage(
          _selectedImage!,
        );
      }

      if (mounted) setState(() => _loadingMessage = 'Mengirim laporan...');

      final report = ReportModel(
        id: reportId,
        userId: user.uid,
        userName: userName,
        nim: nim,
        roomCode: widget.room.code,
        roomName: widget.room.roomName,
        category: finalCategory,
        title: title,
        status: 'Pending',
        imageUrl: uploadedImageUrl,
        adminNote: '',
        repairImageUrl: '',
        createdAt: DateTime.now(),
      );

      await _reportService
          .createReportWithId(reportId, report)
          .timeout(const Duration(seconds: 12));

      // Jalankan notif mahasiswa & push FCM admin secara paralel dan terpisah
      // agar timeout/error notif tidak memicu simpan offline ganda.
      Future<void> safeAddStudentNotif() async {
        try {
          await NotificationService()
              .addNotification(
                userId: user.uid,
                reportId: reportId,
                title: 'Laporan Terkirim',
                message:
                    'Laporan "$title" di ${widget.room.roomName} berhasil dikirim.',
                type: 'create',
              )
              .timeout(const Duration(seconds: 6));
        } catch (_) {}
      }

      Future<void> safePushAdminFcm() async {
        try {
          await FcmService.instance
              .notifyNewReport(reportId: reportId)
              .timeout(const Duration(seconds: 8));
        } catch (_) {}
      }

      await Future.wait([safeAddStudentNotif(), safePushAdminFcm()]);

      if (!mounted) return;
      await SuccessReportDialog.show(
        context,
        reportTitle: title,
        roomName: widget.room.roomName,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (OfflineReportService.isNetworkError(e)) {
        try {
          await _saveOfflineAndClose(
            reportId: reportId,
            user: user,
            userName: userName,
            nim: nim,
            finalCategory: finalCategory,
            title: title,
            existingImageUrl: uploadedImageUrl,
          );
        } catch (saveErr) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyimpan offline: $saveErr')),
          );
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal mengirim laporan: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CampusCareLoadingOverlay(
      isLoading: _isSubmitting,
      message: _loadingMessage,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text(
            'Laporan Kerusakan Baru',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          centerTitle: true,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textDark,
          elevation: 0,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Banner indikator offline bila sedang tidak ada internet
              if (_isOffline) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFFCC80)),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 20,
                        color: Color(0xFFE65100),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Mode Offline: laporan akan disimpan sementara sebagai "Belum Terkirim" dan dikirim otomatis saat internet aktif.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF7B3F00),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 1. Kartu Ruangan Terverifikasi (hasil Scan QR)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3F2F0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.meeting_room_rounded,
                        color: AppColors.primaryTeal,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.room.code} • ${widget.room.roomName}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.room.building,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3F7EC),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 13,
                            color: Color(0xFF1E8E5A),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Verified',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E8E5A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 2. Kategori Fasilitas (Chip Ikon)
              const Text(
                'Kategori Fasilitas',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories.map((cat) {
                  final String label = cat['label'] as String;
                  final IconData icon = cat['icon'] as IconData;
                  final bool isSelected = _selectedCategory == label;
                  return ChoiceChip(
                    selected: isSelected,
                    showCheckmark: false,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    avatar: Icon(
                      icon,
                      size: 16,
                      color: isSelected ? Colors.white : AppColors.primaryTeal,
                    ),
                    label: Text(label),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : AppColors.textDark,
                    ),
                    selectedColor: AppColors.primaryTeal,
                    backgroundColor: AppColors.cardWhite,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primaryTeal
                            : Colors.black12,
                      ),
                    ),
                    onSelected: (_) {
                      setState(() => _selectedCategory = label);
                    },
                  );
                }).toList(),
              ),
              if (_selectedCategory == 'Lainnya') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _customCategoryController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    hintText: 'Tulis nama fasilitas (contoh: Pintu, Tembok, Wastafel)',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Colors.black38,
                    ),
                    prefixIcon: const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: AppColors.primaryTeal,
                    ),
                    filled: true,
                    fillColor: AppColors.cardWhite,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Colors.black12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.primaryTeal.withValues(alpha: 0.3),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primaryTeal,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // 3. Foto Bukti Kerusakan (Kamera / Galeri)
              const Text(
                'Foto Bukti Kerusakan',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 10),
              if (_selectedImage == null)
                InkWell(
                  onTap: _showImageSourceSheet,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    height: 185,
                    decoration: BoxDecoration(
                      color: AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.primaryTeal.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE3F2F0),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.add_a_photo_rounded,
                            size: 30,
                            color: AppColors.primaryTeal,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Ambil Foto atau Pilih File',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Ketuk untuk membuka kamera atau galeri HP',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(18),
                        ),
                        child: Image.file(
                          _selectedImage!,
                          width: double.infinity,
                          height: 200,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: Color(0xFF1E8E5A),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Foto berhasil dilampirkan',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textGrey,
                                  ),
                                ),
                              ],
                            ),
                            TextButton.icon(
                              onPressed: _showImageSourceSheet,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Ganti Foto'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primaryTeal,
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 20),

              // 4. Deskripsi Kerusakan
              const Text(
                'Deskripsi Kerusakan',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Contoh: AC bocor dan tidak dingin saat jam kuliah berlangsung...',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: Colors.black38,
                  ),
                  filled: true,
                  fillColor: AppColors.cardWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.black12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.black12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: AppColors.primaryTeal,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // 5. Tombol Submit Report
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submitReport,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isOffline
                        ? const Color(0xFF455A64)
                        : AppColors.primaryTeal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    _isOffline ? Icons.save_outlined : Icons.send_rounded,
                    size: 19,
                  ),
                  label: Text(
                    _isOffline ? 'Simpan Offline' : 'Kirim Laporan',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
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
}
