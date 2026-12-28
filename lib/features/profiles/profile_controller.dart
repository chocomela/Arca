import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/encryption/crypto_service.dart';
import '../../core/encryption/profile_session.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/security/biometric_service.dart';
import '../finances/data/finances_repository.dart';

final biometricServiceProvider = Provider<BiometricService>(
  (ref) => BiometricService.instance,
);

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileControllerState>(
      ProfileController.new,
    );

/// Error orientado a mostrar mensajes claros al usuario final.
class ProfileException implements Exception {
  final String userMessage;
  final Object? cause;

  const ProfileException(this.userMessage, {this.cause});

  @override
  String toString() => 'ProfileException: $userMessage';
}

class ProfileControllerState {
  final List<Profile> profiles;
  final ProfileSession? session;
  final int? unlockedProfileId;
  final Map<int, int> failedAttempts;
  final Map<int, DateTime> lockedUntil;
  final bool busy;

  const ProfileControllerState({
    this.profiles = const [],
    this.session,
    this.unlockedProfileId,
    this.failedAttempts = const {},
    this.lockedUntil = const {},
    this.busy = false,
  });

  bool get hasSession =>
      session != null && !session!.isDisposed && unlockedProfileId != null;

  Profile? get activeProfile {
    final id = unlockedProfileId;
    if (id == null) return null;
    for (final profile in profiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  int failedAttemptsFor(int profileId) => failedAttempts[profileId] ?? 0;

  DateTime? lockedUntilFor(int profileId) => lockedUntil[profileId];

  bool isLockedOut(int profileId, {DateTime? now}) {
    final until = lockedUntil[profileId];
    if (until == null) return false;
    return (now ?? DateTime.now()).isBefore(until);
  }

  Duration remainingLockout(int profileId, {DateTime? now}) {
    final until = lockedUntil[profileId];
    if (until == null) return Duration.zero;
    final diff = until.difference(now ?? DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  ProfileControllerState copyWith({
    List<Profile>? profiles,
    ProfileSession? session,
    bool clearSession = false,
    int? unlockedProfileId,
    bool clearUnlockedProfileId = false,
    Map<int, int>? failedAttempts,
    Map<int, DateTime>? lockedUntil,
    bool? busy,
  }) {
    return ProfileControllerState(
      profiles: profiles ?? this.profiles,
      session: clearSession ? null : (session ?? this.session),
      unlockedProfileId: clearUnlockedProfileId
          ? null
          : (unlockedProfileId ?? this.unlockedProfileId),
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: lockedUntil ?? this.lockedUntil,
      busy: busy ?? this.busy,
    );
  }
}

class ProfileController extends Notifier<ProfileControllerState> {
  static const int maxProfiles = 5;
  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 60);

  static final RegExp _pinRegex = RegExp(r'^\d{6}$');
  static final RegExp _legacyPinRegex = RegExp(r'^(\d{4}|\d{6})$');

  /// Valida formato de PIN para creación / cambio de PIN (6 dígitos obligatorio).
  static bool validatePinFormat(String pin) => _pinRegex.hasMatch(pin);

  /// Valida formato de PIN para desbloqueo (acepta 4 dígitos legacy o 6 dígitos).
  static bool validateUnlockPinFormat(String pin) =>
      _legacyPinRegex.hasMatch(pin);

  bool _disposed = false;
  ProfileSession? _pendingSession;

  AppDatabase get _db => ref.read(databaseProvider);

  BiometricService get _biometrics => ref.read(biometricServiceProvider);

  @override
  ProfileControllerState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _pendingSession?.dispose();
      _pendingSession = null;
      state.session?.dispose();
    });

    Future.microtask(_loadInitialProfiles);
    return const ProfileControllerState();
  }

  Future<void> _loadInitialProfiles() async {
    try {
      await refreshProfiles();
    } catch (_) {
      // Ignora cierres de BD si el contenedor fue descartado en pruebas.
    }
  }

