import 'dart:typed_data';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/security/biometric_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeBiometricService extends BiometricService {
  bool available = true;
  bool authenticateResult = true;
  int authenticateCalls = 0;
  String? lastReason;
  bool clearAllCalled = false;
  final Map<int, Uint8List> stored = {};

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> hasStoredKey(int profileId) async =>
      stored.containsKey(profileId);

  @override
  Future<void> storeMasterKey(int profileId, Uint8List bytes) async {
    stored[profileId] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> retrieveMasterKey(int profileId) async {
    final value = stored[profileId];
    return value == null ? null : Uint8List.fromList(value);
  }

  @override
  Future<void> deleteMasterKey(int profileId) async {
    stored.remove(profileId);
  }

  @override
  Future<void> clearAll() async {
    clearAllCalled = true;
    stored.clear();
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    authenticateCalls++;
    lastReason = reason;
    return authenticateResult;
  }
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FakeBiometricService fake;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    fake = FakeBiometricService();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        biometricServiceProvider.overrideWithValue(fake),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  ProfileController ctrl() =>
      container.read(profileControllerProvider.notifier);

  test('enableBiometric guarda master key y unlockWithBiometric desbloquea con la misma clave', () async {
    final created = await ctrl().createProfile(
      name: 'Biometric',
      pin: '123456',
      profileType: 'business',
    );
    final profileId = created.profileId;
    await ctrl().unlockWithPin(profileId: profileId, pin: '123456');

    final session = container.read(profileControllerProvider).session!;
    final expectedKey = await session.exportMasterKeyBytes();

    await ctrl().enableBiometric();
    expect(fake.authenticateCalls, 1);
    expect(fake.lastReason, isNotNull);
    expect(await ctrl().hasBiometricEnabled(profileId), isTrue);
    expect(fake.stored[profileId], equals(expectedKey));

    // Bloquear limpia la sesión en RAM pero conserva la clave guardada.
    ctrl().lock();
    expect(container.read(profileControllerProvider).hasSession, isFalse);
    expect(await ctrl().hasBiometricEnabled(profileId), isTrue);

    await ctrl().unlockWithBiometric(profileId: profileId);
    final state = container.read(profileControllerProvider);
    expect(state.hasSession, isTrue);
    expect(state.unlockedProfileId, profileId);
    expect(fake.authenticateCalls, 2);

    // La sesión recuperada puede descifrar los datos del perfil.
    final repo = FinancesRepository(db: db, session: state.session!);
    final incomes = await repo.listCategories(direction: 'income');
    expect(incomes.map((c) => c.name), contains('Ventas'));
    final encrypted = await state.session!.encryptString('secreto');
    expect(await state.session!.decryptString(encrypted), 'secreto');
  });

  test('unlockWithBiometric falla si no está activado, no disponible o el prompt se cancela', () async {
    final created = await ctrl().createProfile(name: 'Biometric', pin: '123456');
    final profileId = created.profileId;
    await ctrl().unlockWithPin(profileId: profileId, pin: '123456');
    ctrl().lock();

    await expectLater(
      ctrl().unlockWithBiometric(profileId: profileId),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'message',
          'El desbloqueo biométrico no está activado para este perfil.',
        ),
      ),
    );
    expect(fake.authenticateCalls, 0);

    // Activar y luego simular cancelación del prompt.
    await ctrl().unlockWithPin(profileId: profileId, pin: '123456');
    await ctrl().enableBiometric();
    ctrl().lock();

    fake.authenticateResult = false;
    await expectLater(
      ctrl().unlockWithBiometric(profileId: profileId),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'message',
          'No se pudo autenticar con biometría.',
        ),
      ),
    );
    expect(container.read(profileControllerProvider).hasSession, isFalse);

    fake.authenticateResult = true;
    fake.available = false;
    await expectLater(
      ctrl().unlockWithBiometric(profileId: profileId),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'message',
          'La biometría no está disponible en este dispositivo.',
        ),
      ),
    );
  });

  test('enableBiometric valida disponibilidad y autenticación', () async {
    final created = await ctrl().createProfile(name: 'Biometric', pin: '123456');
    final profileId = created.profileId;
    await ctrl().unlockWithPin(profileId: profileId, pin: '123456');

    fake.available = false;
    await expectLater(
      ctrl().enableBiometric(),
      throwsA(isA<ProfileException>()),
    );
    expect(fake.stored, isEmpty);

    fake.available = true;
    fake.authenticateResult = false;
    await expectLater(
      ctrl().enableBiometric(),
      throwsA(isA<ProfileException>()),
    );
    expect(fake.stored, isEmpty);
    expect(await ctrl().hasBiometricEnabled(profileId), isFalse);
  });

  test(
    'disableBiometric, deleteProfile y resetApp eliminan claves guardadas',
    () async {
      final created = await ctrl().createProfile(
        name: 'Biometric',
        pin: '123456',
      );
      final profileId = created.profileId;
      await ctrl().unlockWithPin(profileId: profileId, pin: '123456');
      await ctrl().enableBiometric();
      expect(fake.stored.containsKey(profileId), isTrue);

      await ctrl().disableBiometric();
      expect(fake.stored, isEmpty);

      await ctrl().enableBiometric();
      expect(fake.stored.containsKey(profileId), isTrue);
      await ctrl().deleteProfile(profileId);
      expect(fake.stored, isEmpty);

      final second = await ctrl().createProfile(name: 'Otro', pin: '123456');
      await ctrl().unlockWithPin(profileId: second.profileId, pin: '123456');
      await ctrl().enableBiometric();
      expect(fake.stored, isNotEmpty);

      await ctrl().resetApp();
      expect(fake.clearAllCalled, isTrue);
      expect(fake.stored, isEmpty);
    },
  );

  test('biometric bypasses PIN lockout (documented design)', () async {
    final created = await ctrl().createProfile(name: 'LockoutBio', pin: '123456');
    final profileId = created.profileId;
    await ctrl().unlockWithPin(profileId: profileId, pin: '123456');
    await ctrl().enableBiometric();
    ctrl().lock();

    // Provoca lockout de PIN con maxFailedAttempts intentos fallidos.
    for (var i = 0; i < ProfileController.maxFailedAttempts; i++) {
      await expectLater(
        ctrl().unlockWithPin(profileId: profileId, pin: '999999'),
        throwsA(isA<ProfileException>()),
      );
    }
    expect(ctrl().isLockedOut(profileId), isTrue);

    // Biometría es un factor independiente y omite el lockout por diseño (B8).
    await ctrl().unlockWithBiometric(profileId: profileId);
    final state = container.read(profileControllerProvider);
    expect(state.hasSession, isTrue);
    expect(state.unlockedProfileId, profileId);
    expect(ctrl().isLockedOut(profileId), isFalse);
  });
}
