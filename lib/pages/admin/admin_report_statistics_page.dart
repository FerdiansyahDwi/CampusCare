import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/report_model.dart';
import '../../services/report_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/campus_refresh_wrapper.dart';

class AdminReportStatisticsPage extends StatefulWidget {
  const AdminReportStatisticsPage({super.key});

  @override
  State<AdminReportStatisticsPage> createState() =>
      _AdminReportStatisticsPageState();
}

class _AdminReportStatisticsPageState extends State<AdminReportStatisticsPage> {
  final ReportService _reportService = ReportService();
  late final Stream<List<ReportModel>> _reportsStream;
  String _selectedPeriod = 'Semua';

  @override
  void initState() {
    super.initState();
    _reportsStream = _reportService.streamAllReports();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  List<ReportModel> _filterByPeriod(List<ReportModel> reports) {
    if (_selectedPeriod == 'Semua') return reports;
    final now = DateTime.now();
    final days = _selectedPeriod == '7 Hari' ? 7 : 30;
    final cutoff = now.subtract(Duration(days: days));
    return reports.where((r) => !r.createdAt.isBefore(cutoff)).toList();
  }

  String _groupCategory(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.startsWith('lainnya')) return 'Lainnya';
    if (lower == 'ac' ||
        lower == 'ac / pendingin' ||
        RegExp(r'\bac\b').hasMatch(lower) ||
        lower.contains('pendingin')) {
      return 'AC';
    }
    if (lower.contains('kursi') || lower.contains('meja')) return 'Kursi';
    if (lower.contains('lampu') || lower.contains('listrik')) return 'Lampu';
    if (lower.contains('proyektor')) return 'Proyektor';
    return 'Lainnya';
  }

