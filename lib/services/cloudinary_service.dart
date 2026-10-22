import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

class CloudinaryService {
    static const String _cloudName = 's4f6fbtv';
    static const String _uploadPreset = 'ml_default';

    static Future<String?> uploadImage(
        Uint8List bytes, {
        String? folder,
        String? publicId,
    }) async {
        try {
            final uri = Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload');
            final request = http.MultipartRequest('POST', uri);
            request.fields['upload_preset'] = _uploadPreset;
            if (folder != null && folder.isNotEmpty) {
                request.fields['folder'] = folder;
            }
            if (publicId != null && publicId.isNotEmpty) {
                request.fields['public_id'] = publicId;
            }
            request.files.add(http.MultipartFile.fromBytes(
                'file',
                bytes,
                filename: '${publicId ?? 'upload'}.jpg',
            ));

            final streamed = await request.send().timeout(const Duration(seconds: 60));
            final response = await http.Response.fromStream(streamed);

            if (response.statusCode == 200) {
                final data = jsonDecode(response.body);
                final url = data['secure_url'] as String?;
                debugPrint('Cloudinary OK: $url');
                return url;
            }
            debugPrint('Cloudinary fail ${response.statusCode}: ${response.body}');
            return null;
        } catch (e) {
            debugPrint('Cloudinary error: $e');
            return null;
        }
    }
}
