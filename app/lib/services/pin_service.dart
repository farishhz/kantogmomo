import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Kunci PIN disimpan sebagai hash SHA-256 + salt di Android Keystore.
/// PIN mentah tidak pernah disimpan.
class PinService {
  static final PinService instance = PinService._();
  PinService._();

  static const _key = 'app_pin_hash';
  static const _saltKey = 'app_pin_salt';
  static const _lengthKey = 'app_pin_length';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<bool> hasPin() async {
    final raw = await _storage.read(key: _key);
    return raw != null && raw.isNotEmpty;
  }

  /// Panjang PIN tersimpan (default 4 digit sesuai Auth30 keypad).
  Future<int> pinLength() async {
    final raw = await _storage.read(key: _lengthKey);
    final parsed = int.tryParse(raw ?? '');
    if (parsed == null || parsed < 4 || parsed > 8) return 4;
    return parsed;
  }

  Future<void> setPin(String pin) async {
    final salt = base64Encode(_randomSalt());
    await _storage.write(key: _saltKey, value: salt);
    await _storage.write(key: _lengthKey, value: '${pin.length}');
    await _storage.write(key: _key, value: await _hash(pin, salt));
  }

  Future<bool> verify(String pin) async {
    final saved = await _storage.read(key: _key);
    final salt = await _storage.read(key: _saltKey);
    if (saved == null || salt == null) return false;
    return saved == await _hash(pin, salt);
  }

  Future<void> clear() async {
    await _storage.delete(key: _key);
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _lengthKey);
  }

  List<int> _randomSalt() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256));
  }

  Future<String> _hash(String pin, String salt) async {
    // PBKDF2-HMAC-SHA256 dipakai sebagai fungsi turunan kunci_PIN; salt unik
    // membuat hash tidak bisa dibaca langsung dari penyimpanan.
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 20000,
      bits: 256,
    );
    final key = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(pin)),
      nonce: utf8.encode(salt),
    );
    return base64Encode(await key.extractBytes());
  }
}