  @override
  Widget build(BuildContext context) {
    final periods = ['Semua', '30 Hari', '7 Hari'];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Statistik Laporan',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primaryTeal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: CampusPatternBackground(
        child: StreamBuilder<List<ReportModel>>(
          stream: _reportsStream,
          builder: (context, snapshot) {
            if (!snapshot.hasData &&
                snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CampusCareLoader(
                  message: 'Menghitung statistik laporan...',
                ),
              );
            }

            final allReports = snapshot.data ?? [];
            final filtered = _filterByPeriod(allReports);

            final total = filtered.length;
            final pending = filtered.where((r) => r.status == 'Pending').length;
            final progress = filtered
                .where((r) => r.status == 'Diproses')
                .length;
            final done = filtered.where((r) => r.status == 'Selesai').length;
            final completionRate = total == 0 ? 0.0 : done / total;

            final categoryOrder = [
              'AC',
              'Kursi',
              'Lampu',
              'Proyektor',
              'Lainnya',
            ];
            final Map<String, int> categoryCounts = {
              for (final k in categoryOrder) k: 0,
            };
            for (final r in filtered) {
              final key = _groupCategory(r.category);
              categoryCounts[key] = (categoryCounts[key] ?? 0) + 1;
            }

            final Map<String, int> roomCounts = {};
            for (final r in filtered) {
              final label = r.roomName.isNotEmpty
                  ? '${r.roomCode} • ${r.roomName}'
                  : r.roomCode;
              roomCounts[label] = (roomCounts[label] ?? 0) + 1;
            }
            final topRooms = roomCounts.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            final displayRooms = topRooms.take(5).toList();

            return CampusRefreshWrapper(
              topOffset: 10,
              onRefresh: _handleRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                children: [
                  // Filter Periode
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: Row(
                      children: periods.map((period) {
                        final isSelected = _selectedPeriod == period;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(period),
                            selected: isSelected,
                            showCheckmark: false,
                            selectedColor: AppColors.primaryTeal,
                            backgroundColor: AppColors.cardWhite,
                            labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textDark,
                            ),
                            side: BorderSide(
                              color: isSelected
                                  ? AppColors.primaryTeal
                                  : Colors.grey.shade300,
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedPeriod = period),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Ringkasan Total & Tingkat Penyelesaian
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.primaryTeal,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Laporan Ditangani & Masuk',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$total',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${(completionRate * 100).round()}% selesai',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: completionRate,
                            minHeight: 8,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.2,
                            ),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF81E6B2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Grid Status 3 Kolom
                  Row(
                    children: [
                      _buildMiniStatCard(
                        label: 'Pending',
                        value: pending,
                        bgColor: const Color(0xFFFFF3E0),
                        fgColor: const Color(0xFFE65100),
                      ),
                      const SizedBox(width: 10),
                      _buildMiniStatCard(
                        label: 'Diproses',
                        value: progress,
                        bgColor: const Color(0xFFE3F2FD),
                        fgColor: const Color(0xFF1565C0),
                      ),
                      const SizedBox(width: 10),
                      _buildMiniStatCard(
                        label: 'Selesai',
                        value: done,
                        bgColor: const Color(0xFFE8F5E9),
                        fgColor: const Color(0xFF2E7D32),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Proporsi Status
                  _buildCardContainer(
                    title: 'Proporsi Status',
                    child: Column(
                      children: [
                        _buildProgressRow(
                          label: 'Pending',
                          count: pending,
                          total: total,
                          color: const Color(0xFFE65100),
                        ),
                        const SizedBox(height: 10),
                        _buildProgressRow(
                          label: 'Diproses',
                          count: progress,
                          total: total,
                          color: const Color(0xFF1565C0),
                        ),
                        const SizedBox(height: 10),
                        _buildProgressRow(
                          label: 'Selesai',
                          count: done,
                          total: total,
                          color: const Color(0xFF2E7D32),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Berdasarkan Kategori Fasilitas
                  _buildCardContainer(
                    title: 'Laporan per Kategori Fasilitas',
                    child: Column(
                      children: categoryOrder.map((cat) {
                        final count = categoryCounts[cat] ?? 0;
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: cat == categoryOrder.last ? 0 : 10,
                          ),
                          child: _buildProgressRow(
                            label: cat,
                            count: count,
                            total: total,
                            color: AppColors.primaryTeal,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Tren 6 Bulan Terakhir
                  _buildMonthlyTrendCard(allReports),
                  const SizedBox(height: 16),

                  // Top 5 Ruangan
                  _buildCardContainer(
                    title: 'Ruangan Paling Sering Dilaporkan',
                    child: displayRooms.isEmpty
                        ? const Text(
                            'Belum ada data laporan pada periode ini.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textGrey,
                            ),
                          )
                        : Column(
                            children: List.generate(displayRooms.length, (
                              index,
                            ) {
                              final entry = displayRooms[index];
                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom: index == displayRooms.length - 1
                                      ? 0
                                      : 10,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: AppColors.lightTeal,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${index + 1}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primaryTeal,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        entry.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textDark,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${entry.value} laporan',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primaryTeal,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMonthlyTrendCard(List<ReportModel> allReports) {
    const shortMonths = [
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
    final buckets = List.generate(6, (i) {
      final dt = DateTime(now.year, now.month - (5 - i), 1);
      final count = allReports
          .where(
            (r) => r.createdAt.year == dt.year && r.createdAt.month == dt.month,
          )
          .length;
      return (label: shortMonths[dt.month - 1], count: count);
    });

    final maxCount = buckets.fold<int>(
      1,
      (prev, item) => item.count > prev ? item.count : prev,
    );

    return _buildCardContainer(
      title: 'Tren Laporan 6 Bulan Terakhir',
      child: SizedBox(
        height: 145,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: buckets.map((b) {
            final barHeight = b.count == 0
                ? 6.0
                : (b.count / maxCount) * 86.0 + 10.0;
            return Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${b.count}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 24,
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: b.count == 0
                          ? Colors.grey.shade200
                          : AppColors.primaryTeal,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    b.label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildMiniStatCard({
    required String label,
    required int value,
    required Color bgColor,
    required Color fgColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: fgColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardContainer({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildProgressRow({
    required String label,
    required int count,
    required int total,
    required Color color,
  }) {
    final ratio = total == 0 ? 0.0 : count / total;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            Text(
              '$count (${(ratio * 100).round()}%)',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textGrey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
