import 'package:cloud_firestore/cloud_firestore.dart';

class ReportModel {
  final String id;
  final String userId;
  final String userName;
  final String nim;
  final String roomCode;       // Contoh: "R-301" (hasil scan QR)
  final String roomName;       // Contoh: "Lab Komputer 1" (otomatis dari Firestore)
  final String category;       // Listrik, AC, Proyektor, Furnitur, Jaringan, Lainnya
  final String title;          // Deskripsi keluhan mahasiswa
  final String status;         // "Pending", "Diproses", "Selesai"
  final String imageUrl;       // URL foto bukti kerusakan dari mahasiswa
  final String repairImageUrl; // URL foto bukti perbaikan dari admin (kosong jika belum selesai)
  final String adminNote;      // Catatan tindak lanjut admin (opsional)
  final DateTime createdAt;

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
  });

  // Konversi dokumen Firestore menjadi objek ReportModel
  factory ReportModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReportModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      nim: data['nim'] ?? '',
      roomCode: data['roomCode'] ?? '',
      roomName: data['roomName'] ?? '',
      category: data['category'] ?? 'Lainnya',
      title: data['title'] ?? '',
      status: data['status'] ?? 'Pending',
      imageUrl: data['imageUrl'] ?? '',
      repairImageUrl: data['repairImageUrl'] ?? '',
      adminNote: data['adminNote'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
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
}