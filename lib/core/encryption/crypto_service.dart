import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/helpers.dart' as crypto_helpers;

export 'package:cryptography/cryptography.dart'
    show SecretBoxAuthenticationError, SecretKey, SecretKeyData;

// ─────────────────────────────────────────────────────────────────────────────
// Primitivas criptográficas sin estado.
// Toda la sesión de un perfil desbloqueado la maneja [ProfileSession].
// ─────────────────────────────────────────────────────────────────────────────
class CryptoService {
  CryptoService._();
  static final CryptoService instance = CryptoService._();

  static const int kdfIterationsLegacy = 120000;
  static const int kdfIterationsCurrent = 600000;
  static const int defaultKdfIterations = kdfIterationsCurrent;
  static int _kdfIterations = defaultKdfIterations;

  /// Número efectivo de iteraciones PBKDF2 usadas para derivar KEK de PIN.
  static int get kdfIterations => _kdfIterations;

  /// Solo para pruebas: reduce las iteraciones PBKDF2 en suites rápidas.
  static void setTestKdfIterations(int iterations) {
    if (iterations <= 0) {
      throw ArgumentError.value(iterations, 'iterations', 'Debe ser > 0');
    }
    _kdfIterations = iterations;
  }

  /// Solo para pruebas: restaura el valor de producción de [kdfIterations].
  static void resetKdfIterations() {
    _kdfIterations = defaultKdfIterations;
  }

  static const int keyLengthBytes = 32; // 256 bits (AES-256)
  static const int saltLengthBytes = 16; // 128 bits
  static const int nonceLengthBytes = 12; // 96 bits (estándar GCM)
  static const int macLengthBytes = 16; // 128 bits (tag GCM)
  static const int recoveryCodeBytesLength = 20; // 160 bits
  static const int recoveryCodeCharsLength = 32; // 20 * 8 / 5 = 32 chars Base32
  static const int _envelopeVersion = 1;

  static const String _pinVerifyLabel = 'finanzas::pin_verify';
  static const String _recoveryVerifyLabel = 'finanzas::recovery_verify';
  static final Uint8List _recoveryInfoBytes = Uint8List.fromList(
    utf8.encode('finanzas::recovery_kek_v1'),
  );

  static final AesGcm _aesGcm = AesGcm.with256bits();
  static final Hmac _hmacSha256 = Hmac.sha256();
  static final Hkdf _hkdfSha256 = Hkdf(
    hmac: Hmac.sha256(),
    outputLength: keyLengthBytes,
  );

  // ─── Aleatoriedad ──────────────────────────────────────────────────────────
  Uint8List generateSalt() => crypto_helpers.randomBytes(saltLengthBytes);

  /// Master key aleatoria de 32 bytes. Nunca sale del dispositivo sin cifrar.
  Uint8List generateMasterKey() => crypto_helpers.randomBytes(keyLengthBytes);

  // ─── Derivación de KEK ─────────────────────────────────────────────────────

  /// Deriva la KEK del PIN usando PBKDF2-HMAC-SHA256.
  /// Para cargas altas (>= 10 000 iteraciones) se ejecuta en un isolate
  /// secundario para no bloquear el hilo de UI.
  Future<SecretKeyData> deriveKek(
    String secret,
    Uint8List salt, {
    int? iterations,
  }) async {
    final effectiveIterations = iterations ?? _kdfIterations;
    final secretBytes = Uint8List.fromList(utf8.encode(secret));
    final saltCopy = Uint8List.fromList(salt);

    final derived = effectiveIterations >= 10000
        ? await Isolate.run(
            () =>
                _derivePbkdf2Bytes(secretBytes, saltCopy, effectiveIterations),
          )
        : await _derivePbkdf2Bytes(secretBytes, saltCopy, effectiveIterations);

    secretBytes.fillRange(0, secretBytes.length, 0);
    return SecretKeyData(derived, overwriteWhenDestroyed: true);
  }

  /// Deriva la KEK del código de recuperación mediante HKDF-SHA256.
  /// Al contar el código con 160 bits de entropía criptográfica aleatoria,
  /// HKDF ofrece la misma seguridad en <1 ms sin coste de PBKDF2.
  Future<SecretKeyData> deriveRecoveryKek(
    Uint8List recoveryBytes,
    Uint8List salt,
  ) async {
    if (recoveryBytes.length != recoveryCodeBytesLength) {
      throw CryptoException('Longitud de código de recuperación inválida');
    }
    final key = await _hkdfSha256.deriveKey(
      secretKey: SecretKey(recoveryBytes),
      nonce: salt,
      info: _recoveryInfoBytes,
    );
    final bytes = Uint8List.fromList(key.bytes);
    key.destroy();
    return SecretKeyData(bytes, overwriteWhenDestroyed: true);
  }

