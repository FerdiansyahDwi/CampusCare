import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/report_model.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/campus_refresh_wrapper.dart';
import '../../widgets/student/dashboard_header.dart';
import 'notifications_page.dart';
import 'report_detail.dart';
import 'student_profile_page.dart';

class StudentHistoryPage extends StatefulWidget {
  final VoidCallback? onProfileTap;
  const StudentHistoryPage({super.key, this.onProfileTap});

  @override
  State<StudentHistoryPage> createState() => _StudentHistoryPageState();
}

class _StudentHistoryPageState extends State<StudentHistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  final ReportService _reportService = ReportService();
  late final Stream<List<ReportModel>> _reportsStream;

  String _selectedStatus = 'Semua';

  final List<String> _filters = ['Semua', 'Pending', 'Diproses', 'Selesai'];

  @override
  void initState() {
    super.initState();
    _reportsStream = _reportService.streamAllReports();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  List<ReportModel> _filterReports(List<ReportModel> reports) {
    final query = _searchController.text.toLowerCase().trim();

    return reports.where((report) {
      final matchesStatus =
          _selectedStatus == 'Semua' || report.status == _selectedStatus;

      final searchableText = [
        report.roomCode,
        report.roomName,
        report.title,
        report.userName,
        report.nim,
        report.category,
      ].join(' ').toLowerCase();

      final matchesSearch = searchableText.contains(query);
      return matchesStatus && matchesSearch;
    }).toList();
  }

  int _countStatus(List<ReportModel> reports, String status) {
    return reports.where((report) => report.status == status).length;
  }

  String _formatDate(DateTime date) {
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
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}, $hour:$minute';
  }

  String _defaultNote(String status) {
    switch (status) {
      case 'Pending':
        return 'Menunggu verifikasi';
      case 'Diproses':
        return 'Ditangani Teknisi';
      case 'Selesai':
        return 'Selesai diperbaiki';
      default:
        return '-';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Pending':
        return const Color(0xFF904D00);
      case 'Diproses':
        return const Color(0xFF0053DB);
      case 'Selesai':
        return const Color(0xFF006E2D);
      default:
        return Colors.grey;
    }
  }

  Color _statusBackground(String status) {
    switch (status) {
      case 'Pending':
        return const Color(0xFFFFDCC3);
      case 'Diproses':
        return const Color(0xFFDBE1FF);
      case 'Selesai':
        return const Color(0xFFC5FFC8);
      default:
        return Colors.grey.shade200;
    }
  }

  IconData _categoryIcon(String category) {
    final lower = category.toLowerCase();
    if (lower.startsWith('lainnya')) {
      return Icons.build_rounded;
    }
    if (lower.contains('ac') || lower.contains('pendingin')) {
      return Icons.ac_unit_rounded;
    }
    if (lower.contains('kursi') || lower.contains('meja')) {
      return Icons.chair_alt_rounded;
    }
    if (lower.contains('lampu')) {
      return Icons.lightbulb_outline_rounded;
    }
    if (lower.contains('proyektor') || lower.contains('tv')) {
      return Icons.connected_tv_rounded;
    }
    if (lower.contains('listrik') || lower.contains('stop kontak')) {
      return Icons.electrical_services_rounded;
    }
    return Icons.build_rounded;
  }

  Widget _buildCategoryIconBox(String category) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: const Color(0xFFD1E7E4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        _categoryIcon(category),
        size: 30,
        color: const Color(0xFF134E4A),
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    int count,
    Color background,
    Color foreground,
  ) {
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedStatus = title;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: foreground,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportCard(ReportModel report) {
    final status = report.status;
    final statusColor = _statusColor(status);
    final roomDisplay = report.roomName.isNotEmpty
        ? '${report.roomCode} • ${report.roomName}'
        : report.roomCode;
    final noteText = report.adminNote.isNotEmpty
        ? report.adminNote
        : _defaultNote(status);
    final reporterText = report.nim.isNotEmpty
        ? 'Pelapor: ${report.userName} (${report.nim})'
        : 'Pelapor: ${report.userName}';

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                ReportDetailPage(report: report, isReadOnly: true),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF134E4A).withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: report.imageUrl.isNotEmpty
                  ? Image.network(
                      report.imageUrl,
                      width: 64,
                      height: 64,
                      cacheWidth: 180,
                      gaplessPlayback: true,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          _buildCategoryIconBox(report.category),
                    )
                  : _buildCategoryIconBox(report.category),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          roomDisplay,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF134E4A),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _statusBackground(status),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    report.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF191C1D),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    reporterText,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF606967),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_formatDate(report.createdAt)} • $noteText',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF606967),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F8F8),
        body: CampusPatternBackground(
          child: Column(
            children: [
              // Header fullscreen sampai status bar
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                decoration: const BoxDecoration(
                  color: Color(0xFF134E4A),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x33134E4A),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'STMIK PPKIA Campus',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFFD1E7E4),
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'Riwayat Laporan',
                                  style: TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DashboardActionButtons(
                            onNotificationTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NotificationsPage(),
                                ),
                              );
                            },
                            onProfileTap:
                                widget.onProfileTap ??
                                () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const StudentProfilePage(),
                                    ),
                                  );
                                },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Cari ruangan atau kerusakan...',
                          hintStyle: const TextStyle(fontSize: 12),
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Main content (real-time Firestore)
              Expanded(
                child: StreamBuilder<List<ReportModel>>(
                  stream: _reportsStream,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData &&
                        snapshot.connectionState == ConnectionState.waiting) {
                      return const SingleChildScrollView(
                        physics: NeverScrollableScrollPhysics(),
                        child: ReportListSkeleton(
                          itemCount: 5,
                          padding: EdgeInsets.fromLTRB(16, 16, 16, 112),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Gagal memuat riwayat laporan: ${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF606967)),
                          ),
                        ),
                      );
                    }

                    final currentUid =
                        FirebaseAuth.instance.currentUser?.uid ?? '';
                    final allReports = snapshot.data ?? [];
                    final myReports = allReports
                        .where((report) => report.userId == currentUid)
                        .toList();
                    final filteredReports = _filterReports(myReports);

                    return CampusRefreshWrapper(
                      topOffset: 10,
                      onRefresh: _handleRefresh,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: ClampingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Summary cards
                            Row(
                              children: [
                                _buildSummaryCard(
                                  'Pending',
                                  _countStatus(myReports, 'Pending'),
                                  const Color(0xFFFFEBD9),
                                  const Color(0xFF904D00),
                                ),
                                const SizedBox(width: 8),
                                _buildSummaryCard(
                                  'Diproses',
                                  _countStatus(myReports, 'Diproses'),
                                  const Color(0xFFE2E8FF),
                                  const Color(0xFF0053DB),
                                ),
                                const SizedBox(width: 8),
                                _buildSummaryCard(
                                  'Selesai',
                                  _countStatus(myReports, 'Selesai'),
                                  const Color(0xFFDDF8DF),
                                  const Color(0xFF006E2D),
                                ),
                              ],
                            ),

                            const SizedBox(height: 20),

                            // Filter chips
                            SizedBox(
                              height: 42,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                physics: const ClampingScrollPhysics(),
                                itemCount: _filters.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final filter = _filters[index];
                                  final selected = _selectedStatus == filter;

                                  return ChoiceChip(
                                    label: Text(filter),
                                    selected: selected,
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedStatus = filter;
                                      });
                                    },
                                    selectedColor: const Color(0xFF134E4A),
                                    backgroundColor: Colors.white,
                                    labelStyle: TextStyle(
                                      color: selected
                                          ? Colors.white
                                          : const Color(0xFF404847),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    side: BorderSide(
                                      color: selected
                                          ? const Color(0xFF134E4A)
                                          : const Color(0xFFDBE4E2),
                                    ),
                                    showCheckmark: false,
                                  );
                                },
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Report list heading
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Riwayat Laporan Saya',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${filteredReports.length} laporan',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF606967),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // Report cards
                            if (filteredReports.isNotEmpty)
                              ...filteredReports.map(_buildReportCard)
                            else
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(28),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Column(
                                  children: [
                                    CircleAvatar(
                                      radius: 26,
                                      backgroundColor: Color(0xFFE0F2F0),
                                      child: Icon(
                                        Icons.history,
                                        color: Color(0xFF134E4A),
                                        size: 28,
                                      ),
                                    ),
                                    SizedBox(height: 12),
                                    Text(
                                      'Tidak ada laporan ditemukan',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SizedBox(height: 6),
                                    Text(
                                      'Coba ubah filter status atau kata kunci pencarian Anda.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF606967),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
