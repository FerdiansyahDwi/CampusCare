import 'package:flutter/material.dart';

import '../../core/app_colors.dart';

class FacilityCategoryItem {
  final String key;
  final String label;
  final IconData icon;

  const FacilityCategoryItem({
    required this.key,
    required this.label,
    required this.icon,
  });
}

const List<FacilityCategoryItem> kPrimaryFacilityCategories = [
  FacilityCategoryItem(
    key: 'AC',
    label: 'AC / Pendingin',
    icon: Icons.ac_unit_rounded,
  ),
  FacilityCategoryItem(
    key: 'Kursi',
    label: 'Kursi & Meja',
    icon: Icons.chair_outlined,
  ),
  FacilityCategoryItem(
    key: 'Lampu',
    label: 'Lampu & Listrik',
    icon: Icons.lightbulb_outline_rounded,
  ),
  FacilityCategoryItem(
    key: 'Proyektor',
    label: 'Proyektor & Lab',
    icon: Icons.videocam_outlined,
  ),
];

const FacilityCategoryItem kOtherFacilityCategory = FacilityCategoryItem(
  key: 'Lainnya',
  label: 'Lainnya',
  icon: Icons.more_horiz_rounded,
);

/// Cek apakah field `category` dari sebuah laporan cocok dengan kategori terpilih.
bool matchesFacilityCategory(String reportCategory, String selectedKey) {
  final rc = reportCategory.trim().toLowerCase();
  final sk = selectedKey.trim().toLowerCase();

  if (sk == 'ac') {
    if (rc.startsWith('lainnya')) return false;
    return rc == 'ac' ||
        rc == 'ac / pendingin' ||
        RegExp(r'\bac\b').hasMatch(rc) ||
        rc.contains('pendingin');
  }
  if (sk == 'kursi') {
    if (rc.startsWith('lainnya')) return false;
    return rc == 'kursi' ||
        rc == 'kursi & meja' ||
        rc.contains('kursi') ||
        rc.contains('meja');
  }
  if (sk == 'lampu') {
    if (rc.startsWith('lainnya')) return false;
    return rc == 'lampu' ||
        rc == 'lampu & listrik' ||
        rc.contains('lampu') ||
        rc.contains('listrik');
  }
  if (sk == 'proyektor') {
    if (rc.startsWith('lainnya')) return false;
    return rc == 'proyektor' ||
        rc == 'proyektor & lab' ||
        rc.contains('proyektor');
  }
  if (sk == 'lainnya') {
    return rc.startsWith('lainnya') ||
        (!matchesFacilityCategory(reportCategory, 'AC') &&
            !matchesFacilityCategory(reportCategory, 'Kursi') &&
            !matchesFacilityCategory(reportCategory, 'Lampu') &&
            !matchesFacilityCategory(reportCategory, 'Proyektor'));
  }

  // Untuk filter sub-kategori custom (misal: "Pintu", "Tembok", dll.)
  return rc == sk || rc == 'lainnya - $sk' || rc.contains(sk);
}

class FacilityCategoryGrid extends StatelessWidget {
  final ValueChanged<FacilityCategoryItem>? onCategoryTap;
  final VoidCallback? onMoreTap;

  const FacilityCategoryGrid({super.key, this.onCategoryTap, this.onMoreTap});

  @override
  Widget build(BuildContext context) {
    final items = kPrimaryFacilityCategories;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Kategori Fasilitas',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              TextButton(
                onPressed: onMoreTap,
                child: const Text(
                  'Lainnya',
                  style: TextStyle(color: AppColors.primaryTeal, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: _buildCategoryCard(items[0])),
              const SizedBox(width: 12),
              Expanded(child: _buildCategoryCard(items[1])),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildCategoryCard(items[2])),
              const SizedBox(width: 12),
              Expanded(child: _buildCategoryCard(items[3])),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(FacilityCategoryItem item) {
    return Material(
      color: AppColors.cardWhite,
      borderRadius: BorderRadius.circular(16),
      elevation: 0.5,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        splashColor: AppColors.primaryTeal.withValues(alpha: 0.08),
        highlightColor: AppColors.primaryTeal.withValues(alpha: 0.04),
        onTap: onCategoryTap == null ? null : () => onCategoryTap!(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.lightTeal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: AppColors.primaryTeal, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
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
