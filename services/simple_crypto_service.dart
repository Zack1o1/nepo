import 'dart:convert';

class SimpleCryptoService {
  SimpleCryptoService._();
  static final SimpleCryptoService instance = SimpleCryptoService._();

  static const String _secret = "nepogram_simple_key_v1";

  String encryptText(String plainText) {
    final textBytes = utf8.encode(plainText);
    final keyBytes = utf8.encode(_secret);

    final out = List<int>.generate(textBytes.length, (i) {
      return textBytes[i] ^ keyBytes[i % keyBytes.length];
    });

    return base64Encode(out);
  }

  String decryptText(String encryptedBase64) {
    try {
      final encBytes = base64Decode(encryptedBase64);
      final keyBytes = utf8.encode(_secret);

      final out = List<int>.generate(encBytes.length, (i) {
        return encBytes[i] ^ keyBytes[i % keyBytes.length];
      });

      return utf8.decode(out);
    } catch (_) {
      return "Unable to decrypt";
    }
  }
}
