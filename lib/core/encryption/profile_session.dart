import 'dart:typed_data';

import 'crypto_service.dart';

/// Material criptográfico a persistir en la base de datos al crear un perfil.
/// [recoveryCode] debe mostrarse al usuario una sola vez al crear el perfil.
class NewProfileCryptoMaterial {
  final Uint8List salt;
  final Uint8List pinHash;
  final Uint8List encryptedMasterKeyWithPin;
  final Uint8List recoverySalt;
  final Uint8List recoveryCodeHash;
  final Uint8List encryptedMasterKeyWithRecovery;
  final String recoveryCode;

  const NewProfileCryptoMaterial({
    required this.salt,
    required this.pinHash,
    required this.encryptedMasterKeyWithPin,
    required this.recoverySalt,
    required this.recoveryCodeHash,
    required this.encryptedMasterKeyWithRecovery,
    required this.recoveryCode,
  });
}

/// Sesión activa de un perfil desbloqueado: mantiene la master key en memoria.
/// Debe descartarse mediante [dispose] al bloquear el perfil.
class ProfileSession {
  int? profileId;
  final SecretKeyData _masterKey;
  bool _disposed = false;

  ProfileSession._(this.profileId, this._masterKey);

  bool get isDisposed => _disposed || _masterKey.isDestroyed;

  void _ensureActive() {
    if (isDisposed) {
      throw StateError('La sesión del perfil está bloqueada.');
    }
  }

  /// Devuelve una vista de sesión con el ID asignado tras insertar en BD.
  ProfileSession withProfileId(int id) {
    _ensureActive();
    return ProfileSession._(id, _masterKey);
  }

  /// Crea una sesión y material criptográfico para un perfil nuevo.
  static Future<({ProfileSession session, NewProfileCryptoMaterial material})>
  create({required String pin}) async {
    final c = CryptoService.instance;

    final masterKeyBytes = c.generateMasterKey();
    final masterKey = SecretKeyData(
      Uint8List.fromList(masterKeyBytes),
      overwriteWhenDestroyed: true,
    );

    final pinSalt = c.generateSalt();
    final pinKek = await c.deriveKek(pin, pinSalt);
    final Uint8List pinHash;
    final Uint8List wrappedPin;
    try {
      pinHash = await c.computePinVerifier(pinKek);
      wrappedPin = await c.wrapMasterKey(pinKek, masterKeyBytes);
    } finally {
      pinKek.destroy();
    }

    final recoveryCode = c.generateRecoveryCode();
    final recoveryBytes = c.recoveryCodeToBytes(recoveryCode);
    final recoverySalt = c.generateSalt();
    final recoveryKek = await c.deriveRecoveryKek(recoveryBytes, recoverySalt);
    final Uint8List recoveryHash;
    final Uint8List wrappedRecovery;
    try {
      recoveryHash = await c.computeRecoveryVerifier(recoveryKek);
      wrappedRecovery = await c.wrapMasterKey(recoveryKek, masterKeyBytes);
    } finally {
      recoveryKek.destroy();
      recoveryBytes.fillRange(0, recoveryBytes.length, 0);
      masterKeyBytes.fillRange(0, masterKeyBytes.length, 0);
    }

    return (
      session: ProfileSession._(null, masterKey),
      material: NewProfileCryptoMaterial(
        salt: pinSalt,
        pinHash: pinHash,
        encryptedMasterKeyWithPin: wrappedPin,
        recoverySalt: recoverySalt,
        recoveryCodeHash: recoveryHash,
        encryptedMasterKeyWithRecovery: wrappedRecovery,
        recoveryCode: recoveryCode,
      ),
    );
  }

  /// Construye una sesión a partir de la master key previamente almacenada en
  /// el almacenamiento seguro del dispositivo (desbloqueo biométrico).
  ///
  /// Quien reciba y pase [masterKeyBytes] debe limpiar su buffer con ceros
  /// después de llamar a este método.
  static ProfileSession unlockWithMasterKey({
    required int profileId,
    required Uint8List masterKeyBytes,
  }) {
    if (masterKeyBytes.isEmpty) {
      throw StateError('La master key almacenada está vacía.');
    }
    final masterKey = SecretKeyData(
      Uint8List.fromList(masterKeyBytes),
      overwriteWhenDestroyed: true,
    );
    return ProfileSession._(profileId, masterKey);
  }

