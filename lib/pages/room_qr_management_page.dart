import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/room_model.dart';
import '../services/qr_download_service.dart';
import '../services/room_service.dart';
import '../widgets/campus_care_loader.dart';
import '../widgets/campus_refresh_wrapper.dart';
import '../widgets/qr_sticker_preview.dart';
import '../widgets/room_card.dart';
import '../widgets/success_report_dialog.dart';

class RoomQrManagementPage extends StatefulWidget {
  const RoomQrManagementPage({super.key});

  @override
  State<RoomQrManagementPage> createState() => _RoomQrManagementPageState();
}

class _RoomQrManagementPageState extends State<RoomQrManagementPage> {
  final GlobalKey _stickerKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  final RoomService _roomService = RoomService();
  late final Stream<QuerySnapshot> _roomsStream;

  bool _isDownloading = false;
  RoomModel? _selectedRoom;

  @override
  void initState() {
    super.initState();
    _roomsStream = _roomService.streamRooms();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  void _selectRoom(RoomModel room) {
    if (_selectedRoom?.code == room.code) {
      _scrollToPreview();
      return;
    }
    setState(() => _selectedRoom = room);
    _scrollToPreview();
  }

  void _scrollToPreview() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 280), () {
        if (!mounted || !_scrollController.hasClients) return;
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      });
    });
  }

  void _showAddRoomDialog() {
    final pageContext = context;
    final codeController = TextEditingController();
    final nameController = TextEditingController();
    final locationController = TextEditingController();
    bool isSaving = false;
    String? dialogError;

    showDialog(
      context: pageContext,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add New Room'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Room Code (e.g. R-301)',
                ),
              ),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Room Name'),
              ),
              TextField(
                controller: locationController,
                decoration: const InputDecoration(
                  labelText: 'Location (Floor & Building)',
                ),
              ),
              if (dialogError != null) ...[
                const SizedBox(height: 10),
                Text(
                  dialogError!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryTeal,
                foregroundColor: Colors.white,
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      final code = codeController.text.trim().toUpperCase();
                      final name = nameController.text.trim();
                      final location = locationController.text.trim().isEmpty
                          ? '1st Floor, Building A'
                          : locationController.text.trim();

                      if (code.isEmpty || name.isEmpty) {
                        setDialogState(
                          () => dialogError =
                              'Kode dan nama ruangan wajib diisi.',
                        );
                        return;
                      }
                      if (!RoomService.isValidRoomCode(code)) {
                        setDialogState(
                          () => dialogError = 'Kode hanya boleh huruf, angka, spasi, "-" atau "_".',
                        );
                        return;
                      }

                      setDialogState(() {
                        isSaving = true;
                        dialogError = null;
                      });
                      try {
                        await _roomService.addRoom(
                          code: code,
                          roomName: name,
                          building: location,
                        );

                        if (!mounted) return;
                        setState(() {
                          _selectedRoom = RoomModel(
                            id: code,
                            code: code,
                            name: name,
                            location: location,
                          );
                        });
                        _scrollToPreview();

                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);

                        if (!pageContext.mounted) return;
                        await SuccessReportDialog.show(
                          pageContext,
                          title: 'Ruangan & QR Berhasil Dibuat!',
                          message:
                              'Stiker QR untuk $code ($name) siap diunduh atau dicetak.',
                          autoCloseDuration: const Duration(milliseconds: 2000),
                        );
                      } catch (e) {
                        setDialogState(() {
                          isSaving = false;
                          dialogError = 'Gagal menyimpan ruangan: $e';
                        });
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleDownloadPng() async {
    if (_selectedRoom == null || _isDownloading) return;

    setState(() => _isDownloading = true);
    try {
      final safeCode = _selectedRoom!.code.replaceAll(
        RegExp(r'[^a-zA-Z0-9_-]'),
        '_',
      );
      final savedName = await QrDownloadService.saveStickerAsPng(
        boundaryKey: _stickerKey,
        fileName: 'CampusCare_$safeCode',
      );

      if (!mounted) return;
      if (savedName != null) {
        await SuccessReportDialog.show(
          context,
          title: 'QR Berhasil Disimpan!',
          message: 'File $savedName telah tersimpan di Galeri HP kamu.',
          autoCloseDuration: const Duration(milliseconds: 2000),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal membuat gambar stiker.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengunduh PNG: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CampusCareLoadingOverlay(
        isLoading: _isDownloading,
        message: 'Menyimpan stiker QR...',
        child: SafeArea(
          child: CampusRefreshWrapper(
            topOffset: 8,
            onRefresh: _handleRefresh,
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Room & QR Management',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _showAddRoomDialog,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'Add Room',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryTeal,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Daftar Ruangan Real-Time dari Firestore (tanpa reset stream)
                  StreamBuilder<QuerySnapshot>(
                    stream: _roomsStream,
                    builder: (context, snapshot) {
                      if (!snapshot.hasData &&
                          snapshot.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: CampusCareLoader(
                              size: 52,
                              message: 'Memuat daftar ruangan...',
                            ),
                          ),
                        );
                      }

                      final docs = snapshot.data?.docs ?? [];
                      if (docs.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: Text(
                              'Belum ada ruangan di Firestore. Klik Add Room untuk menambahkan.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }

                      final rooms = docs.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return RoomModel(
                          id: doc.id,
                          code: data['code'] ?? doc.id,
                          name: data['roomName'] ?? '',
                          location: data['building'] ?? '',
                        );
                      }).toList();

                      return Column(
                        children: rooms
                            .map(
                              (room) => RoomCard(
                                room: room,
                                onViewQr: () => _selectRoom(room),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),

                  // Preview Stiker QR dengan transisi halus (satu instance GlobalKey)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _selectedRoom == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey<String>(_selectedRoom!.code),
                              tween: Tween<double>(begin: 0.0, end: 1.0),
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) {
                                return Opacity(
                                  opacity: value,
                                  child: Transform.translate(
                                    offset: Offset(0, 12 * (1 - value)),
                                    child: Transform.scale(
                                      scale: 0.98 + (0.02 * value),
                                      child: child,
                                    ),
                                  ),
                                );
                              },
                              child: QrStickerPreview(
                                room: _selectedRoom!,
                                stickerBoundaryKey: _stickerKey,
                                onClose: () =>
                                    setState(() => _selectedRoom = null),
                                onDownloadPng: _handleDownloadPng,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
