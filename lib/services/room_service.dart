import 'package:cloud_firestore/cloud_firestore.dart';

class RoomData {
  final String code;
  final String roomName;
  final String building;

  RoomData({
    required this.code,
    required this.roomName,
    required this.building,
  });

  factory RoomData.fromMap(Map<String, dynamic> map, String docId) {
    return RoomData(
      code: map['code'] ?? docId,
      roomName: map['roomName'] ?? '',
      building: map['building'] ?? '',
    );
  }
}

class RoomService {
  final CollectionReference _roomsRef = FirebaseFirestore.instance.collection(
    'rooms',
  );

  /// Validasi kode agar tidak memicu error path Firestore ("//")
  static bool isValidRoomCode(String rawCode) {
    final normalized = rawCode.trim();
    if (normalized.isEmpty || normalized == '.' || normalized == '..') {
      return false;
    }
    return RegExp(r'^[A-Za-z0-9 _-]+$').hasMatch(normalized);
  }

  /// Simpan ruangan baru ke Firestore dengan Document ID = roomCode (misal: "R-301")
  Future<void> addRoom({
    required String code,
    required String roomName,
    required String building,
  }) async {
    final docId = code.trim().toUpperCase();
    if (!isValidRoomCode(docId)) {
      throw ArgumentError(
        'Kode ruangan hanya boleh berisi huruf, angka, spasi, "-" atau "_".',
      );
    }

    await _roomsRef.doc(docId).set({
      'code': docId,
      'roomName': roomName.trim(),
      'building': building.trim(),
      'qrData': 'campuscare://report?room=$docId',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Stream real-time semua ruangan untuk Admin
  Stream<QuerySnapshot> streamRooms() {
    return _roomsRef.orderBy('code').snapshots();
  }

  /// Cari data ruangan berdasarkan kode hasil Scan QR (dipakai ScanQrPage)
  Future<RoomData?> getRoomByCode(String code) async {
    final normalized = code.trim().toUpperCase();
    if (!isValidRoomCode(normalized)) return null;

    // 1. Cek langsung berdasarkan Document ID
    final doc = await _roomsRef.doc(normalized).get();
    if (doc.exists && doc.data() != null) {
      return RoomData.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    }

    // 2. Fallback: cari berdasarkan field 'code' (jika doc ID lama di Firestore berbeda)
    final query = await _roomsRef
        .where('code', isEqualTo: normalized)
        .limit(1)
        .get();
    if (query.docs.isNotEmpty) {
      final first = query.docs.first;
      return RoomData.fromMap(first.data() as Map<String, dynamic>, first.id);
    }

    return null;
  }
}
