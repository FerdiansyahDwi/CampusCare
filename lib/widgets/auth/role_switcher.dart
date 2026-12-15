import 'package:flutter/material.dart';
import '../../core/app_colors.dart';

class RoleSwitcher extends StatelessWidget {
  final bool isStudent;
  final ValueChanged<bool> onRoleChanged;

  const RoleSwitcher({
    super.key,
    required this.isStudent,
    required this.onRoleChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.lightTeal,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTab(
              label: 'Mahasiswa',
              icon: Icons.school_outlined,
              active: isStudent,
              onTap: () => onRoleChanged(true),
            ),
          ),
          Expanded(
            child: _buildTab(
              label: 'Admin / Sarpras',
              icon: Icons.admin_panel_settings_outlined,
              active: !isStudent,
              onTap: () => onRoleChanged(false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: active ? AppColors.primaryTeal : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? Colors.white : AppColors.primaryTeal,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: active ? Colors.white : AppColors.primaryTeal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}