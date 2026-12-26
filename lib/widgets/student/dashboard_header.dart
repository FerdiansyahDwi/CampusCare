import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';

/// Ikon lonceng notifikasi & profil yang dipakai seragam di Home & Riwayat.
class DashboardActionButtons extends StatelessWidget {
  final VoidCallback onNotificationTap;
  final VoidCallback? onProfileTap;

  const DashboardActionButtons({
    super.key,
    required this.onNotificationTap,
    this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: onNotificationTap,
          child: Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_none,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const Positioned(
                right: 7,
                top: 7,
                child: _UnreadNotificationDot(),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onProfileTap,
          child: const CircleAvatar(
            radius: 19,
            backgroundColor: Colors.white,
            child: Icon(Icons.person, color: AppColors.primaryTeal),
          ),
        ),
      ],
    );
  }
}

class DashboardTopBar extends StatelessWidget {
  final VoidCallback onNotificationTap;
  final VoidCallback? onProfileTap;
  final bool showBorder;

  const DashboardTopBar({
    super.key,
    required this.onNotificationTap,
    this.onProfileTap,
    this.showBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: AppColors.primaryTeal,
        border: Border(
          bottom: BorderSide(
            color: showBorder ? const Color(0xFF0B3532) : AppColors.primaryTeal,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lokasi Kampus',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.location_on, color: Colors.white, size: 16),
                    SizedBox(width: 4),
                    Text(
                      'STMIK PPKIA Campus',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            DashboardActionButtons(
              onNotificationTap: onNotificationTap,
              onProfileTap: onProfileTap,
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardBannerSection extends StatelessWidget {
  final VoidCallback onScanTap;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchChanged;

  const DashboardBannerSection({
    super.key,
    required this.onScanTap,
    this.searchController,
    this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      decoration: const BoxDecoration(
        color: AppColors.primaryTeal,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: searchController != null
                ? ValueListenableBuilder<TextEditingValue>(
                    valueListenable: searchController!,
                    builder: (context, value, _) {
                      return TextField(
                        controller: searchController,
                        onChanged: onSearchChanged,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          icon: const Icon(
                            Icons.search,
                            color: AppColors.textGrey,
                          ),
                          hintText: 'Cari laporan atau ruangan...',
                          hintStyle: const TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          suffixIcon: value.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: AppColors.textGrey,
                                    size: 19,
                                  ),
                                  onPressed: () {
                                    searchController!.clear();
                                    onSearchChanged?.call('');
                                    FocusScope.of(context).unfocus();
                                  },
                                )
                              : null,
                        ),
                      );
                    },
                  )
                : TextField(
                    onChanged: onSearchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      icon: Icon(Icons.search, color: AppColors.textGrey),
                      hintText: 'Cari laporan atau ruangan...',
                      hintStyle: TextStyle(
                        color: AppColors.textGrey,
                        fontSize: 14,
                      ),
                      border: InputBorder.none,
                    ),
                  ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.darkTeal,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ADA FASILITAS RUSAK?',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Scan QR ruangan & laporkan kerusakan dalam hitungan detik.',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: onScanTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryTeal,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_scanner, size: 18),
                        label: const Text(
                          'Scan Room QR',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.qr_code_2,
                    size: 54,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardHeader extends StatelessWidget {
  final VoidCallback onScanTap;
  final VoidCallback onNotificationTap;
  final VoidCallback? onProfileTap;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchChanged;

  const DashboardHeader({
    super.key,
    required this.onScanTap,
    required this.onNotificationTap,
    this.onProfileTap,
    this.searchController,
    this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DashboardTopBar(
          onNotificationTap: onNotificationTap,
          onProfileTap: onProfileTap,
        ),
        DashboardBannerSection(
          onScanTap: onScanTap,
          searchController: searchController,
          onSearchChanged: onSearchChanged,
        ),
      ],
    );
  }
}

/// Titik kuning indikator notifikasi belum dibaca (real-time dari Firestore).
class _UnreadNotificationDot extends StatefulWidget {
  const _UnreadNotificationDot();

  @override
  State<_UnreadNotificationDot> createState() => _UnreadNotificationDotState();
}

class _UnreadNotificationDotState extends State<_UnreadNotificationDot> {
  Stream<QuerySnapshot>? _stream;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isNotEmpty) {
      _stream = FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: uid)
          .snapshots();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stream == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: _stream,
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final hasUnread = docs.any((doc) {
          final data = doc.data() as Map<String, dynamic>?;
          return data?['isRead'] == false;
        });

        return IgnorePointer(
          child: AnimatedScale(
            scale: hasUnread ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: Colors.amber,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryTeal, width: 1.4),
              ),
            ),
          ),
        );
      },
    );
  }
}
