import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/smooth_route.dart';
import '../../models/report_model.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/campus_refresh_wrapper.dart';
import 'admin_info_page.dart';
import 'admin_profile_page.dart';
import 'admin_report_detail_page.dart';

class AdminDashboardPage extends StatefulWidget {
  final VoidCallback? onProfileTap;

  const AdminDashboardPage({super.key, this.onProfileTap});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final ReportService _reportService = ReportService();
  late final Stream<List<ReportModel>> _reportsStream;
  String _selectedFilter = 'Semua';

  @override
  void initState() {
    super.initState();
    _reportsStream = _reportService.streamAllReports();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  String _formatShortDate(DateTime date) {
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
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour.$minute WIB';
    }
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CampusPatternBackground(
        child: StreamBuilder<List<ReportModel>>(
          stream: _reportsStream,
          builder: (context, snapshot) {
            final allReports = snapshot.data ?? [];

            // Hitung ringkasan jumlah status secara real-time
            final pendingCount = allReports
                .where((r) => r.status == 'Pending')
                .length;
            final progressCount = allReports
                .where((r) => r.status == 'Diproses')
                .length;
            final doneCount = allReports
                .where((r) => r.status == 'Selesai')
                .length;

            // Filter daftar laporan sesuai chip yang dipilih
            final filteredReports = _selectedFilter == 'Semua'
                ? allReports
                : allReports.where((r) => r.status == _selectedFilter).toList();

            return Column(
              children: [
                _buildTopHeader(
                  pendingCount: pendingCount,
                  progressCount: progressCount,
                  doneCount: doneCount,
                ),
                Expanded(
                  child:
                      !snapshot.hasData &&
                          snapshot.connectionState == ConnectionState.waiting
                      ? const SingleChildScrollView(
                          physics: NeverScrollableScrollPhysics(),
                          child: ReportListSkeleton(
                            itemCount: 5,
                            padding: EdgeInsets.fromLTRB(20, 16, 20, 20),
                          ),
                        )
                      : CampusRefreshWrapper(
                          topOffset: 10,
                          onRefresh: _handleRefresh,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: ClampingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
                            children: [
                              _buildFilterTabs(),
                              const SizedBox(height: 18),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Laporan Masuk',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    child: Text(
                                      '${filteredReports.length} laporan',
                                      key: ValueKey<int>(
                                        filteredReports.length,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textGrey,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (filteredReports.isEmpty)
                                _buildEmptyState()
                              else
                                ...List.generate(
                                  filteredReports.length,
                                  (index) => _buildAnimatedReportCard(
                                    filteredReports[index],
                                    index,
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

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 46,
            color: AppColors.primaryTeal.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 10),
          const Text(
            'Belum ada laporan pada kategori ini',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Laporan fasilitas rusak dari mahasiswa akan otomatis muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textGrey),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader({
    required int pendingCount,
    required int progressCount,
    required int doneCount,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 52, 20, 22),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Panel Petugas Sarpras',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Halo, Admin',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  // Tombol lonceng -> Kelola Info / Blog Kampus
                  Material(
                    color: Colors.white.withValues(alpha: 0.15),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        Navigator.push(
                          context,
                          SmoothPageRoute(page: const AdminInfoPage()),
                        );
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(9),
                        child: Icon(
                          Icons.notifications_none_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Tombol profil -> Tab Profil Admin
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap:
                          widget.onProfileTap ??
                          () {
                            Navigator.push(
                              context,
                              SmoothPageRoute(page: const AdminProfilePage()),
                            );
                          },
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.admin_panel_settings_rounded,
                          color: AppColors.primaryTeal,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                _buildStatBox(
                  count: '$pendingCount',
                  label: 'Pending',
                  bgColor: const Color(0xFFFFF3E0),
                  textColor: const Color(0xFFE65100),
                ),
                const SizedBox(width: 10),
                _buildStatBox(
                  count: '$progressCount',
                  label: 'Diproses',
                  bgColor: const Color(0xFFE3F2FD),
                  textColor: const Color(0xFF1565C0),
                ),
                const SizedBox(width: 10),
                _buildStatBox(
                  count: '$doneCount',
                  label: 'Selesai',
                  bgColor: const Color(0xFFE8F5E9),
                  textColor: const Color(0xFF2E7D32),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required String count,
    required String label,
    required Color bgColor,
    required Color textColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTabs() {
    final filters = ['Semua', 'Pending', 'Diproses', 'Selesai'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      child: Row(
        children: filters.map((filter) {
          final isSelected = _selectedFilter == filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _selectedFilter = filter),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryTeal
                      : AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primaryTeal
                        : Colors.grey.shade300,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.primaryTeal.withValues(
                              alpha: 0.22,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : [],
                ),
                child: Text(
                  filter,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textDark,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAnimatedReportCard(ReportModel report, int index) {
    final clampedIndex = index > 8 ? 8 : index;
    return TweenAnimationBuilder<double>(
      key: ValueKey('${_selectedFilter}_${report.id}'),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 260 + (clampedIndex * 60)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - value)),
            child: child,
          ),
        );
      },
      child: _buildReportCard(report),
    );
  }

  Widget _buildReportCard(ReportModel report) {
    final status = report.status;

    Color badgeBg;
    Color badgeText;
    if (status == 'Diproses') {
      badgeBg = const Color(0xFFE3F2FD);
      badgeText = const Color(0xFF1565C0);
    } else if (status == 'Selesai') {
      badgeBg = const Color(0xFFE8F5E9);
      badgeText = const Color(0xFF2E7D32);
    } else {
      badgeBg = const Color(0xFFFFF3E0);
      badgeText = const Color(0xFFE65100);
    }

    final roomDisplay = report.roomName.isNotEmpty
        ? 'Ruang ${report.roomCode} • ${report.roomName}'
        : 'Ruang ${report.roomCode}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        elevation: 0.5,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: AppColors.primaryTeal.withValues(alpha: 0.08),
          highlightColor: AppColors.primaryTeal.withValues(alpha: 0.04),
          onTap: () {
            Navigator.push(
              context,
              SmoothPageRoute(page: AdminReportDetailPage(report: report)),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: report.imageUrl.isNotEmpty
                      ? Image.network(
                          report.imageUrl,
                          width: 58,
                          height: 58,
                          fit: BoxFit.cover,
                          cacheWidth: 160,
                          gaplessPlayback: true,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildThumbPlaceholder(),
                        )
                      : _buildThumbPlaceholder(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              roomDisplay,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textDark,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: badgeText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${report.category} • ${report.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        report.handledByName.isNotEmpty
                            ? '${report.userName} • ${_formatShortDate(report.createdAt)}\nDitangani: ${report.handledByName}'
                            : '${report.userName} • ${_formatShortDate(report.createdAt)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbPlaceholder() {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: AppColors.primaryTeal.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.image_outlined,
        color: AppColors.primaryTeal,
        size: 28,
      ),
    );
  }
}