  /// Desbloquea la sesión usando el PIN del usuario.
  static Future<ProfileSession> unlockWithPin({
    required int profileId,
    required String pin,
    required Uint8List salt,
    required Uint8List pinHash,
    required Uint8List encryptedMasterKeyWithPin,
  }) async {
    final c = CryptoService.instance;
    final kek = await c.deriveKek(pin, salt);
    try {
      final candidate = await c.computePinVerifier(kek);
      if (!c.constantTimeEquals(candidate, pinHash)) {
        throw InvalidPinException();
      }
      final masterKeyBytes = await c.unwrapMasterKey(
        kek,
        encryptedMasterKeyWithPin,
      );
      final masterKey = SecretKeyData(
        Uint8List.fromList(masterKeyBytes),
        overwriteWhenDestroyed: true,
      );
      masterKeyBytes.fillRange(0, masterKeyBytes.length, 0);
      return ProfileSession._(profileId, masterKey);
    } on SecretBoxAuthenticationError {
      throw InvalidPinException();
    } on CryptoException {
      throw InvalidPinException();
    } finally {
      kek.destroy();
    }
  }

  /// Desbloquea la sesión usando el código de recuperación.
  static Future<ProfileSession> unlockWithRecovery({
    required int profileId,
    required String recoveryCode,
    required Uint8List recoverySalt,
    required Uint8List recoveryCodeHash,
    required Uint8List encryptedMasterKeyWithRecovery,
  }) async {
    final c = CryptoService.instance;
    final Uint8List bytes;
    try {
      bytes = c.recoveryCodeToBytes(recoveryCode);
    } on CryptoException {
      throw InvalidRecoveryCodeException();
    }

    SecretKeyData? kek;
    try {
      kek = await c.deriveRecoveryKek(bytes, recoverySalt);
      final candidate = await c.computeRecoveryVerifier(kek);
      if (!c.constantTimeEquals(candidate, recoveryCodeHash)) {
        throw InvalidRecoveryCodeException();
      }
      final masterKeyBytes = await c.unwrapMasterKey(
        kek,
        encryptedMasterKeyWithRecovery,
      );
      final masterKey = SecretKeyData(
        Uint8List.fromList(masterKeyBytes),
        overwriteWhenDestroyed: true,
      );
      masterKeyBytes.fillRange(0, masterKeyBytes.length, 0);
      return ProfileSession._(profileId, masterKey);
    } on SecretBoxAuthenticationError {
      throw InvalidRecoveryCodeException();
    } on CryptoException {
      throw InvalidRecoveryCodeException();
    } finally {
      kek?.destroy();
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  /// Exporta una copia temporal de la master key (p. ej. para re-envolverla).
  /// Quien la reciba debe limpiar el buffer con ceros tras usarla.
  Future<Uint8List> exportMasterKeyBytes() async {
    _ensureActive();
    return Uint8List.fromList(await _masterKey.extractBytes());
  }

  // ─── Atajos para DAOs y repositorios ───────────────────────────────────────
  Future<Uint8List> encryptString(String text) {
    _ensureActive();
    return CryptoService.instance.encryptString(_masterKey, text);
  }

  Future<String> decryptString(Uint8List blob) {
    _ensureActive();
    return CryptoService.instance.decryptString(_masterKey, blob);
  }

  Future<Uint8List> encryptJson(Map<String, dynamic> json) {
    _ensureActive();
    return CryptoService.instance.encryptJson(_masterKey, json);
  }

  Future<Map<String, dynamic>> decryptJson(Uint8List blob) {
    _ensureActive();
    return CryptoService.instance.decryptJson(_masterKey, blob);
  }

  /// Sobrescribe la master key en memoria e invalida esta sesión.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _masterKey.destroy();
  }
}
