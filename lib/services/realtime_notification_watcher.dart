import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'notification_service.dart';

typedef ShowLocalNotifCallback = Future<void> Function({
  required int id,
  required String title,
  required String body,
});

/// Watcher Firestore real-time untuk:
/// 1) Admin  : mendapat notif sistem saat laporan baru dari mahasiswa masuk
/// 2) User   : mendapat notif sistem saat admin mengubah status / membalas laporan
class RealtimeNotificationWatcher {
  RealtimeNotificationWatcher._();
  static final RealtimeNotificationWatcher instance =
      RealtimeNotificationWatcher._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  StreamSubscription<QuerySnapshot>? _adminReportSub;
  String? _activeAdminUid;
  bool _isAdminInitialLoad = true;
  final Set<String> _seenReportIds = {};

  StreamSubscription<QuerySnapshot>? _studentNotifSub;
  String? _activeStudentUid;
  bool _isStudentInitialLoad = true;
  final Set<String> _seenNotifIds = {};

  int _safeNotifId(String seed) => seed.hashCode & 0x7fffffff;

  /// Mulai memantau laporan baru masuk untuk perangkat Admin.
  /// Parameter `onNotify` tetap opsional demi kompatibilitas pemanggil lama;
  /// popup dikirim langsung lewat NotificationService agar payload ikut terbawa.
  void startAdminReportWatcher({
    required String adminUid,
    ShowLocalNotifCallback? onNotify,
  }) {
    if (_activeAdminUid == adminUid && _adminReportSub != null) return;

    stopAdmin();
    _activeAdminUid = adminUid;
    _isAdminInitialLoad = true;
    _seenReportIds.clear();

    _adminReportSub = _firestore.collection('reports').snapshots().listen((
      snapshot,
    ) {
      if (_isAdminInitialLoad) {
        for (final doc in snapshot.docs) {
          _seenReportIds.add(doc.id);
        }
        _isAdminInitialLoad = false;
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final doc = change.doc;
        if (!_seenReportIds.add(doc.id)) continue;

        final data = doc.data();
        if (data == null) continue;

        final title = (data['title'] ?? 'Kerusakan fasilitas').toString();
        final roomName = (data['roomName'] ?? '').toString();
        final roomCode = (data['roomCode'] ?? '').toString();
        final userName = (data['userName'] ?? 'Mahasiswa').toString();

        final roomLabel = roomName.isNotEmpty
            ? roomName
            : (roomCode.isNotEmpty ? 'Ruang $roomCode' : 'Kampus');

        final payload = NotificationService.buildPayload(
          targetRole: 'admin',
          reportId: doc.id,
        );

        unawaited(
          NotificationService().showLocalPopup(
            id: _safeNotifId('admin_${doc.id}'),
            title: 'Laporan Baru Masuk',
            body: '$userName melaporkan "$title" di $roomLabel.',
            payload: payload.isNotEmpty ? payload : null,
          ),
        );
      }
    }, onError: (_) {});
  }

  /// Mulai memantau balasan/perubahan status dari Admin untuk perangkat User.
  /// Melewati notif kirim laporan agar tidak dobel dengan notif lokal.
  void startStudentReplyWatcher({
    required String studentUid,
    ShowLocalNotifCallback? onNotify,
  }) {
    if (_activeStudentUid == studentUid && _studentNotifSub != null) return;

    stopStudent();
    _activeStudentUid = studentUid;
    _isStudentInitialLoad = true;
    _seenNotifIds.clear();

    _studentNotifSub = _firestore
        .collection('notifications')
        .where('userId', isEqualTo: studentUid)
        .snapshots()
        .listen((snapshot) {
          if (_isStudentInitialLoad) {
            for (final doc in snapshot.docs) {
              _seenNotifIds.add(doc.id);
            }
            _isStudentInitialLoad = false;
            return;
          }

          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;
            final doc = change.doc;
            if (!_seenNotifIds.add(doc.id)) continue;

            final data = doc.data();
            if (data == null) continue;

            final type = (data['type'] ?? '').toString();
            final title = (data['title'] ?? 'Pembaruan Laporan').toString();

            // Cegah notif dobel saat user sendiri mengirim laporan
            if (type == 'report_sent' ||
                type == 'create' ||
                title.trim().toLowerCase() == 'laporan terkirim') {
              continue;
            }

            final message =
                (data['message'] ??
                        data['body'] ??
                        'Status laporan diperbarui.')
                    .toString();

            final reportId = (data['reportId'] ?? '').toString().trim();
            final payload = NotificationService.buildPayload(
              targetRole: 'student',
              reportId: reportId,
              notifDocId: doc.id,
            );

            unawaited(
              NotificationService().showLocalPopup(
                id: _safeNotifId('student_${doc.id}'),
                title: title,
                body: message,
                payload: payload.isNotEmpty ? payload : null,
              ),
            );
          }
        }, onError: (_) {});
  }

  /// Simpan notifikasi balasan Admin ke Firestore saat status laporan diubah.
  /// Otomatis muncul di halaman Notifikasi User & memicu notif sistem di HP User.
  static Future<void> sendAdminReplyNotification({
    required String userId,
    required String reportId,
    required String reportTitle,
    required String roomName,
    required String newStatus,
    String adminNote = '',
    String adminPhotoUrl = '',
  }) async {
    if (userId.trim().isEmpty) return;

    String notifTitle;
    String baseMessage;

    switch (newStatus) {
      case 'Diproses':
        notifTitle = 'Laporan Sedang Diproses';
        baseMessage =
            'Laporan "$reportTitle" di $roomName sedang ditangani petugas.';
        break;
      case 'Selesai':
        notifTitle = 'Laporan Telah Selesai';
        baseMessage =
            'Perbaikan "$reportTitle" di $roomName telah diselesaikan.';
        break;
      default:
        notifTitle = 'Status Laporan Diperbarui';
        baseMessage =
            'Status laporan "$reportTitle" di $roomName diubah menjadi $newStatus.';
    }

    final cleanNote = adminNote.trim();
    final cleanPhoto = adminPhotoUrl.trim();
    final buffer = StringBuffer(baseMessage);
    if (cleanNote.isNotEmpty) {
      buffer.write(' Catatan: "$cleanNote".');
    }
    if (cleanPhoto.isNotEmpty) {
      buffer.write(' Foto bukti telah dilampirkan.');
    }

    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': userId,
      'reportId': reportId,
      'type': 'status_update',
      'status': newStatus,
      'title': notifTitle,
      'message': buffer.toString(),
      'reportTitle': reportTitle,
      'roomName': roomName,
      'adminNote': cleanNote,
      'adminPhotoUrl': cleanPhoto,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void stopAdmin() {
    _adminReportSub?.cancel();
    _adminReportSub = null;
    _activeAdminUid = null;
    _isAdminInitialLoad = true;
    _seenReportIds.clear();
  }

  void stopStudent() {
    _studentNotifSub?.cancel();
    _studentNotifSub = null;
    _activeStudentUid = null;
    _isStudentInitialLoad = true;
    _seenNotifIds.clear();
  }

  void stopAll() {
    stopAdmin();
    stopStudent();
  }
}
