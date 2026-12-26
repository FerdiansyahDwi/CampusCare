import 'package:campus_care/widgets/campus_pattern_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_colors.dart';

class CampusLoginBackground extends StatelessWidget {
  final Widget child;

  const CampusLoginBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Stack(
        children: [
          // 1. Dasar putih + corak tipis CampusCare (sama seperti halaman lain)
          Positioned.fill(
            child: CampusPatternBackground(child: const SizedBox.expand()),
          ),

          // 2. Gradasi hijau tipis di atas & bawah (area tengah tetap putih bersih)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.36, 0.66, 1.0],
                    colors: [
                      AppColors.primaryTeal.withValues(alpha: 0.14),
                      Colors.transparent,
                      Colors.transparent,
                      AppColors.primaryTeal.withValues(alpha: 0.11),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Glow radial & cincin tipis pojok kanan atas
          Positioned(
            top: -110,
            right: -95,
            child: IgnorePointer(
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primaryTeal.withValues(alpha: 0.16),
                      AppColors.primaryTeal.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: -55,
            right: -45,
            child: IgnorePointer(
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primaryTeal.withValues(alpha: 0.09),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),

          // 4. Glow radial & cincin tipis pojok kiri bawah
          Positioned(
            bottom: -120,
            left: -100,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primaryTeal.withValues(alpha: 0.14),
                      AppColors.primaryTeal.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -48,
            left: -40,
            child: IgnorePointer(
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primaryTeal.withValues(alpha: 0.08),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),

          // 5. Konten halaman login
          SafeArea(child: child),
        ],
      ),
    );
  }
}
