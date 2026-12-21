import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String name;
  final String nim;
  final String email;
  final String photoUrl;
  final String role;

  UserModel({
    required this.uid,
    required this.name,
    required this.nim,
    required this.email,
    this.photoUrl = '',
    this.role = 'student',
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      name: data['name'] ?? '',
      nim: data['nim'] ?? '',
      email: data['email'] ?? '',
      photoUrl: data['photoUrl'] ?? '',
      role: data['role'] ?? 'student',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'nim': nim,
      'email': email,
      'photoUrl': photoUrl,
      'role': role,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}