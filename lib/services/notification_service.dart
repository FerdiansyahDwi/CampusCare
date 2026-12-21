import 'package:cloud_firestore/cloud_firestore.dart';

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
  final CollectionReference _notifRef =
      FirebaseFirestore.instance.collection('notifications');

  // Tambah notifikasi baru ke Firestore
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
  }

  // Stream real-time notifikasi milik user
  Stream<List<AppNotification>> streamUserNotifications(String userId) {
    return _notifRef
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(AppNotification.fromDoc).toList());
  }

  // Tandai sudah dibaca
  Future<void> markAsRead(String notifId) async {
    await _notifRef.doc(notifId).update({'isRead': true});
  }
}