  // ─── Verificadores (HMAC sobre etiqueta fija) ─────────────────────────────
  Future<Uint8List> computePinVerifier(SecretKey pinKek) =>
      _hmacLabel(pinKek, _pinVerifyLabel);

  Future<Uint8List> computeRecoveryVerifier(SecretKey recoveryKek) =>
      _hmacLabel(recoveryKek, _recoveryVerifyLabel);

  Future<Uint8List> _hmacLabel(SecretKey key, String label) async {
    final mac = await _hmacSha256.calculateMac(
      utf8.encode(label),
      secretKey: key,
    );
    return Uint8List.fromList(mac.bytes);
  }

  // ─── Wrap / unwrap de la master key ────────────────────────────────────────
  Future<Uint8List> wrapMasterKey(SecretKey kek, Uint8List masterKey) =>
      encrypt(kek, masterKey);

  Future<Uint8List> unwrapMasterKey(SecretKey kek, Uint8List blob) =>
      decrypt(kek, blob);

  // ─── AES-256-GCM ───────────────────────────────────────────────────────────
  // Formato del blob (versión 1):
  //   [1B versión][12B nonce][ciphertext][16B tag]
  Future<Uint8List> encrypt(SecretKey key, Uint8List plaintext) async {
    final nonce = crypto_helpers.randomBytes(nonceLengthBytes);
    final box = await _aesGcm.encrypt(plaintext, secretKey: key, nonce: nonce);
    return (BytesBuilder(copy: false)
          ..addByte(_envelopeVersion)
          ..add(box.nonce)
          ..add(box.cipherText)
          ..add(box.mac.bytes))
        .toBytes();
  }

  Future<Uint8List> decrypt(SecretKey key, Uint8List envelope) async {
    if (envelope.length < 1 + nonceLengthBytes + macLengthBytes) {
      throw CryptoException('Blob cifrado demasiado corto');
    }
    if (envelope[0] != _envelopeVersion) {
      throw CryptoException('Versión de blob desconocida: ${envelope[0]}');
    }
    const nonceStart = 1;
    const ctStart = nonceStart + nonceLengthBytes;
    final macStart = envelope.length - macLengthBytes;
    final box = SecretBox(
      Uint8List.sublistView(envelope, ctStart, macStart),
      nonce: Uint8List.sublistView(envelope, nonceStart, ctStart),
      mac: Mac(Uint8List.sublistView(envelope, macStart)),
    );
    final clear = await _aesGcm.decrypt(box, secretKey: key);
    return Uint8List.fromList(clear);
  }

  // ─── Atajos ────────────────────────────────────────────────────────────────
  Future<Uint8List> encryptString(SecretKey key, String text) =>
      encrypt(key, Uint8List.fromList(utf8.encode(text)));

  Future<String> decryptString(SecretKey key, Uint8List blob) async =>
      utf8.decode(await decrypt(key, blob));

  Future<Uint8List> encryptJson(SecretKey key, Map<String, dynamic> json) =>
      encryptString(key, jsonEncode(json));

  Future<Map<String, dynamic>> decryptJson(
    SecretKey key,
    Uint8List blob,
  ) async => jsonDecode(await decryptString(key, blob)) as Map<String, dynamic>;

  // ─── Código de recuperación (Base32 Crockford, 160 bits = 32 chars) ────────
  static const String _crockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  static final Int8List _crockfordDecodeTable = _buildCrockfordDecodeTable();

  static Int8List _buildCrockfordDecodeTable() {
    final table = Int8List(128)..fillRange(0, 128, -1);
    for (var i = 0; i < _crockford.length; i++) {
      final upper = _crockford.codeUnitAt(i);
      table[upper] = i;
      if (upper >= 0x41 && upper <= 0x5A) {
        table[upper + 32] = i; // minúscula
      }
    }
    // Confusables Crockford: O/o -> 0, I/i/L/l -> 1
    table['O'.codeUnitAt(0)] = 0;
    table['o'.codeUnitAt(0)] = 0;
    table['I'.codeUnitAt(0)] = 1;
    table['i'.codeUnitAt(0)] = 1;
    table['L'.codeUnitAt(0)] = 1;
    table['l'.codeUnitAt(0)] = 1;
    return table;
  }

