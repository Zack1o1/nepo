import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class CloudinaryService {
  static const String cloudName = "dgxeeibxk";
  static const String uploadPreset = "nepogram_unsigned";

  static Future<String> uploadImage(File file) async {
    final url = Uri.parse(
      "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
    );

    final request = http.MultipartRequest("POST", url)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final response = await request.send();
    final body = await response.stream.bytesToString();

    if (response.statusCode == 200) {
      final data = jsonDecode(body) as Map<String, dynamic>;
      final secureUrl = (data['secure_url'] ?? '').toString();
      if (secureUrl.isEmpty) throw Exception("Cloudinary: missing secure_url");
      return secureUrl;
    }

    throw Exception("Cloudinary upload failed: ${response.statusCode} $body");
  }

  static Future<String> uploadVideo(File file) async {
    final url = Uri.parse(
      "https://api.cloudinary.com/v1_1/$cloudName/video/upload",
    );

    final req = http.MultipartRequest("POST", url)
      ..fields['upload_preset'] = uploadPreset
      ..fields['resource_type'] =
          "video" // safe
      ..files.add(await http.MultipartFile.fromPath("file", file.path));

    final res = await req.send();
    final body = await res.stream.bytesToString();

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception("Cloudinary video upload failed: $body");
    }

    final data = jsonDecode(body);
    return (data['secure_url'] ?? "").toString();
  }
}
