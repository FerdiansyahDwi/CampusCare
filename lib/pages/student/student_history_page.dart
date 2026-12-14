import 'package:flutter/material.dart';
import 'report_detail.dart';

class StudentHistoryPage extends StatefulWidget {
  const StudentHistoryPage({super.key});

  @override
  State<StudentHistoryPage> createState() => _StudentHistoryPageState();
}

class _StudentHistoryPageState extends State<StudentHistoryPage> {
  final TextEditingController _searchController = TextEditingController();

  String _selectedStatus = 'Semua';

  final List<Map<String, String>> _reports = [
    {
      'room': 'Room R-204',
      'title': 'AC Bocor & Tidak Dingin',
      'reporter': 'Nadia Putri',
      'role': 'Mahasiswa',
      'date': '14 Des 2026, 09:15',
      'description': 'Menunggu verifikasi',
      'status': 'Pending',
      'category': 'AC',
    },
    {
      'room': 'Room R-108',
      'title': 'Kursi Kuliah Sandaran Lepas',
      'reporter': 'Rizky Pratama',
      'role': 'Mahasiswa',
      'date': '13 Des 2026, 14:20',
      'description': 'Ditangani Teknisi',
      'status': 'Diproses',
      'category': 'Kursi',
    },
    {
      'room': 'Room R-302',
      'title': 'Lampu LED Plafon Berkedip',
      'reporter': 'Siti Aminah',
      'role': 'Dosen',
      'date': '12 Des 2026, 11:05',
      'description': 'Selesai diperbaiki',
      'status': 'Selesai',
      'category': 'Lampu',
    },
    {
      'room': 'Lab R-401',
      'title': 'Proyektor Tidak Terkoneksi',
      'reporter': 'Budi Santoso',
      'role': 'Mahasiswa',
      'date': '11 Des 2026, 15:40',
      'description': 'Ganti kabel HDMI',
      'status': 'Diproses',
      'category': 'Proyektor',
    },
    {
      'room': 'Room R-201',
      'title': 'AC Ruang Kelas Kurang Dingin',
      'reporter': 'Dewi Lestari',
      'role': 'Staf Lab',
      'date': '09 Des 2026, 10:00',
      'description': 'Filter dibersihkan',
      'status': 'Selesai',
      'category': 'AC',
    },
    {
      'room': 'Room R-105',
      'title': 'Stop Kontak Meja Longgar',
      'reporter': 'Ahmad Fauzi',
      'role': 'Mahasiswa',
      'date': '08 Des 2026, 13:30',
      'description': 'Menunggu antrean',
      'status': 'Pending',
      'category': 'Listrik',
    },
    {
      'room': 'Room R-204',
      'title': 'AC Mati Total',
      'reporter': 'Andi Wijaya',
      'role': 'Mahasiswa',
      'date': '06 Des 2026, 16:10',
      'description': 'Laporan duplikat',
      'status': 'Ditolak',
      'category': 'AC',
    },
  ];

  final List<String> _filters = [
    'Semua',
    'Pending',
    'Diproses',
    'Selesai',
    'Ditolak',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, String>> get _filteredReports {
    final query = _searchController.text.toLowerCase().trim();

    return _reports.where((report) {
      final matchesStatus =
          _selectedStatus == 'Semua' || report['status'] == _selectedStatus;

      final searchableText = [
        report['room'],
        report['title'],
        report['reporter'],
        report['role'],
        report['category'],
      ].join(' ').toLowerCase();

      final matchesSearch = searchableText.contains(query);

      return matchesStatus && matchesSearch;
    }).toList();
  }

  int _countStatus(String status) {
    return _reports.where((report) => report['status'] == status).length;
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Pending':
        return const Color(0xFF904D00);
      case 'Diproses':
        return const Color(0xFF0053DB);
      case 'Selesai':
        return const Color(0xFF006E2D);
      case 'Ditolak':
        return const Color(0xFFBA1A1A);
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
      case 'Ditolak':
        return const Color(0xFFFFDAD6);
      default:
        return Colors.grey.shade200;
    }
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'AC':
        return Icons.ac_unit_rounded;
      case 'Kursi':
        return Icons.chair_alt_rounded;
      case 'Lampu':
        return Icons.lightbulb_outline_rounded;
      case 'Proyektor':
        return Icons.connected_tv_rounded;
      case 'Listrik':
        return Icons.electrical_services_rounded;
      default:
        return Icons.build_rounded;
    }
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

  
Widget _buildReportCard(Map<String, String> report) {
  final status = report['status']!;
  final statusColor = _statusColor(status);

  return InkWell(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReportDetailPage(
            report: report,

            // Update judul laporan
            onUpdateTitle: (newTitle) {
              setState(() {
                report['title'] = newTitle;
              });
            },

            // Hapus laporan
            onDeleteReport: () {
              setState(() {
                _reports.remove(report);
              });
            },
          ),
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
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFD1E7E4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _categoryIcon(report['category']!),
              size: 30,
              color: const Color(0xFF134E4A),
            ),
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
                        report['room']!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF134E4A),
                        ),
                      ),
                    ),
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
                  report['title']!,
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
                  'Pelapor: ${report['reporter']} (${report['role']})',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF606967),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${report['date']} • ${report['description']}',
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
    final filteredReports = _filteredReports;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F8),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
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
                      IconButton(
                        onPressed: () {},
                        icon: const Icon(
                          Icons.notifications_none_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const CircleAvatar(
                        radius: 18,
                        backgroundColor: Color(0xFFD1E7E4),
                        child: Icon(Icons.person, color: Color(0xFF134E4A)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Cari ruangan, kerusakan, atau pelapor...',
                      hintStyle: const TextStyle(fontSize: 12),
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Main content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Summary cards
                    Row(
                      children: [
                        _buildSummaryCard(
                          'Pending',
                          _countStatus('Pending'),
                          const Color(0xFFFFEBD9),
                          const Color(0xFF904D00),
                        ),
                        const SizedBox(width: 8),
                        _buildSummaryCard(
                          'Diproses',
                          _countStatus('Diproses'),
                          const Color(0xFFE2E8FF),
                          const Color(0xFF0053DB),
                        ),
                        const SizedBox(width: 8),
                        _buildSummaryCard(
                          'Selesai',
                          _countStatus('Selesai'),
                          const Color(0xFFDDF8DF),
                          const Color(0xFF006E2D),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    const SizedBox(height: 0),

                    // Filter chips
                    SizedBox(
                      height: 42,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _filters.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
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
                          'Semua Laporan Pengguna',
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
            ),
          ],
        ),
      ),
    );
  }
}