  /// Genera un código en formato XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX.
  String generateRecoveryCode() {
    final bytes = crypto_helpers.randomBytes(recoveryCodeBytesLength);
    final encoded = _base32Encode(bytes);
    final out = StringBuffer();
    for (var i = 0; i < encoded.length; i++) {
      if (i > 0 && i % 4 == 0) out.write('-');
      out.writeCharCode(encoded.codeUnitAt(i));
    }
    return out.toString();
  }

  /// Normaliza lo que el usuario teclea en una sola pasada:
  /// ignora espacios/guiones/guiones bajos, pasa a mayúsculas y resuelve
  /// confusables (O->0, I/L->1).
  String normalizeRecoveryCode(String input) {
    final buf = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      var unit = input.codeUnitAt(i);
      // Espacios, tabs, saltos, '-' (45), '_' (95)
      if (unit <= 0x20 || unit == 0x2D || unit == 0x5F) continue;
      if (unit >= 0x61 && unit <= 0x7A) {
        unit -= 32; // ASCII a-z -> A-Z
      }
      if (unit == 0x4F) {
        unit = 0x30; // O -> 0
      } else if (unit == 0x49 || unit == 0x4C) {
        unit = 0x31; // I / L -> 1
      }
      buf.writeCharCode(unit);
    }
    return buf.toString();
  }

  /// Reconstruye exactamente 20 bytes desde un código Base32 Crockford válido.
  Uint8List recoveryCodeToBytes(String input) {
    final out = Uint8List(recoveryCodeBytesLength);
    var outIndex = 0;
    var charCount = 0;
    var bits = 0;
    var value = 0;

    for (var i = 0; i < input.length; i++) {
      final unit = input.codeUnitAt(i);
      if (unit <= 0x20 || unit == 0x2D || unit == 0x5F) continue;
      if (unit >= 128) {
        throw CryptoException('Carácter inválido en código de recuperación');
      }
      final v = _crockfordDecodeTable[unit];
      if (v < 0) {
        throw CryptoException(
          'Carácter inválido en código: "${String.fromCharCode(unit)}"',
        );
      }
      charCount++;
      if (charCount > recoveryCodeCharsLength) {
        throw CryptoException('Código de recuperación demasiado largo');
      }
      value = (value << 5) | v;
      bits += 5;
      if (bits >= 8) {
        bits -= 8;
        out[outIndex++] = (value >> bits) & 0xFF;
      }
    }

    if (charCount != recoveryCodeCharsLength ||
        outIndex != recoveryCodeBytesLength ||
        bits != 0) {
      throw CryptoException(
        'El código de recuperación debe tener $recoveryCodeCharsLength caracteres válidos',
      );
    }
    return out;
  }

  String _base32Encode(Uint8List data) {
    final buf = StringBuffer();
    var bits = 0;
    var value = 0;
    for (final byte in data) {
      value = (value << 8) | byte;
      bits += 8;
      while (bits >= 5) {
        bits -= 5;
        buf.write(_crockford[(value >> bits) & 0x1F]);
      }
    }
    if (bits > 0) {
      buf.write(_crockford[(value << (5 - bits)) & 0x1F]);
    }
    return buf.toString();
  }

  // ─── Comparación en tiempo constante ───────────────────────────────────────
  bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

Future<Uint8List> _derivePbkdf2Bytes(
  Uint8List secretBytes,
  Uint8List salt,
  int iterations,
) async {
  final pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: CryptoService.keyLengthBytes * 8,
  );
  final key = await pbkdf2.deriveKey(
    secretKey: SecretKey(secretBytes),
    nonce: salt,
  );
  final bytes = await key.extractBytes();
  return Uint8List.fromList(bytes);
}

// ─────────────────────────────────────────────────────────────────────────────
// Excepciones
// ─────────────────────────────────────────────────────────────────────────────
class CryptoException implements Exception {
  final String message;
  CryptoException(this.message);
  @override
  String toString() => 'CryptoException: $message';
}

class InvalidPinException implements Exception {
  @override
  String toString() => 'InvalidPinException';
}

class InvalidRecoveryCodeException implements Exception {
  @override
  String toString() => 'InvalidRecoveryCodeException';
}
