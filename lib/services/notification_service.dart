import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String message;
  final String type; // 'create', 'update', 'delete', 'status'
  final DateTime createdAt;
  final bool isRead;

  AppNotification({
    required this.id,
    required this.userId,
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

  final CollectionReference _notifRef = FirebaseFirestore.instance.collection(
    'notifications',
  );

  final FlutterLocalNotificationsPlugin _localPlugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  /// Panggil sekali di main() agar izin & channel pop-up aktif
  Future<void> initLocalNotifications() async {
    if (_isInitialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _localPlugin.initialize(settings: initSettings);

    // Minta izin pop-up notifikasi (Android 13+)
    await _localPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    _isInitialized = true;
  }

  /// Tampilkan pop-up notifikasi di status bar atas HP
  Future<void> showLocalPopup({
    required String title,
    required String body,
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
    final id = DateTime.now().millisecondsSinceEpoch.remainder(100000);
    await _localPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  /// Tambah notifikasi baru ke Firestore + langsung munculkan pop-up di HP
  Future<void> addNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
  }) async {
    await _notifRef.add({
      'userId': userId,
      'title': title,
      'message': message,
      'type': type,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await showLocalPopup(title: title, body: message);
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
