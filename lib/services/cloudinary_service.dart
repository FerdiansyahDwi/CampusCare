import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class CloudinaryService {
  static const String _cloudName = 'ffbtx669';
  static const String _uploadPreset = 'campuscare_unsigned';

  Future<String> uploadImage(File imageFile) async {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 25),
    );
    final response = await http.Response.fromStream(streamedResponse)
        .timeout(const Duration(seconds: 25));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final secureUrl = data['secure_url'] as String?;

      if (secureUrl == null || secureUrl.isEmpty) {
        throw Exception('URL foto tidak ditemukan pada respons Cloudinary.');
      }
      return secureUrl;
    }

    throw Exception(
      'Upload ke Cloudinary gagal (${response.statusCode}): ${response.body}',
    );
  }
}
