import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Servicio de autenticación biométrica y almacenamiento seguro de la master
/// key por perfil (fase 8a).
class BiometricService {
  BiometricService({LocalAuthentication? auth, FlutterSecureStorage? storage})
    : _auth = auth ?? LocalAuthentication(),
      _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  static final BiometricService instance = BiometricService();

  static const _keyPrefix = 'biometric_master_key_';

  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  /// ¿El dispositivo soporta biometría Y hay al menos una huella/face
  /// enrolada?
  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  /// ¿Hay una master key guardada para este perfil?
  Future<bool> hasStoredKey(int profileId) async {
    try {
      return await _storage.containsKey(key: '$_keyPrefix$profileId');
    } catch (_) {
      return false;
    }
  }

  /// Almacena la master key. Llamar SOLO con sesión activa.
  Future<void> storeMasterKey(int profileId, Uint8List bytes) async {
    await _storage.write(
      key: '$_keyPrefix$profileId',
      value: base64Encode(bytes),
    );
  }

  /// Recupera la master key. null si no existe.
  Future<Uint8List?> retrieveMasterKey(int profileId) async {
    final v = await _storage.read(key: '$_keyPrefix$profileId');
    if (v == null) return null;
    return base64Decode(v);
  }

  Future<void> deleteMasterKey(int profileId) async {
    try {
      await _storage.delete(key: '$_keyPrefix$profileId');
    } catch (_) {
      // Si el almacenamiento seguro no está disponible, ignorar.
    }
  }

  Future<void> clearAll() async {
    try {
      await _storage.deleteAll();
    } catch (_) {
      // Si el almacenamiento seguro no está disponible, ignorar.
    }
  }

  /// Prompt de biometría. Devuelve true si autenticó OK.
  /// [reason] es el texto que se muestra en el prompt del OS.
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: false,
        ),
      );
    } on PlatformException catch (_) {
      // lockedOut, permanentlyLockedOut, notAvailable, etc.
      // Todos los manejamos como "no autenticó".
      return false;
    } catch (_) {
      return false;
    }
  }
}
