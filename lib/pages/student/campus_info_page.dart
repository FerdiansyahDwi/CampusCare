import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/info_service.dart';
import '../../widgets/campus_care_loader.dart';
import '../../widgets/campus_pattern_background.dart';
import '../../widgets/campus_refresh_wrapper.dart';

class CampusInfoPage extends StatefulWidget {
  final bool showBackButton;

  const CampusInfoPage({super.key, this.showBackButton = false});

  @override
  State<CampusInfoPage> createState() => _CampusInfoPageState();
}

class _CampusInfoPageState extends State<CampusInfoPage> {
  final InfoService _infoService = InfoService();
  late final Stream<List<CampusInfoModel>> _infosStream;

  @override
  void initState() {
    super.initState();
    _infosStream = _infoService.streamInfos();
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  String _formatDateTime(DateTime date) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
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
    final dayName = days[date.weekday - 1];
    final d = date.day.toString().padLeft(2, '0');
    final m = months[date.month - 1];
    final y = date.year;
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '$dayName, $d $m $y • $hh.$mm WIB';
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = widget.showBackButton
        ? 28.0 + MediaQuery.paddingOf(context).bottom
        : 112.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CampusPatternBackground(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                widget.showBackButton ? 12 : 20,
                16,
                20,
                22,
              ),
              decoration: const BoxDecoration(
                color: AppColors.primaryTeal,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (widget.showBackButton) ...[
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: 'Kembali',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 38,
                          minHeight: 38,
                        ),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Info & Panduan Kampus',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Jadwal perawatan fasilitas & tata cara pelaporan',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: CampusRefreshWrapper(
                topOffset: 10,
                onRefresh: _handleRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Info Perawatan (Maintenance)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      StreamBuilder<List<CampusInfoModel>>(
                        stream: _infosStream,
                        builder: (context, snapshot) {
                          if (!snapshot.hasData &&
                              snapshot.connectionState ==
                                  ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: CampusCareLoader(
                                  size: 46,
                                  message: 'Memuat pengumuman...',
                                ),
                              ),
                            );
                          }

                          final infos = snapshot.data ?? [];
                          if (snapshot.hasError) {
                            return const Text(
                              'Gagal memuat pengumuman. Periksa koneksi internet.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textGrey,
                              ),
                            );
                          }
                          if (infos.isEmpty) {
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.cardWhite,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text(
                                'Belum ada pengumuman atau info perawatan terbaru.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            );
                          }

                          return Column(
                            children: infos.map((info) {
                              return Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.amber.shade300,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.campaign_outlined,
                                      color: Colors.amber,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            info.title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13.5,
                                              color: AppColors.textDark,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            info.content,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textGrey,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            info.updatedAt != null
                                                ? '${info.author} • ${_formatDateTime(info.createdAt)} (Diedit)'
                                                : '${info.author} • ${_formatDateTime(info.createdAt)}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.amber.shade900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'Cara Melaporkan Kerusakan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _stepCard(
                        '1',
                        'Scan QR Ruangan',
                        'Arahkan kamera ke stiker QR di pintu/dinding kelas.',
                      ),
                      const SizedBox(height: 10),
                      _stepCard(
                        '2',
                        'Foto & Deskripsi',
                        'Ambil foto fasilitas rusak dan tulis keluhan singkat.',
                      ),
                      const SizedBox(height: 10),
                      _stepCard(
                        '3',
                        'Pantau Progres',
                        'Cek status perbaikan hingga muncul foto bukti selesai.',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepCard(String number, String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: AppColors.lightTeal,
            child: Text(
              number,
              style: const TextStyle(
                color: AppColors.primaryTeal,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textGrey,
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
