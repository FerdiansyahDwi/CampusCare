import 'package:flutter/material.dart';
import '../../core/app_colors.dart';

class StatusTimelineCard extends StatelessWidget {
  final String currentStatus;

  const StatusTimelineCard({super.key, required this.currentStatus});

  @override
  Widget build(BuildContext context) {
    final isDiproses = currentStatus == 'Diproses' || currentStatus == 'Selesai';
    final isSelesai = currentStatus == 'Selesai';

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
          const Text(
            'Progres Penanganan',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 16),
          _buildStep(
            title: 'Laporan Terkirim (Pending)',
            subtitle: 'Menunggu verifikasi dari Admin Sarpras',
            isActive: true,
            isLast: false,
          ),
          _buildStep(
            title: 'Sedang Diproses',
            subtitle: 'Teknisi ditugaskan untuk memperbaiki fasilitas',
            isActive: isDiproses,
            isLast: false,
          ),
          _buildStep(
            title: 'Perbaikan Selesai',
            subtitle: 'Fasilitas telah diperbaiki & diverifikasi',
            isActive: isSelesai,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildStep({
    required String title,
    required String subtitle,
    required bool isActive,
    required bool isLast,
  }) {
    final color = isActive ? AppColors.primaryTeal : Colors.grey.shade300;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isActive ? AppColors.primaryTeal : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
              ),
              child: isActive
                  ? const Icon(Icons.check, size: 13, color: Colors.white)
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 32,
                color: color,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: isActive ? AppColors.textDark : AppColors.textGrey,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}