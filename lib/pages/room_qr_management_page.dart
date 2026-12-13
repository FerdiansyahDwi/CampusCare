// add David (menambakan file baru untuk qr management page widget)
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../models/room_model.dart';
import '../widgets/qr_sticker_preview.dart';
import '../widgets/room_card.dart';
import '../services/qr_download_service.dart';

class RoomQrManagementPage extends StatefulWidget {
  const RoomQrManagementPage({super.key});

  @override
  State<RoomQrManagementPage> createState() => _RoomQrManagementPageState();
}

class _RoomQrManagementPageState extends State<RoomQrManagementPage> {
  final GlobalKey _stickerKey = GlobalKey();
  int _selectedNavIndex = 1; // Tab aktif: Manage Rooms

  final List<RoomModel> _rooms = [
    const RoomModel(
      id: '1',
      code: 'R-101',
      name: 'Lab Komputer 1',
      location: '1st Floor, Building A',
    ),
    const RoomModel(
      id: '2',
      code: 'R-204',
      name: 'Ruang Teori 2',
      location: '2nd Floor, Building A',
    ),
    const RoomModel(
      id: '3',
      code: 'R-108',
      name: 'Ruang Teori 1',
      location: '1st Floor, Building B',
    ),
  ];

  RoomModel? _selectedRoom;

  @override
  void initState() {
    super.initState();
    // Default menampilkan preview R-204 sesuai desain
    _selectedRoom = _rooms[1];
  }

  void _showAddRoomDialog() {
    final codeController = TextEditingController();
    final nameController = TextEditingController();
    final locationController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeController,
              decoration: const InputDecoration(labelText: 'Room Code (e.g. R-301)'),
            ),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Room Name'),
            ),
            TextField(
              controller: locationController,
              decoration: const InputDecoration(labelText: 'Location (Floor & Building)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryTeal,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (codeController.text.isEmpty || nameController.text.isEmpty) return;
              setState(() {
                final newRoom = RoomModel(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  code: codeController.text.trim(),
                  name: nameController.text.trim(),
                  location: locationController.text.trim().isEmpty
                      ? '1st Floor, Building A'
                      : locationController.text.trim(),
                );
                _rooms.add(newRoom);
                _selectedRoom = newRoom;
              });
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDownloadPng() async {
    if (_selectedRoom == null) return;

    try {
      final safeCode =
          _selectedRoom!.code.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final savedPath = await QrDownloadService.saveStickerAsPng(
        boundaryKey: _stickerKey,
        fileName: 'CampusCare_$safeCode',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedPath != null
                ? 'Berhasil diunduh: CampusCare_$safeCode.png'
                : 'Gagal membuat gambar stiker.',
          ),
          backgroundColor: AppColors.primaryTeal,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengunduh PNG: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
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
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryTeal,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Daftar Ruangan
              ..._rooms.map(
                (room) => RoomCard(
                  room: room,
                  onViewQr: () => setState(() => _selectedRoom = room),
                ),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        backgroundColor: AppColors.cardWhite,
        indicatorColor: AppColors.primaryTeal,
        onDestinationSelected: (index) {
          setState(() => _selectedNavIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.dashboard_rounded, color: Colors.white),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_2_rounded, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.qr_code_2_rounded, color: Colors.white),
            label: 'Manage Rooms',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.person_rounded, color: Colors.white),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}