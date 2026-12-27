import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../pages/admin/admin_report_detail_page.dart';
import '../pages/student/campus_info_page.dart';
import '../pages/student/report_detail.dart';
import 'report_service.dart';
import 'user_service.dart';

class AppNotification {
  final String id;
  final String userId;
  final String reportId;
  final String infoId;
  final String title;
  final String message;
  final String type;
  final DateTime createdAt;
  final bool isRead;

  AppNotification({
    required this.id,
    required this.userId,
    this.reportId = '',
    this.infoId = '',
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    this.isRead = false,
  });

  factory AppNotification.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final ts = data['createdAt'];
    return AppNotification(
      id: doc.id,
      userId: (data['userId'] ?? '').toString(),
      reportId: (data['reportId'] ?? '').toString(),
      infoId: (data['infoId'] ?? '').toString(),
      title: (data['title'] ?? '').toString(),
      message: (data['message'] ?? '').toString(),
      type: (data['type'] ?? 'update').toString(),
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      isRead: data['isRead'] == true,
    );
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String channelId = 'campuscare_channel';
  static const String channelName = 'Notifikasi CampusCare';
  static const String channelDescription =
      'Info perubahan dan status laporan fasilitas';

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

  // Mencegah pop-up dobel jika FCM foreground & Firestore watcher menyala bareng
  final Map<String, DateTime> _recentDedupeKeys = {};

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

  static String buildInfoPayload({
    required String infoId,
    String notifDocId = '',
  }) {
    final cleanInfoId = infoId.trim();
    if (cleanInfoId.isEmpty) return '';
    final cleanNotifId = notifDocId.trim();
    return cleanNotifId.isNotEmpty
        ? 'info|$cleanInfoId|$cleanNotifId'
        : 'info|$cleanInfoId';
  }

  static String buildPayloadFromFcmData(Map<String, dynamic> data) {
    final type = (data['type'] ?? '').toString().trim();
    final targetRole = (data['targetRole'] ?? '').toString().trim();
    final reportId = (data['reportId'] ?? '').toString().trim();
    final infoId = (data['infoId'] ?? '').toString().trim();
    final notifDocId = (data['notifDocId'] ?? '').toString().trim();

    if (type == 'campus_info' || targetRole == 'info') {
      return buildInfoPayload(
        infoId: infoId.isNotEmpty ? infoId : 'latest',
        notifDocId: notifDocId,
      );
    }

    if (targetRole == 'admin' || type == 'new_report') {
      return buildPayload(targetRole: 'admin', reportId: reportId);
    }

    return buildPayload(
      targetRole: 'student',
      reportId: reportId,
      notifDocId: notifDocId,
    );
  }

  Future<void> initLocalNotifications() async {
    if (_isInitialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _localPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    final androidPlugin = _localPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidPlugin?.requestNotificationsPermission();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max,
        playSound: true,
      ),
    );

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

    if (navigatorKey.currentState == null ||
        FirebaseAuth.instance.currentUser == null) {
      _pendingPayload = payload;
      return;
    }

    unawaited(_openReportFromPayload(payload));
  }

  void queueFcmData(Map<String, dynamic> data) {
    final payload = buildPayloadFromFcmData(data);
    if (payload.isNotEmpty) {
      _pendingPayload = payload;
    }
  }

  Future<void> handleFcmData(Map<String, dynamic> data) async {
    final payload = buildPayloadFromFcmData(data);
    if (payload.isEmpty) return;

    if (navigatorKey.currentState == null ||
        FirebaseAuth.instance.currentUser == null) {
      _pendingPayload = payload;
      return;
    }

    await _openReportFromPayload(payload);
  }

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
      String entityId = '';
      String notifDocId = '';

      if (parts.length >= 2 &&
          (parts[0] == 'student' ||
              parts[0] == 'admin' ||
              parts[0] == 'info')) {
        targetRole = parts[0];
        entityId = parts[1].trim();
        if (parts.length >= 3) {
          notifDocId = parts[2].trim();
        }
      } else {
        entityId = payload.trim();
      }

      if (entityId.isEmpty) return;

      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        _pendingPayload = payload;
        return;
      }

      if (notifDocId.isNotEmpty) {
        unawaited(markAsRead(notifDocId).catchError((_) {}));
      }

      if (targetRole == 'info') {
        final nav = navigatorKey.currentState;
        if (nav == null) {
          _pendingPayload = payload;
          return;
        }
        nav.push(
          MaterialPageRoute(
            builder: (_) => const CampusInfoPage(showBackButton: true),
          ),
        );
        return;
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

      final report = await ReportService().getReportById(entityId);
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
      _showInfoSnackBar('Gagal membuka detail notifikasi.');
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

  bool _shouldSkipDuplicate(String key) {
    final now = DateTime.now();
    _recentDedupeKeys.removeWhere(
      (_, time) => now.difference(time).inSeconds > 30,
    );
    if (_recentDedupeKeys.containsKey(key)) return true;
    _recentDedupeKeys[key] = now;
    return false;
  }

  Future<void> showLocalPopup({
    int? id,
    required String title,
    required String body,
    String? payload,
    String? dedupeKey,
  }) async {
    await initLocalNotifications();

    final effectiveKey = dedupeKey ?? (id != null ? 'id_$id' : null);
    if (effectiveKey != null && _shouldSkipDuplicate(effectiveKey)) {
      return;
    }

    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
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

  Stream<List<AppNotification>> streamUserNotifications(String userId) {
    return _notifRef.where('userId', isEqualTo: userId).snapshots().map((snap) {
      final list = snap.docs.map(AppNotification.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> markAsRead(String notifId) async {
    await _notifRef.doc(notifId).update({'isRead': true});
  }
}
