import 'package:cloud_firestore/cloud_firestore.dart';

class ReportModel {
  final String id;
  final String userId;
  final String userName;
  final String nim;
  final String roomCode; // Contoh: "R-301" (hasil scan QR)
  final String roomName; // Contoh: "Lab Komputer 1" (otomatis dari Firestore)
  final String category; // Listrik, AC, Proyektor, Furnitur, Jaringan, Lainnya
  final String title; // Deskripsi keluhan mahasiswa
  final String status; // "Belum Terkirim", "Pending", "Diproses", "Selesai"
  final String imageUrl; // URL foto bukti kerusakan dari mahasiswa
  final String repairImageUrl; // URL foto bukti perbaikan dari admin (kosong jika belum selesai)
  final String adminNote; // Catatan tindak lanjut admin (opsional)
  final DateTime createdAt;

  // Properti lokal khusus antrean offline (tidak ikut disimpan ke Firestore)
  final bool isOfflinePending;
  final String localImagePath;
  final String syncStatus; // "synced", "pending_sync", "syncing", "failed"
  final String syncError;

  ReportModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.nim,
    required this.roomCode,
    required this.roomName,
    required this.category,
    required this.title,
    this.status = 'Pending',
    required this.imageUrl,
    this.repairImageUrl = '',
    this.adminNote = '',
    required this.createdAt,
    this.isOfflinePending = false,
    this.localImagePath = '',
    this.syncStatus = 'synced',
    this.syncError = '',
  });

  ReportModel copyWith({
    String? id,
    String? userId,
    String? userName,
    String? nim,
    String? roomCode,
    String? roomName,
    String? category,
    String? title,
    String? status,
    String? imageUrl,
    String? repairImageUrl,
    String? adminNote,
    DateTime? createdAt,
    bool? isOfflinePending,
    String? localImagePath,
    String? syncStatus,
    String? syncError,
  }) {
    return ReportModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      nim: nim ?? this.nim,
      roomCode: roomCode ?? this.roomCode,
      roomName: roomName ?? this.roomName,
      category: category ?? this.category,
      title: title ?? this.title,
      status: status ?? this.status,
      imageUrl: imageUrl ?? this.imageUrl,
      repairImageUrl: repairImageUrl ?? this.repairImageUrl,
      adminNote: adminNote ?? this.adminNote,
      createdAt: createdAt ?? this.createdAt,
      isOfflinePending: isOfflinePending ?? this.isOfflinePending,
      localImagePath: localImagePath ?? this.localImagePath,
      syncStatus: syncStatus ?? this.syncStatus,
      syncError: syncError ?? this.syncError,
    );
  }

  // Konversi dokumen Firestore menjadi objek ReportModel
  factory ReportModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawCreated = data['createdAt'];
    DateTime createdAt;
    if (rawCreated is Timestamp) {
      createdAt = rawCreated.toDate();
    } else if (rawCreated is DateTime) {
      createdAt = rawCreated;
    } else {
      createdAt = DateTime.now();
    }

    return ReportModel(
      id: doc.id,
      userId: (data['userId'] ?? '').toString(),
      userName: (data['userName'] ?? '').toString(),
      nim: (data['nim'] ?? '').toString(),
      roomCode: (data['roomCode'] ?? '').toString(),
      roomName: (data['roomName'] ?? '').toString(),
      category: (data['category'] ?? 'Lainnya').toString(),
      title: (data['title'] ?? '').toString(),
      status: (data['status'] ?? 'Pending').toString(),
      imageUrl: (data['imageUrl'] ?? '').toString(),
      repairImageUrl: (data['repairImageUrl'] ?? '').toString(),
      adminNote: (data['adminNote'] ?? '').toString(),
      createdAt: createdAt,
    );
  }

  // Konversi objek ReportModel menjadi Map untuk disimpan ke Firestore
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'nim': nim,
      'roomCode': roomCode,
      'roomName': roomName,
      'category': category,
      'title': title,
      'status': status,
      'imageUrl': imageUrl,
      'repairImageUrl': repairImageUrl,
      'adminNote': adminNote,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  // Konversi ke Map SQLite untuk antrean offline
  Map<String, dynamic> toLocalMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'nim': nim,
      'roomCode': roomCode,
      'roomName': roomName,
      'category': category,
      'title': title,
      'imageUrl': imageUrl,
      'localImagePath': localImagePath,
      'syncStatus': syncStatus,
      'syncError': syncError,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }

  // Konversi baris SQLite menjadi objek ReportModel berstatus "Belum Terkirim"
  factory ReportModel.fromLocalMap(Map<String, dynamic> map) {
    final millis =
        (map['createdAt'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return ReportModel(
      id: (map['id'] ?? '').toString(),
      userId: (map['userId'] ?? '').toString(),
      userName: (map['userName'] ?? '').toString(),
      nim: (map['nim'] ?? '').toString(),
      roomCode: (map['roomCode'] ?? '').toString(),
      roomName: (map['roomName'] ?? '').toString(),
      category: (map['category'] ?? 'Lainnya').toString(),
      title: (map['title'] ?? '').toString(),
      status: 'Belum Terkirim',
      imageUrl: (map['imageUrl'] ?? '').toString(),
      repairImageUrl: '',
      adminNote: '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(millis),
      isOfflinePending: true,
      localImagePath: (map['localImagePath'] ?? '').toString(),
      syncStatus: (map['syncStatus'] ?? 'pending_sync').toString(),
      syncError: (map['syncError'] ?? '').toString(),
    );
  }
}
