// add David (file baru untuk menambahkan model room)
class RoomModel {
  final String id;
  final String code;
  final String name;
  final String location;

  const RoomModel({
    required this.id,
    required this.code,
    required this.name,
    required this.location,
  });

  String get fullTitle => '$code · $name';

  /// Payload yang akan di-encode ke dalam QR Code
  String get qrData => 'campuscare://report?room=$code';
}