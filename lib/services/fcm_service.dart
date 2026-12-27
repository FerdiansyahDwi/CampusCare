import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'notification_service.dart';

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  static const String _apiUrl =
      'https://campuscare-fcm-api.vercel.app/api/send-notif';

  static const String adminTopic = 'admin_reports';
  static const String studentInfoTopic = 'campus_info';

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isInitialized = false;
  String? _activeUid;
  String? _activeRole;
  StreamSubscription<String>? _tokenRefreshSub;

  bool get _isSupportedMobile =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  int _safeNotifId(String seed) => seed.hashCode & 0x7fffffff;

  /// Panggil sekali di main() setelah NotificationService().initLocalNotifications()
  Future<void> init() async {
    if (_isInitialized || !_isSupportedMobile) return;

    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    // Saat app terbuka (foreground), FCM tidak menampilkan banner otomatis;
    // tampilkan manual lewat NotificationService agar rapi & terdeduplikasi.
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final data = message.data;
      final title =
          message.notification?.title ??
          (data['title'] ?? 'CampusCare').toString();
      final body =
          message.notification?.body ?? (data['body'] ?? '').toString();
      if (body.isEmpty && title.isEmpty) return;

      final dedupeKey = (data['dedupeKey'] ?? '').toString().trim();
      final payload = NotificationService.buildPayloadFromFcmData(data);

      unawaited(
        NotificationService().showLocalPopup(
          id: _safeNotifId(
            dedupeKey.isNotEmpty
                ? dedupeKey
                : (message.messageId ??
                      DateTime.now().millisecondsSinceEpoch.toString()),
          ),
          title: title,
          body: body,
          payload: payload.isNotEmpty ? payload : null,
          dedupeKey: dedupeKey.isNotEmpty ? dedupeKey : null,
        ),
      );
    });

    // Saat user menekan notif FCM ketika app berada di background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      unawaited(NotificationService().handleFcmData(message.data));
    });

    // Saat user membuka app dari kondisi tertutup total lewat tap notif FCM
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      NotificationService().queueFcmData(initialMessage.data);
    }

    _isInitialized = true;
  }

  /// Sinkronkan topic & token sesuai role yang sedang login
  Future<void> syncSession({required bool isAdmin, required String uid}) async {
    if (!_isSupportedMobile || uid.trim().isEmpty) return;

    final role = isAdmin ? 'admin' : 'student';
    _activeUid = uid;
    _activeRole = role;

    try {
      if (isAdmin) {
        await _tokenRefreshSub?.cancel();
        _tokenRefreshSub = null;
        await _messaging
            .unsubscribeFromTopic(studentInfoTopic)
            .timeout(const Duration(seconds: 8));
        await _messaging
            .subscribeToTopic(adminTopic)
            .timeout(const Duration(seconds: 8));
      } else {
        await _messaging
            .unsubscribeFromTopic(adminTopic)
            .timeout(const Duration(seconds: 8));
        await _messaging
            .subscribeToTopic(studentInfoTopic)
            .timeout(const Duration(seconds: 8));

        final token = await _messaging.getToken();
        if (token != null && token.trim().isNotEmpty) {
          await _saveStudentToken(uid, token.trim());
        }

        await _tokenRefreshSub?.cancel();
        _tokenRefreshSub = _messaging.onTokenRefresh.listen((newToken) {
          final currentUid = _activeUid;
          if (_activeRole == 'student' &&
              currentUid != null &&
              newToken.trim().isNotEmpty) {
            unawaited(_saveStudentToken(currentUid, newToken.trim()));
          }
        });
      }
    } catch (_) {
      // Tetap lanjut agar UI tidak terblokir saat jaringan lambat
    }
  }

  Future<void> _saveStudentToken(String uid, String token) async {
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .set({
            'fcmTokens': FieldValue.arrayUnion([token]),
          }, SetOptions(merge: true))
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  /// Bersihkan pendaftaran topic & token sebelum signOut() (anti salah sasaran)
  Future<void> cleanupOnLogout() async {
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? _activeUid;
    _activeUid = null;
    _activeRole = null;

    if (!_isSupportedMobile) return;

    try {
      await _messaging
          .unsubscribeFromTopic(adminTopic)
          .timeout(const Duration(seconds: 5));
    } catch (_) {}

    try {
      await _messaging
          .unsubscribeFromTopic(studentInfoTopic)
          .timeout(const Duration(seconds: 5));
    } catch (_) {}

    if (uid != null && uid.isNotEmpty) {
      try {
        final token = await _messaging.getToken().timeout(
          const Duration(seconds: 5),
        );
        if (token != null && token.trim().isNotEmpty) {
          await _firestore
              .collection('users')
              .doc(uid)
              .set({
                'fcmTokens': FieldValue.arrayRemove([token.trim()]),
              }, SetOptions(merge: true))
              .timeout(const Duration(seconds: 5));
        }
      } catch (_) {}
    }
  }

  Future<bool> _postToApi(Map<String, dynamic> body) async {
    if (_apiUrl.contains('URL-VERCEL-KAMU')) return false;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) return false;

      final response = await http
          .post(
            Uri.parse(_apiUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<bool> notifyNewReport({required String reportId}) {
    return _postToApi({'type': 'new_report', 'reportId': reportId});
  }

  Future<bool> notifyStatusUpdate({
    required String reportId,
    String notifDocId = '',
  }) {
    return _postToApi({
      'type': 'status_update',
      'reportId': reportId,
      'notifDocId': notifDocId,
    });
  }

  Future<bool> notifyCampusInfo({required String infoId}) {
    return _postToApi({'type': 'campus_info', 'infoId': infoId});
  }
}
