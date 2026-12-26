import 'package:cloud_firestore/cloud_firestore.dart';

class CampusInfoModel {
  final String id;
  final String title;
  final String content;
  final String author;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String updatedBy;

  CampusInfoModel({
    required this.id,
    required this.title,
    required this.content,
    required this.author,
    required this.createdAt,
    this.updatedAt,
    this.updatedBy = '',
  });

  factory CampusInfoModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final ts = data['createdAt'];
    final updTs = data['updatedAt'];
    return CampusInfoModel(
      id: doc.id,
      title: (data['title'] ?? '').toString(),
      content: (data['content'] ?? '').toString(),
      author: (data['author'] ?? 'Admin Sarpras').toString(),
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      updatedAt: updTs is Timestamp ? updTs.toDate() : null,
      updatedBy: (data['updatedBy'] ?? '').toString(),
    );
  }
}

class InfoService {
  final CollectionReference _infoRef = FirebaseFirestore.instance.collection(
    'campus_infos',
  );

  Stream<List<CampusInfoModel>> streamInfos() {
    return _infoRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(CampusInfoModel.fromDoc).toList());
  }

  Future<String> addInfo({
    required String title,
    required String content,
    String author = 'Admin Sarpras',
  }) async {
    final cleanAuthor = author.trim().isNotEmpty
        ? author.trim()
        : 'Admin Sarpras';
    final docRef = await _infoRef.add({
      'title': title.trim(),
      'content': content.trim(),
      'author': cleanAuthor,
      'updatedBy': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  Future<void> updateInfo({
    required String id,
    required String title,
    required String content,
    String updatedBy = '',
  }) async {
    await _infoRef.doc(id).update({
      'title': title.trim(),
      'content': content.trim(),
      'updatedBy': updatedBy.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteInfo(String id) async {
    await _infoRef.doc(id).delete();
  }
}