  Future<void> refreshProfiles() async {
    final list = await _db.getAllProfiles();
    if (_disposed) return;
    final attempts = <int, int>{};
    final lockouts = <int, DateTime>{};
    for (final profile in list) {
      if (profile.failedAttempts > 0) {
        attempts[profile.id] = profile.failedAttempts;
      }
      final until = profile.lockedUntil;
      if (until != null) {
        lockouts[profile.id] = until;
      }
    }
    state = state.copyWith(
      profiles: list,
      failedAttempts: attempts,
      lockedUntil: lockouts,
    );
  }

  bool isLockedOut(int profileId) => state.isLockedOut(profileId);

  Duration remainingLockout(int profileId) => state.remainingLockout(profileId);

  void _validateName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ProfileException('Ingresa un nombre para el perfil.');
    }
    if (trimmed.length > 40) {
      throw const ProfileException(
        'El nombre del perfil no puede superar los 40 caracteres.',
      );
    }
  }

  void _validatePin(String pin) {
    if (!validatePinFormat(pin)) {
      throw const ProfileException(
        'El PIN debe tener exactamente 6 dígitos numéricos.',
      );
    }
  }

  void _validateUnlockPin(String pin) {
    if (!validateUnlockPinFormat(pin)) {
      throw const ProfileException(
        'El PIN debe tener exactamente 4 o 6 dígitos numéricos.',
      );
    }
  }

  Future<T> _runBusy<T>(Future<T> Function() action) async {
    if (state.busy) {
      throw const ProfileException(
        'Ya hay una operación en curso. Espera un momento.',
      );
    }
    state = state.copyWith(busy: true);
    try {
      return await action();
    } finally {
      if (!_disposed) {
        state = state.copyWith(busy: false);
      }
    }
  }

  /// Crea un perfil nuevo, guarda el código de recuperación cifrado y
  /// devuelve `(profileId, recoveryCode)` para mostrarlo una sola vez.
  ///
  /// Con [refreshList] en `false` (flujo inicial de primer perfil), mantiene
  /// la lista actual hasta que el usuario confirme haber copiado el código y
  /// llame a [activateCreatedSession].
  Future<({int profileId, String recoveryCode})> createProfile({
    required String name,
    required String pin,
    String profileType = 'personal',
    String? businessName,
    String? taxId,
    bool refreshList = true,
  }) {
    _validateName(name);
    _validatePin(pin);
    final normalizedType = profileType.trim().toLowerCase();
    if (normalizedType != 'personal' && normalizedType != 'business') {
      throw const ProfileException('El tipo de perfil no es válido.');
    }
    final trimmedName = name.trim();
    final cleanBusinessName = businessName?.trim();
    final cleanTaxId = taxId?.trim();
    final isBusiness = normalizedType == 'business';

    return _runBusy(() async {
      final count = await _db.countProfiles();
      if (count >= maxProfiles) {
        throw const ProfileException(
          'Has alcanzado el límite máximo de $maxProfiles perfiles.',
        );
      }

      final created = await ProfileSession.create(pin: pin);
      try {
        final encryptedRecovery = await created.session.encryptString(
          created.material.recoveryCode,
        );

        final id = await _db.insertProfile(
          ProfilesCompanion.insert(
            name: trimmedName,
            encryptedRecoveryCode: Value(encryptedRecovery),
            salt: created.material.salt,
            pinHash: created.material.pinHash,
            encryptedMasterKeyWithPin:
                created.material.encryptedMasterKeyWithPin,
            recoverySalt: created.material.recoverySalt,
            recoveryCodeHash: created.material.recoveryCodeHash,
            encryptedMasterKeyWithRecovery:
                created.material.encryptedMasterKeyWithRecovery,
            pinKdfIterations: Value(CryptoService.kdfIterations),
            profileType: Value(normalizedType),
            businessName: Value(
              isBusiness &&
                      cleanBusinessName != null &&
                      cleanBusinessName.isNotEmpty
                  ? cleanBusinessName
                  : null,
            ),
            taxId: Value(
              isBusiness && cleanTaxId != null && cleanTaxId.isNotEmpty
                  ? cleanTaxId
                  : null,
            ),
          ),
        );

        final seededSession = created.session.withProfileId(id);
        try {
          await FinancesRepository(
            db: _db,
            session: seededSession,
          ).seedDefaultCatalogs(profileType: normalizedType);
        } catch (_) {
          await _db.deleteProfileById(id);
          rethrow;
        }

        _pendingSession?.dispose();
        _pendingSession = seededSession;

        if (refreshList) {
          await refreshProfiles();
        }

        return (profileId: id, recoveryCode: created.material.recoveryCode);
      } catch (e) {
        created.session.dispose();
        if (e is ProfileException) rethrow;
        throw ProfileException(
          'No se pudo crear el perfil. Inténtalo de nuevo.',
          cause: e,
        );
      }
    });
  }

  /// Activa la sesión recién creada tras confirmar el código de recuperación.
  Future<void> activateCreatedSession(int profileId) {
    return _runBusy(() async {
      final pending = _pendingSession;
      if (pending == null ||
          pending.profileId != profileId ||
          pending.isDisposed) {
        await refreshProfiles();
        throw const ProfileException(
          'La sesión temporal expiró. Desbloquea tu perfil con tu PIN.',
        );
      }

      _pendingSession = null;
      await _activateSession(pending);
    });
  }

  Future<void> unlockWithPin({required int profileId, required String pin}) {
    _validateUnlockPin(pin);

    return _runBusy(() async {
      final profile = await _db.getProfileById(profileId);
      if (profile == null) {
        throw const ProfileException('El perfil seleccionado ya no existe.');
      }

      final now = DateTime.now();
      final dbLockedUntil = profile.lockedUntil;
      if (dbLockedUntil != null && now.isBefore(dbLockedUntil)) {
        final updatedLockouts = Map<int, DateTime>.from(state.lockedUntil)
          ..[profileId] = dbLockedUntil;
        final updatedAttempts = Map<int, int>.from(state.failedAttempts)
          ..[profileId] = profile.failedAttempts;
        state = state.copyWith(
          failedAttempts: updatedAttempts,
          lockedUntil: updatedLockouts,
        );
        final secs = dbLockedUntil.difference(now).inSeconds + 1;
        throw ProfileException(
          'Demasiados intentos fallidos. Espera $secs s para volver a intentar.',
        );
      }

      if (state.isLockedOut(profileId, now: now)) {
        final secs = state.remainingLockout(profileId, now: now).inSeconds + 1;
        throw ProfileException(
          'Demasiados intentos fallidos. Espera $secs s para volver a intentar.',
        );
      }

      try {
        final targetIterations = CryptoService.kdfIterations;
        final ProfileSession session;
        if (profile.pinKdfIterations < targetIterations) {
          session = await _unlockAndUpgradePinKdf(
            profile: profile,
            pin: pin,
            targetIterations: targetIterations,
          );
        } else {
          session = await ProfileSession.unlockWithPin(
            profileId: profile.id,
            pin: pin,
            salt: profile.salt,
            pinHash: profile.pinHash,
            encryptedMasterKeyWithPin: profile.encryptedMasterKeyWithPin,
          );
        }
        await _activateSession(session);
      } on InvalidPinException catch (e) {
        await _registerFailedAttempt(
          profileId,
          currentAttempts: profile.failedAttempts,
          cause: e,
        );
      }
    });
  }

  Future<ProfileSession> _unlockAndUpgradePinKdf({
    required Profile profile,
    required String pin,
    required int targetIterations,
  }) async {
    final c = CryptoService.instance;
    final oldKek = await c.deriveKek(
      pin,
      profile.salt,
      iterations: profile.pinKdfIterations,
    );
    Uint8List? masterKeyBytes;
    SecretKeyData? newKek;
    try {
      final candidate = await c.computePinVerifier(oldKek);
      if (!c.constantTimeEquals(candidate, profile.pinHash)) {
        throw InvalidPinException();
      }
      masterKeyBytes = await c.unwrapMasterKey(
        oldKek,
        profile.encryptedMasterKeyWithPin,
      );
      final newSalt = c.generateSalt();
      newKek = await c.deriveKek(pin, newSalt, iterations: targetIterations);
      final newPinHash = await c.computePinVerifier(newKek);
      final newWrapped = await c.wrapMasterKey(newKek, masterKeyBytes);

      await _db.updateProfilePin(
        profileId: profile.id,
        salt: newSalt,
        pinHash: newPinHash,
        encryptedMasterKeyWithPin: newWrapped,
        pinKdfIterations: targetIterations,
      );

      return ProfileSession.unlockWithMasterKey(
        profileId: profile.id,
        masterKeyBytes: masterKeyBytes,
      );
    } on SecretBoxAuthenticationError {
      throw InvalidPinException();
    } on CryptoException {
      throw InvalidPinException();
    } finally {
      oldKek.destroy();
      newKek?.destroy();
      masterKeyBytes?.fillRange(0, masterKeyBytes.length, 0);
    }
  }

  Future<Never> _registerFailedAttempt(
    int profileId, {
    required int currentAttempts,
    Object? cause,
  }) async {
    final nextAttempts = currentAttempts + 1;
    final updatedAttempts = Map<int, int>.from(state.failedAttempts);
    final updatedLockouts = Map<int, DateTime>.from(state.lockedUntil);

    if (nextAttempts >= maxFailedAttempts) {
      final until = DateTime.now().add(lockoutDuration);
      await _db.updateProfileLockout(
        profileId: profileId,
        failedAttempts: nextAttempts,
        lockedUntil: until,
      );
      updatedAttempts[profileId] = nextAttempts;
      updatedLockouts[profileId] = until;
      state = state.copyWith(
        failedAttempts: updatedAttempts,
        lockedUntil: updatedLockouts,
      );
      throw ProfileException(
        'PIN incorrecto. Perfil bloqueado por ${lockoutDuration.inSeconds} segundos.',
        cause: cause,
      );
    }

    await _db.updateProfileLockout(
      profileId: profileId,
      failedAttempts: nextAttempts,
      lockedUntil: null,
    );
    updatedAttempts[profileId] = nextAttempts;
    updatedLockouts.remove(profileId);
    state = state.copyWith(
      failedAttempts: updatedAttempts,
      lockedUntil: updatedLockouts,
    );
    final remaining = maxFailedAttempts - nextAttempts;
    throw ProfileException(
      'PIN incorrecto. Te quedan $remaining ${remaining == 1 ? 'intento' : 'intentos'}.',
      cause: cause,
    );
  }

  Future<void> unlockWithRecovery({
    required int profileId,
    required String recoveryCode,
  }) {
    if (recoveryCode.trim().isEmpty) {
      throw const ProfileException('Ingresa tu código de recuperación.');
    }

    return _runBusy(() async {
      final profile = await _db.getProfileById(profileId);
      if (profile == null) {
        throw const ProfileException('El perfil seleccionado ya no existe.');
      }

      try {
        final session = await ProfileSession.unlockWithRecovery(
          profileId: profile.id,
          recoveryCode: recoveryCode,
          recoverySalt: profile.recoverySalt,
          recoveryCodeHash: profile.recoveryCodeHash,
          encryptedMasterKeyWithRecovery:
              profile.encryptedMasterKeyWithRecovery,
        );
        await _activateSession(session);
      } on InvalidRecoveryCodeException catch (e) {
        throw ProfileException(
          'El código de recuperación no es válido.',
          cause: e,
        );
      } on CryptoException catch (e) {
        throw ProfileException(
          'El código de recuperación tiene un formato inválido.',
          cause: e,
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // DESBLOQUEO BIOMÉTRICO (fase 8a)
  // ---------------------------------------------------------------------------

  /// Indica si el dispositivo soporta biometría con algún método enrolado.
  Future<bool> isBiometricAvailable() => _biometrics.isAvailable();

  /// Indica si el perfil tiene una master key guardada para biometría.
  Future<bool> hasBiometricEnabled(int profileId) =>
      _biometrics.hasStoredKey(profileId);

  /// Activa el desbloqueo biométrico para el perfil activo: confirma identidad
  /// con el prompt del OS y guarda la master key en almacenamiento seguro.
  Future<void> enableBiometric() {
    return _runBusy(() async {
      final session = _requireSession();
      final profileId = state.unlockedProfileId!;
      final bio = _biometrics;
      if (!await bio.isAvailable()) {
        throw const ProfileException(
          'La biometría no está disponible en este dispositivo.',
        );
      }
      final ok = await bio.authenticate(
        reason: 'Confirma tu identidad para activar el desbloqueo biométrico',
      );
      if (!ok) {
        throw const ProfileException(
          'No se pudo confirmar tu identidad con biometría.',
        );
      }
      final masterKeyBytes = await session.exportMasterKeyBytes();
      try {
        await bio.storeMasterKey(profileId, masterKeyBytes);
      } catch (e) {
        throw ProfileException(
          'No se pudo guardar la clave de desbloqueo biométrico.',
          cause: e,
        );
      } finally {
        masterKeyBytes.fillRange(0, masterKeyBytes.length, 0);
      }
    });
  }

  /// Desactiva el desbloqueo biométrico y elimina la master key guardada.
  Future<void> disableBiometric({int? profileId}) {
    return _runBusy(() async {
      final targetId = profileId ?? state.unlockedProfileId;
      if (targetId == null) {
        throw const ProfileException(
          'Debes desbloquear un perfil para realizar esta acción.',
        );
      }
      await _biometrics.deleteMasterKey(targetId);
    });
  }

  /// Desbloquea un perfil usando biometría + la master key guardada.
  ///
  /// Decisión de diseño (QA-2 B8): bypassa PIN lockout (biometría es un factor
  /// independiente del PIN), pero valida que `profile.isActive == true`.
  Future<void> unlockWithBiometric({required int profileId}) {
    return _runBusy(() async {
      final bio = _biometrics;
      final profile = await _db.getProfileById(profileId);
      if (profile == null) {
        throw const ProfileException('El perfil seleccionado ya no existe.');
      }
      if (!await bio.hasStoredKey(profileId)) {
        throw const ProfileException(
          'El desbloqueo biométrico no está activado para este perfil.',
        );
      }
      if (!await bio.isAvailable()) {
        throw const ProfileException(
          'La biometría no está disponible en este dispositivo.',
        );
      }
      if (!profile.isActive) {
        throw const ProfileException('Este perfil no está activo.');
      }
      final ok = await bio.authenticate(
        reason: 'Desbloquea tu perfil para acceder a tus finanzas',
      );
      if (!ok) {
        throw const ProfileException('No se pudo autenticar con biometría.');
      }
      final bytes = await bio.retrieveMasterKey(profileId);
      if (bytes == null || bytes.isEmpty) {
        throw const ProfileException(
          'No hay una clave biométrica guardada para este perfil.',
        );
      }
      try {
        final session = ProfileSession.unlockWithMasterKey(
          profileId: profileId,
          masterKeyBytes: bytes,
        );
        await _activateSession(session);
      } on ProfileException {
        rethrow;
      } catch (e) {
        throw ProfileException(
          'No se pudo desbloquear el perfil con biometría.',
          cause: e,
        );
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
    });
  }

  Future<void> _activateSession(ProfileSession nextSession) async {
    final profileId = nextSession.profileId;
    if (profileId == null) {
      nextSession.dispose();
      throw const ProfileException('No se pudo asociar la sesión al perfil.');
    }

    await _db.markProfileActiveAndUsed(profileId);
    await _db.updateProfileLockout(
      profileId: profileId,
      failedAttempts: 0,
      lockedUntil: null,
    );
    // Backfill idempotente de `categories.system_key` (v15): se ejecuta al
    // activar cualquier sesión para cubrir tanto bases migradas sin sesión en
    // memoria como filas legadas creadas por versiones anteriores.
    try {
      await _db.backfillSystemKeys(nextSession);
    } catch (_) {
      // Un dato corrupto no debe impedir desbloquear el perfil.
    }
    final list = await _db.getAllProfiles();
    if (_disposed) {
      nextSession.dispose();
      return;
    }

    final previous = state.session;
    if (previous != null && !identical(previous, nextSession)) {
      previous.dispose();
    }
    _pendingSession?.dispose();
    _pendingSession = null;

    final updatedAttempts = Map<int, int>.from(state.failedAttempts)
      ..remove(profileId);
    final updatedLockouts = Map<int, DateTime>.from(state.lockedUntil)
      ..remove(profileId);

    state = state.copyWith(
      profiles: list,
      session: nextSession,
      unlockedProfileId: profileId,
      failedAttempts: updatedAttempts,
      lockedUntil: updatedLockouts,
    );
  }

  /// Actualiza los datos comerciales (nombre comercial y RIF/NIT) del perfil
  /// activo y refresca la lista de perfiles.
  Future<void> updateBusinessInfo({
    required String? businessName,
    required String? taxId,
  }) {
    return _runBusy(() async {
      final profileId = state.unlockedProfileId;
      if (profileId == null || !state.hasSession) {
        throw const ProfileException(
          'Debes desbloquear un perfil para realizar esta acción.',
        );
      }
      final cleanName = businessName?.trim();
      final cleanTaxId = taxId?.trim();
      await _db.updateProfileBusinessInfo(
        profileId: profileId,
        businessName: (cleanName == null || cleanName.isEmpty)
            ? null
            : cleanName,
        taxId: (cleanTaxId == null || cleanTaxId.isEmpty) ? null : cleanTaxId,
      );
      await refreshProfiles();
    });
  }

  /// Bloquea de forma idempotente la sesión activa y limpia las claves en RAM.
  void lock() {
    if (!state.hasSession && _pendingSession == null) return;

    final activeProfileId = state.unlockedProfileId;
    _pendingSession?.dispose();
    _pendingSession = null;
    state.session?.dispose();

    state = state.copyWith(clearSession: true, clearUnlockedProfileId: true);

    // QA-2 B8: no limpiar `isActive` al bloquear para que `isActive` represente
    // "perfil activo / último usado" y no bloquee el desbloqueo biométrico.
    unawaited(_safeCancelAllReminders(activeProfileId));
  }

  Future<void> _safeCancelAllReminders(int? profileId) async {
    try {
      await ref
          .read(notificationServiceProvider)
          .cancelAllReminders(profileId: profileId);
    } catch (_) {
      // Evita errores si la app/contenedor se está cerrando o en pruebas sin
      // servicio de notificaciones inicializado.
    }
  }

  ProfileSession _requireSession() {
    final session = state.session;
    if (session == null ||
        session.isDisposed ||
        state.unlockedProfileId == null) {
      throw const ProfileException(
        'Debes desbloquear un perfil para realizar esta acción.',
      );
    }
    return session;
  }

  Future<void> setNewPinAfterRecovery({required String newPin}) {
    _validatePin(newPin);

    return _runBusy(() async {
      final session = _requireSession();
      final profileId = state.unlockedProfileId!;
      final c = CryptoService.instance;

      final masterKeyBytes = await session.exportMasterKeyBytes();
      final pinSalt = c.generateSalt();
      final pinKek = await c.deriveKek(newPin, pinSalt);
      try {
        final pinHash = await c.computePinVerifier(pinKek);
        final wrappedPin = await c.wrapMasterKey(pinKek, masterKeyBytes);
        await _db.updateProfilePin(
          profileId: profileId,
          salt: pinSalt,
          pinHash: pinHash,
          encryptedMasterKeyWithPin: wrappedPin,
          pinKdfIterations: CryptoService.kdfIterations,
        );
        await refreshProfiles();
      } finally {
        pinKek.destroy();
        masterKeyBytes.fillRange(0, masterKeyBytes.length, 0);
      }
    });
  }

  Future<String> viewRecoveryCode() async {
    final session = _requireSession();
    final profileId = state.unlockedProfileId!;
    final profile = await _db.getProfileById(profileId);
    final encrypted = profile?.encryptedRecoveryCode;
    if (encrypted == null) {
      throw const ProfileException(
        'Este perfil no tiene un código de recuperación almacenado.',
      );
    }
    try {
      return await session.decryptString(encrypted);
    } catch (e) {
      throw ProfileException(
        'No se pudo descifrar el código de recuperación.',
        cause: e,
      );
    }
  }

  Future<String> regenerateRecoveryCode({required String currentPin}) {
    _validateUnlockPin(currentPin);

    return _runBusy(() async {
      final session = _requireSession();
      final profileId = state.unlockedProfileId!;
      final profile = await _db.getProfileById(profileId);
      if (profile == null) {
        throw const ProfileException('El perfil ya no existe.');
      }

      final c = CryptoService.instance;
      final currentKek = await c.deriveKek(
        currentPin,
        profile.salt,
        iterations: profile.pinKdfIterations,
      );
      try {
        final candidate = await c.computePinVerifier(currentKek);
        if (!c.constantTimeEquals(candidate, profile.pinHash)) {
          throw const ProfileException('El PIN actual es incorrecto.');
        }
      } finally {
        currentKek.destroy();
      }

      final masterKeyBytes = await session.exportMasterKeyBytes();
      final newCode = c.generateRecoveryCode();
      final recoveryBytes = c.recoveryCodeToBytes(newCode);
      final recoverySalt = c.generateSalt();
      final recoveryKek = await c.deriveRecoveryKek(
        recoveryBytes,
        recoverySalt,
      );

      try {
        final recoveryHash = await c.computeRecoveryVerifier(recoveryKek);
        final wrappedRecovery = await c.wrapMasterKey(
          recoveryKek,
          masterKeyBytes,
        );
        final encryptedRecovery = await session.encryptString(newCode);

        await _db.updateProfileRecovery(
          profileId: profileId,
          recoverySalt: recoverySalt,
          recoveryCodeHash: recoveryHash,
          encryptedMasterKeyWithRecovery: wrappedRecovery,
          encryptedRecoveryCode: encryptedRecovery,
        );
        await refreshProfiles();
        return newCode;
      } finally {
        recoveryKek.destroy();
        recoveryBytes.fillRange(0, recoveryBytes.length, 0);
        masterKeyBytes.fillRange(0, masterKeyBytes.length, 0);
      }
    });
  }

  Future<void> deleteProfile(int profileId) {
    return _runBusy(() async {
      final wasActive = state.unlockedProfileId == profileId;
      await _db.deleteProfileById(profileId);
      await _biometrics.deleteMasterKey(profileId);

      if (wasActive) {
        _pendingSession?.dispose();
        _pendingSession = null;
        state.session?.dispose();
      }

      final updatedAttempts = Map<int, int>.from(state.failedAttempts)
        ..remove(profileId);
      final updatedLockouts = Map<int, DateTime>.from(state.lockedUntil)
        ..remove(profileId);

      final list = await _db.getAllProfiles();
      if (_disposed) return;

      state = state.copyWith(
        profiles: list,
        clearSession: wasActive,
        clearUnlockedProfileId: wasActive,
        failedAttempts: updatedAttempts,
        lockedUntil: updatedLockouts,
      );
    });
  }

  Future<void> resetApp() {
    return _runBusy(() async {
      _pendingSession?.dispose();
      _pendingSession = null;
      state.session?.dispose();

      await _db.deleteAllProfiles();
      await _biometrics.clearAll();
      if (_disposed) return;

      state = const ProfileControllerState();
    });
  }
}
