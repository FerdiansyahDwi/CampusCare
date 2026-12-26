import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../pages/admin/admin_report_detail_page.dart';
import '../pages/student/report_detail.dart';
import 'report_service.dart';
import 'user_service.dart';

class AppNotification {
  final String id;
  final String userId;
  final String reportId;
  final String title;
  final String message;
  final String type; // 'create', 'update', 'delete', 'status'
  final DateTime createdAt;
  final bool isRead;

  AppNotification({
    required this.id,
    required this.userId,
    this.reportId = '',
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    this.isRead = false,
  });

  factory AppNotification.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final ts = data['createdAt'] as Timestamp?;
    return AppNotification(
      id: doc.id,
      userId: data['userId'] ?? '',
      reportId: (data['reportId'] ?? '').toString(),
      title: data['title'] ?? '',
      message: data['message'] ?? '',
      type: data['type'] ?? 'update',
      createdAt: ts?.toDate() ?? DateTime.now(),
      isRead: data['isRead'] ?? false,
    );
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// Dipasang di MaterialApp agar notif sistem bisa langsung membuka halaman detail
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  final CollectionReference _notifRef = FirebaseFirestore.instance.collection(
    'notifications',
  );

  final FlutterLocalNotificationsPlugin _localPlugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  bool _isOpeningPayload = false;
  String? _pendingPayload;

  /// Format payload: "student|<reportId>|<notifDocId>" atau "admin|<reportId>"
  static String buildPayload({
    required String targetRole,
    required String reportId,
    String notifDocId = '',
  }) {
    final cleanReportId = reportId.trim();
    if (cleanReportId.isEmpty) return '';
    final cleanNotifId = notifDocId.trim();
    return cleanNotifId.isNotEmpty
        ? '$targetRole|$cleanReportId|$cleanNotifId'
        : '$targetRole|$cleanReportId';
  }

  /// Panggil sekali di main() agar izin, channel, & handler tap notif aktif
  Future<void> initLocalNotifications() async {
    if (_isInitialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _localPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    // Minta izin pop-up notifikasi (Android 13+)
    await _localPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    // Tangani jika aplikasi dibuka dari kondisi tertutup total lewat tap notif
    final launchDetails = await _localPlugin.getNotificationAppLaunchDetails();
    final launchPayload =
        launchDetails?.notificationResponse?.payload?.trim() ?? '';
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchPayload.isNotEmpty) {
      _pendingPayload = launchPayload;
    }

    _isInitialized = true;
  }

  void _onNotificationResponse(NotificationResponse response) {
    final payload = response.payload?.trim() ?? '';
    if (payload.isEmpty) return;

    // Jika Navigator belum siap atau auth belum selesai, simpan dulu
    if (navigatorKey.currentState == null ||
        FirebaseAuth.instance.currentUser == null) {
      _pendingPayload = payload;
      return;
    }

    unawaited(_openReportFromPayload(payload));
  }

  /// Dipanggil dari AuthWrapper setelah masuk ke halaman Admin/Student
  void consumePendingNotification({required bool isAdmin}) {
    final pending = _pendingPayload;
    if (pending == null || pending.isEmpty) return;
    _pendingPayload = null;
    unawaited(_openReportFromPayload(pending, forcedIsAdmin: isAdmin));
  }

  Future<void> _openReportFromPayload(
    String payload, {
    bool? forcedIsAdmin,
  }) async {
    if (_isOpeningPayload) return;
    _isOpeningPayload = true;

    try {
      final parts = payload.split('|');
      String targetRole = '';
      String reportId = '';
      String notifDocId = '';

      if (parts.length >= 2 && (parts[0] == 'student' || parts[0] == 'admin')) {
        targetRole = parts[0];
        reportId = parts[1].trim();
        if (parts.length >= 3) {
          notifDocId = parts[2].trim();
        }
      } else {
        // Fallback jika payload hanya berisi reportId
        reportId = payload.trim();
      }

      if (reportId.isEmpty) return;

      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        _pendingPayload = payload;
        return;
      }

      // Tandai dibaca tanpa menahan proses buka halaman
      if (notifDocId.isNotEmpty) {
        unawaited(markAsRead(notifDocId).catchError((_) {}));
      }

      bool isAdmin = forcedIsAdmin ?? false;
      if (forcedIsAdmin == null) {
        if (currentUser.email?.toLowerCase() == 'admin@campuscare.ac.id') {
          isAdmin = true;
        } else {
          final profile = await UserService().getUserProfile(currentUser.uid);
          isAdmin = profile?.role.toLowerCase() == 'admin';
        }
      }

      if (targetRole == 'admin' && !isAdmin) {
        _showInfoSnackBar('Notifikasi ini ditujukan untuk akun Admin.');
        return;
      }

      final report = await ReportService().getReportById(reportId);
      if (report == null) {
        _showInfoSnackBar('Laporan sudah tidak tersedia atau telah dihapus.');
        return;
      }

      if (!isAdmin && report.userId != currentUser.uid) {
        _showInfoSnackBar('Laporan ini bukan milik akun yang sedang login.');
        return;
      }

      final nav = navigatorKey.currentState;
      if (nav == null) {
        _pendingPayload = payload;
        return;
      }

      final targetPage = isAdmin
          ? AdminReportDetailPage(report: report)
          : ReportDetailPage(report: report);

      nav.push(MaterialPageRoute(builder: (_) => targetPage));
    } catch (_) {
      _showInfoSnackBar('Gagal membuka detail laporan.');
    } finally {
      _isOpeningPayload = false;
    }
  }

  void _showInfoSnackBar(String message) {
    final messenger = scaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  /// Tampilkan pop-up notifikasi di status bar atas HP
  Future<void> showLocalPopup({
    int? id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await initLocalNotifications();

    const androidDetails = AndroidNotificationDetails(
      'campuscare_channel',
      'Notifikasi CampusCare',
      channelDescription: 'Info perubahan dan status laporan fasilitas',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );

    const details = NotificationDetails(android: androidDetails);
    final notifId =
        id ?? DateTime.now().millisecondsSinceEpoch.remainder(100000);
    await _localPlugin.show(
      id: notifId,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  }

  /// Tambah notifikasi baru ke Firestore + langsung munculkan pop-up di HP
  Future<void> addNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
    String reportId = '',
  }) async {
    final cleanReportId = reportId.trim();
    final docRef = await _notifRef.add({
      'userId': userId,
      'reportId': cleanReportId,
      'title': title,
      'message': message,
      'type': type,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final payload = buildPayload(
      targetRole: 'student',
      reportId: cleanReportId,
      notifDocId: docRef.id,
    );

    await showLocalPopup(
      title: title,
      body: message,
      payload: payload.isNotEmpty ? payload : null,
    );
  }

  /// Stream real-time notifikasi milik user (tanpa butuh composite index)
  Stream<List<AppNotification>> streamUserNotifications(String userId) {
    return _notifRef.where('userId', isEqualTo: userId).snapshots().map((snap) {
      final list = snap.docs.map(AppNotification.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Tandai sudah dibaca
  Future<void> markAsRead(String notifId) async {
    await _notifRef.doc(notifId).update({'isRead': true});
  }
}
