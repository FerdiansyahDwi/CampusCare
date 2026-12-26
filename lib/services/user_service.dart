import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class UserService {
  final CollectionReference _usersRef = FirebaseFirestore.instance.collection(
    'users',
  );

  // Cek apakah data user (Nama & NIM) sudah tersimpan di Firestore
  Future<UserModel?> getUserProfile(String uid) async {
    final doc = await _usersRef.doc(uid).get();
    if (doc.exists) {
      return UserModel.fromFirestore(doc);
    }
    return null;
  }

  // Stream real-time untuk ditampilkan di halaman Profil
  Stream<UserModel?> streamUserProfile(String uid) {
    return _usersRef.doc(uid).snapshots().map((doc) {
      if (doc.exists) {
        return UserModel.fromFirestore(doc);
      }
      return null;
    });
  }

  // Simpan atau perbarui Nama & NIM mahasiswa
  Future<void> saveUserProfile(UserModel user) async {
    await _usersRef.doc(user.uid).set(user.toMap(), SetOptions(merge: true));
  }

  // Ambil daftar UID seluruh user non-admin (untuk broadcast info kampus baru)
  Future<List<String>> getStudentUserIds() async {
    final snap = await _usersRef.get();
    final ids = <String>[];
    for (final doc in snap.docs) {
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final role = (data['role'] ?? '').toString().trim().toLowerCase();
      final email = (data['email'] ?? '').toString().trim().toLowerCase();
      if (role == 'admin' || email == 'admin@campuscare.ac.id') continue;
      if (doc.id.trim().isNotEmpty) {
        ids.add(doc.id);
      }
    }
    return ids;
  }
}
