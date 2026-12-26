import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/room_model.dart';
import '../services/qr_download_service.dart';
import '../services/room_service.dart';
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
  final RoomService _roomService = RoomService();
  bool _isDownloading = false;

  RoomModel? _selectedRoom;

  void _showAddRoomDialog() {
    final codeController = TextEditingController();
    final nameController = TextEditingController();
    final locationController = TextEditingController();
    bool isSaving = false;
    String? dialogError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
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

                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);

                        if (!mounted) return;
                        await SuccessReportDialog.show(
                          this.context,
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
      body: SafeArea(
        child: SingleChildScrollView(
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

              // Daftar Ruangan Real-Time dari Firestore
              StreamBuilder<QuerySnapshot>(
                stream: _roomService.streamRooms(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(
                          color: AppColors.primaryTeal,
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
                            onViewQr: () =>
                                setState(() => _selectedRoom = room),
                          ),
                        )
                        .toList(),
                  );
                },
              ),

              // Preview Stiker QR
              if (_selectedRoom != null)
                QrStickerPreview(
                  room: _selectedRoom!,
                  stickerBoundaryKey: _stickerKey,
                  onClose: () => setState(() => _selectedRoom = null),
                  onDownloadPng: _handleDownloadPng,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
