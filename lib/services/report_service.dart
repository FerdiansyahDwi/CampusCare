import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/report_model.dart';
import 'offline_report_service.dart';

class ReportService {
  final CollectionReference _reportsRef = FirebaseFirestore.instance.collection(
    'reports',
  );

  // 1. STREAM MAHASISWA: Gabungan laporan Firestore + antrean offline SQLite
  Stream<List<ReportModel>> streamUserReports(String userId) {
    if (userId.isEmpty) return Stream.value(const []);

    late final StreamController<List<ReportModel>> controller;
    StreamSubscription<QuerySnapshot>? remoteSub;
    StreamSubscription<List<ReportModel>>? localSub;
    List<ReportModel> remoteList = const [];
    List<ReportModel> localList = const [];
    bool hasRemote = false;
    bool hasLocal = false;

    void emitMerged() {
      if (controller.isClosed || (!hasRemote && !hasLocal)) return;
      final localIds = localList.map((e) => e.id).toSet();
      final filteredRemote = remoteList.where((r) => !localIds.contains(r.id));
      final merged = <ReportModel>[...localList, ...filteredRemote];
      merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      controller.add(merged);
    }

    controller = StreamController<List<ReportModel>>(
      onListen: () {
        remoteSub = _reportsRef
            .where('userId', isEqualTo: userId)
            .snapshots()
            .listen(
              (snapshot) {
                remoteList = snapshot.docs
                    .map((doc) => ReportModel.fromFirestore(doc))
                    .toList();
                hasRemote = true;
                emitMerged();
              },
              onError: (_, _) {
                hasRemote = true;
                emitMerged();
              },
            );

        localSub = OfflineReportService.instance
            .watchPendingReports(userId)
            .listen(
              (items) {
                localList = items;
                hasLocal = true;
                emitMerged();
              },
              onError: (_, _) {
                hasLocal = true;
                emitMerged();
              },
            );
      },
      onCancel: () async {
        await remoteSub?.cancel();
        await localSub?.cancel();
      },
    );

    return controller.stream;
  }

  // 1b. STREAM SATU LAPORAN (real-time di halaman detail User & Admin)
  Stream<ReportModel?> streamReportById(String reportId) {
    final cleanId = reportId.trim();
    if (cleanId.isEmpty) return Stream.value(null);

    return _reportsRef.doc(cleanId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return ReportModel.fromFirestore(doc);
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

  // 3b. CREATE IDEMPOTENT: Simpan dengan Document ID tertentu (anti duplikat sync)
  Future<void> createReportWithId(String reportId, ReportModel report) async {
    await _reportsRef.doc(reportId).set(report.toMap());
  }

  // Generate ID Firestore secara lokal (tanpa butuh internet)
  String generateReportId() => _reportsRef.doc().id;

  // Ambil satu laporan berdasarkan ID (untuk navigasi notifikasi & validasi status)
  Future<ReportModel?> getReportById(String reportId) async {
    final cleanId = reportId.trim();
    if (cleanId.isEmpty) return null;

    final doc = await _reportsRef.doc(cleanId).get();
    if (!doc.exists || doc.data() == null) return null;
    return ReportModel.fromFirestore(doc);
  }

  // 4. UPDATE MAHASISWA: Edit deskripsi &/atau foto keluhan (khusus status 'Pending')
  Future<void> updateReport({
    required String reportId,
    required String newTitle,
    String? newImageUrl,
  }) async {
    final Map<String, dynamic> updates = {'title': newTitle.trim()};
    if (newImageUrl != null && newImageUrl.isNotEmpty) {
      updates['imageUrl'] = newImageUrl;
    }
    await _reportsRef.doc(reportId).update(updates);
  }

  // 5. DELETE MAHASISWA: Batalkan/hapus laporan (hanya saat status masih 'Pending')
  Future<void> deleteReport(String reportId) async {
    await _reportsRef.doc(reportId).delete();
  }

  // 6. UPDATE ADMIN: Ubah status + foto bukti + catatan + identitas petugas
  Future<void> updateReportStatus({
    required String reportId,
    required String newStatus,
    String? repairImageUrl,
    String? adminNote,
    String? handledByUid,
    String? handledByName,
    String? handledByRole,
  }) async {
    final Map<String, dynamic> updates = {
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (repairImageUrl != null && repairImageUrl.isNotEmpty) {
      updates['repairImageUrl'] = repairImageUrl;
    }
    if (adminNote != null) {
      updates['adminNote'] = adminNote.trim();
    }
    if (handledByUid != null && handledByUid.trim().isNotEmpty) {
      updates['handledByUid'] = handledByUid.trim();
    }
    if (handledByName != null && handledByName.trim().isNotEmpty) {
      updates['handledByName'] = handledByName.trim();
    }
    if (handledByRole != null && handledByRole.trim().isNotEmpty) {
      updates['handledByRole'] = handledByRole.trim();
    }
    await _reportsRef.doc(reportId).update(updates);
  }
}
