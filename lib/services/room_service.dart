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
}

class RoomService {
  final CollectionReference _roomsRef =
      FirebaseFirestore.instance.collection('rooms');

  // Mencari data ruangan berdasarkan hasil scan barcode/QR Code
  Future<RoomData?> getRoomByCode(String scannedCode) async {
    final cleanCode = scannedCode.trim();
    if (cleanCode.isEmpty) return null;

    final doc = await _roomsRef.doc(cleanCode).get();
    if (!doc.exists) return null;

    final data = doc.data() as Map<String, dynamic>;
    return RoomData(
      code: doc.id,
      roomName: data['roomName'] ?? doc.id,
      building: data['building'] ?? 'Area Kampus',
    );
  }
}