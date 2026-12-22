import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/pbkdf2.dart';
import 'package:pointycastle/macs/hmac.dart';

/// Utilities for AES-256-CBC encryption and decryption of backup texts based on a user-provided password.
class EncryptionUtils {
  /// Minimum required length for newly created backup encryption passwords.
  static const int minimumPasswordLength = 12;

  /// Key derivation identifier stored in encrypted JSON exports.
  static const String pbkdf2Sha256Kdf = 'pbkdf2-sha256';

  /// Default PBKDF2 iteration count for new encrypted exports.
  static const int defaultIterations = 100000;

  static const int _maxIterations = 2000000;
  static const int _saltByteLength = 16;
  static const int _keyByteLength = 32;
  static const int _hmacBlockSize = 64;
  static const int _ivBase64Length = 24;

  /// Generates a random 16-byte initialization vector.
  IV get generateIv => IV.fromSecureRandom(16);

  /// Creates an [Encrypter] and JSON-serializable KDF parameters for exporting notes with [password].
  ///
  /// Key derivation runs in a background isolate so the UI remains responsive.
  Future<({Encrypter encrypter, Map<String, Object> parameters})> forExport(String password) async {
    if (password.isEmpty) {
      throw const FormatException('The password for AES encryption cannot be empty');
    }

    final salt = IV.fromSecureRandom(_saltByteLength).bytes;
    final keyBytes = await _deriveKeyInIsolate(password: password, salt: salt, iterations: defaultIterations);

    return (
      encrypter: Encrypter(AES(Key(keyBytes), mode: AESMode.cbc)),
      parameters: <String, Object>{'kdf': pbkdf2Sha256Kdf, 'iterations': defaultIterations, 'salt': base64Encode(salt)},
    );
  }

  /// Creates an [Encrypter] for importing an encrypted JSON backup with [password] and optional KDF [parameters].
  ///
  /// When [parameters] is `null`, falls back to the legacy format where the raw UTF-8 bytes of [password] must be
  /// exactly 32 bytes long.
  Future<Encrypter> forImport(String password, Object? parameters) async {
    if (parameters == null) {
      return _legacyEncrypter(password);
    }

    if (parameters is! Map) {
      throw const FormatException('Invalid encryption parameters format');
    }

    final kdf = parameters['kdf'];
    final iterations = parameters['iterations'];
    final saltBase64 = parameters['salt'];

    if (kdf != pbkdf2Sha256Kdf ||
        iterations is! int ||
        iterations <= 0 ||
        iterations > _maxIterations ||
        saltBase64 is! String ||
        saltBase64.isEmpty) {
      throw const FormatException('Unsupported encryption parameters');
    }

    final Uint8List salt;
    try {
      salt = base64Decode(saltBase64);
    } on FormatException {
      throw const FormatException('Invalid encryption salt');
    }

    if (salt.isEmpty) {
      throw const FormatException('Empty encryption salt');
    }

    final keyBytes = await _deriveKeyInIsolate(password: password, salt: salt, iterations: iterations);

    return Encrypter(AES(Key(keyBytes), mode: AESMode.cbc));
  }

  /// Extracts the initialization vector and the cipher from [encryptedText].
  ///
  /// The initialization vector is stored in the first 24 Base64 characters of [encryptedText].
  (IV, String) extractIvAndCipher(String encryptedText) {
    if (encryptedText.length < _ivBase64Length) {
      throw const FormatException('Encrypted text is shorter than the initialization vector');
    }

    final ivBase64 = encryptedText.substring(0, _ivBase64Length);
    final iv = IV.fromBase64(ivBase64);
    final cipherBase64 = encryptedText.substring(_ivBase64Length);

    return (iv, cipherBase64);
  }

  /// Encrypts [text] with [encrypter], returning an empty string unchanged so empty fields never fail.
  String encryptText(Encrypter encrypter, String text) {
    if (text.isEmpty) {
      return '';
    }

    final iv = generateIv;
    final cipher = encrypter.encrypt(text, iv: iv);

    return iv.base64 + cipher.base64;
  }

  /// Decrypts [encryptedText] with [encrypter], returning an empty string unchanged.
  String decryptText(Encrypter encrypter, String encryptedText) {
    if (encryptedText.isEmpty) {
      return '';
    }

    final (iv, cipherBase64) = extractIvAndCipher(encryptedText);

    return encrypter.decrypt64(cipherBase64, iv: iv);
  }

  Encrypter _legacyEncrypter(String password) {
    final passwordBytes = Uint8List.fromList(utf8.encode(password));
    if (passwordBytes.length != _keyByteLength) {
      throw FormatException(
        'Legacy AES decryption password must be exactly $_keyByteLength UTF-8 bytes long, not ${passwordBytes.length}',
      );
    }

    return Encrypter(AES(Key(passwordBytes), mode: AESMode.cbc));
  }

  Future<Uint8List> _deriveKeyInIsolate({required String password, required Uint8List salt, required int iterations}) {
    final passwordBytes = Uint8List.fromList(utf8.encode(password));

    return Isolate.run(() {
      final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), _hmacBlockSize))
        ..init(Pbkdf2Parameters(salt, iterations, _keyByteLength));

      return derivator.process(passwordBytes);
    });
  }
}
