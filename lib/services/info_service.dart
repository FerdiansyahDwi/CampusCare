import 'package:cloud_firestore/cloud_firestore.dart';

class CampusInfoModel {
  final String id;
  final String title;
  final String content;
  final String author;
  final DateTime createdAt;

  CampusInfoModel({
    required this.id,
    required this.title,
    required this.content,
    required this.author,
    required this.createdAt,
  });

  factory CampusInfoModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final ts = data['createdAt'] as Timestamp?;
    return CampusInfoModel(
      id: doc.id,
      title: data['title'] ?? '',
      content: data['content'] ?? '',
      author: data['author'] ?? 'Admin Sarpras',
      createdAt: ts?.toDate() ?? DateTime.now(),
    );
  }
}

class InfoService {
  final CollectionReference _infoRef =
      FirebaseFirestore.instance.collection('campus_infos');

  Stream<List<CampusInfoModel>> streamInfos() {
    return _infoRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(CampusInfoModel.fromDoc).toList());
  }

  Future<void> addInfo({
    required String title,
    required String content,
    String author = 'Admin Sarpras',
  }) async {
    await _infoRef.add({
      'title': title.trim(),
      'content': content.trim(),
      'author': author,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteInfo(String id) async {
    await _infoRef.doc(id).delete();
  }
}