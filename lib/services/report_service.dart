import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/report_model.dart';

class ReportService {
  final CollectionReference _reportsRef = FirebaseFirestore.instance.collection(
    'reports',
  );

  // 1. STREAM MAHASISWA: Ambil laporan milik user tertentu secara real-time
  Stream<List<ReportModel>> streamUserReports(String userId) {
    return _reportsRef.where('userId', isEqualTo: userId).snapshots().map((
      snapshot,
    ) {
      final list = snapshot.docs
          .map((doc) => ReportModel.fromFirestore(doc))
          .toList();
      // Urutkan dari yang paling baru di sisi Dart (tanpa butuh composite index manual)
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // 2. STREAM ADMIN: Ambil semua laporan masuk dari seluruh mahasiswa
  Stream<List<ReportModel>> streamAllReports() {
    return _reportsRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ReportModel.fromFirestore(doc))
              .toList(),
        );
  }

  // 3. CREATE: Kirim laporan baru dan kembalikan Document ID-nya
  Future<String> createReport(ReportModel report) async {
    final docRef = await _reportsRef.add(report.toMap());
    return docRef.id;
  }

  // Ambil satu laporan berdasarkan ID (untuk navigasi dari notifikasi)
  Future<ReportModel?> getReportById(String reportId) async {
    final cleanId = reportId.trim();
    if (cleanId.isEmpty) return null;

    final doc = await _reportsRef.doc(cleanId).get();
    if (!doc.exists || doc.data() == null) return null;
    return ReportModel.fromFirestore(doc);
  }

  // 4. UPDATE MAHASISWA: Edit deskripsi keluhan (hanya saat status masih 'Pending')
  Future<void> updateReportDescription(String reportId, String newTitle) async {
    await _reportsRef.doc(reportId).update({'title': newTitle.trim()});
  }

  // 5. DELETE MAHASISWA: Batalkan/hapus laporan (hanya saat status masih 'Pending')
  Future<void> deleteReport(String reportId) async {
    await _reportsRef.doc(reportId).delete();
  }

  // 6. UPDATE ADMIN: Ubah status laporan (Diproses / Selesai) + foto bukti perbaikan
  Future<void> updateReportStatus({
    required String reportId,
    required String newStatus,
    String? repairImageUrl,
    String? adminNote,
  }) async {
    final Map<String, dynamic> updates = {'status': newStatus};
    if (repairImageUrl != null && repairImageUrl.isNotEmpty) {
      updates['repairImageUrl'] = repairImageUrl;
    }
    if (adminNote != null) {
      updates['adminNote'] = adminNote.trim();
    }
    await _reportsRef.doc(reportId).update(updates);
  }
}
