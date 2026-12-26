import 'package:flutter/material.dart';

import '../../core/app_colors.dart';

class RecentReportsSection extends StatelessWidget {
  final List reports;
  final ValueChanged<int> onReportTap;
  final VoidCallback? onViewAllTap;

  const RecentReportsSection({
    super.key,
    required this.reports,
    required this.onReportTap,
    this.onViewAllTap,
  });

  Color _getStatusColor(String status) {
    if (status == 'Diproses') return AppColors.statusProgress;
    if (status == 'Selesai') return AppColors.statusDone;
    return AppColors.statusPending;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Laporan Saya',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              TextButton(
                onPressed: onViewAllTap,
                child: const Text(
                  'Lihat Semua',
                  style: TextStyle(color: AppColors.primaryTeal, fontSize: 13),
                ),
              ),
            ],
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: reports.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final report = reports[index];
              final status = report['status'] ?? 'Pending';
              final badgeColor = _getStatusColor(status);
              final imageUrl = (report['imageUrl'] ?? '').toString();

              return GestureDetector(
                onTap: () => onReportTap(index),
                child: Container(
                  padding: const EdgeInsets.all(14),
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
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: imageUrl.isNotEmpty
                            ? Image.network(
                                imageUrl,
                                width: 56,
                                height: 56,
                                cacheWidth: 180,
                                gaplessPlayback: true,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  width: 56,
                                  height: 56,
                                  color: AppColors.lightTeal,
                                  child: const Icon(
                                    Icons.image_outlined,
                                    color: AppColors.primaryTeal,
                                  ),
                                ),
                              )
                            : Container(
                                width: 56,
                                height: 56,
                                color: AppColors.lightTeal,
                                child: const Icon(
                                  Icons.image_outlined,
                                  color: AppColors.primaryTeal,
                                ),
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              report['room'] ?? '',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryTeal,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              report['title'] ?? '',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              report['date'] ?? '',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
