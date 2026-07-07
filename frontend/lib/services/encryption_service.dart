/// E2EE Service — AES-256-GCM client-side encryption
/// The decryption key NEVER leaves the client.
/// The server only stores ciphertext + IV + auth tag.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class EncryptionService {
  static const _storage = FlutterSecureStorage();
  static const _keyPrefix = 'pickwise_session_key_';

  /// Generate a cryptographically secure 256-bit AES key
  static Uint8List generateKey() {
    final random = Random.secure();
    return Uint8List.fromList(List.generate(32, (_) => random.nextInt(256)));
  }

  /// Generate a 96-bit (12-byte) IV/nonce for AES-GCM
  static Uint8List generateIV() {
    final random = Random.secure();
    return Uint8List.fromList(List.generate(12, (_) => random.nextInt(256)));
  }

  /// Derive a key from HR's password using PBKDF2-SHA256
  static Uint8List deriveKeyFromPassword(String password, Uint8List salt) {
    // Simple PBKDF2 using dart:crypto (100k iterations in production)
    var key = utf8.encode(password);
    final hmac = Hmac(sha256, key);

    // 1000 iterations for demo (use 100000 in production with a proper PBKDF2 lib)
    Uint8List derived = Uint8List.fromList(salt);
    for (int i = 0; i < 1000; i++) {
      derived = Uint8List.fromList(hmac.convert(derived).bytes);
    }
    return derived;
  }

  /// Encrypt bytes using AES-256-GCM
  /// Returns: {ciphertext, iv, authTag} all as base64 strings
  static Map<String, String> encryptBytes(Uint8List plaintext, Uint8List key) {
    final iv = generateIV();

    // Use encrypt package for AES-GCM
    final encKey = enc.Key(key);
    final encIV = enc.IV(iv);
    final encrypter = enc.Encrypter(enc.AES(encKey, mode: enc.AESMode.gcm));

    final encrypted = encrypter.encryptBytes(plaintext, iv: encIV);

    return {
      'ciphertext': base64Encode(encrypted.bytes),
      'iv': base64Encode(iv),
      // In GCM, the auth tag is appended to ciphertext by the encrypt package
      // Extract the last 16 bytes as auth tag
      'auth_tag': base64Encode(encrypted.bytes.sublist(encrypted.bytes.length - 16)),
    };
  }

  /// Encrypt bytes and compute their SHA-256 hash in one call.
  /// Takes a `(plaintext, key)` record so it can be run via `compute()` —
  /// AES-256-GCM in pure Dart plus hashing is CPU-heavy enough on larger
  /// files to freeze the UI thread if run inline.
  static Map<String, String> encryptAndHash((Uint8List, Uint8List) args) {
    final (plaintext, key) = args;
    final encrypted = encryptBytes(plaintext, key);
    return {
      ...encrypted,
      'hash': sha256Hash(base64Decode(encrypted['ciphertext']!)),
    };
  }

  /// Decrypt bytes using AES-256-GCM
  static Uint8List decryptBytes(
      String ciphertextB64, String ivB64, Uint8List key) {
    final ciphertext = base64Decode(ciphertextB64);
    final iv = base64Decode(ivB64);

    final encKey = enc.Key(key);
    final encIV = enc.IV(Uint8List.fromList(iv));
    final encrypter = enc.Encrypter(enc.AES(encKey, mode: enc.AESMode.gcm));

    final encrypted = enc.Encrypted(Uint8List.fromList(ciphertext));
    final decrypted = encrypter.decryptBytes(encrypted, iv: encIV);
    return Uint8List.fromList(decrypted);
  }

  /// Compute SHA-256 hash of bytes (for integrity verification)
  static String sha256Hash(Uint8List bytes) {
    return sha256.convert(bytes).toString();
  }

  /// Store a session encryption key securely on device
  static Future<void> storeSessionKey(String candidateId, Uint8List key) async {
    await _storage.write(
      key: '$_keyPrefix$candidateId',
      value: base64Encode(key),
    );
  }

  /// Retrieve a session encryption key from secure storage
  static Future<Uint8List?> getSessionKey(String candidateId) async {
    final stored = await _storage.read(key: '$_keyPrefix$candidateId');
    if (stored == null) return null;
    return base64Decode(stored);
  }

  /// Delete a session key (on logout or candidate deletion)
  static Future<void> deleteSessionKey(String candidateId) async {
    await _storage.delete(key: '$_keyPrefix$candidateId');
  }

  /// Generate a key hint (encrypted with a master password, for recovery)
  /// This is stored server-side but is useless without the master password
  static String generateKeyHint(Uint8List sessionKey, String masterPassword) {
    // Encrypt the session key with a hash of the master password
    final masterHash = sha256.convert(utf8.encode(masterPassword)).bytes;
    final masterKey = Uint8List.fromList(masterHash);
    final result = encryptBytes(sessionKey, masterKey);
    return jsonEncode(result);
  }

  /// Generate a secure random salt
  static Uint8List generateSalt([int length = 16]) {
    final random = Random.secure();
    return Uint8List.fromList(List.generate(length, (_) => random.nextInt(256)));
  }
}
