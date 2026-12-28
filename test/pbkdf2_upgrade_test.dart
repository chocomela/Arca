import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/encryption/profile_session.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('perfil legacy 4 dígitos (120k) se migra a 600k al unlock', () async {
    CryptoService.resetKdfIterations();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    // Simular un perfil legacy creado con 4 dígitos y 120k iteraciones.
    final c = CryptoService.instance;
    final masterKeyBytes = c.generateMasterKey();
    final oldSalt = c.generateSalt();
    final oldKek = await c.deriveKek(
      '1234',
      oldSalt,
      iterations: CryptoService.kdfIterationsLegacy,
    );
    final oldPinHash = await c.computePinVerifier(oldKek);
    final oldWrapped = await c.wrapMasterKey(oldKek, masterKeyBytes);
    oldKek.destroy();

    final recoveryCode = c.generateRecoveryCode();
    final recoveryBytes = c.recoveryCodeToBytes(recoveryCode);
    final recoverySalt = c.generateSalt();
    final recoveryKek = await c.deriveRecoveryKek(recoveryBytes, recoverySalt);
    final recoveryHash = await c.computeRecoveryVerifier(recoveryKek);
    final wrappedRecovery = await c.wrapMasterKey(recoveryKek, masterKeyBytes);
    recoveryKek.destroy();
    recoveryBytes.fillRange(0, recoveryBytes.length, 0);

    final profileId = await db.insertProfile(
      ProfilesCompanion.insert(
        name: 'Legacy',
        salt: oldSalt,
        pinHash: oldPinHash,
        encryptedMasterKeyWithPin: oldWrapped,
        recoverySalt: recoverySalt,
        recoveryCodeHash: recoveryHash,
        encryptedMasterKeyWithRecovery: wrappedRecovery,
        pinKdfIterations: const Value(CryptoService.kdfIterationsLegacy),
      ),
    );

    final before = await db.getProfileById(profileId);
    expect(before!.pinKdfIterations, CryptoService.kdfIterationsLegacy);

    final ctrl = container.read(profileControllerProvider.notifier);
    await ctrl.unlockWithPin(profileId: profileId, pin: '1234');

    final after = await db.getProfileById(profileId);
    expect(after, isNotNull);
    expect(after!.pinKdfIterations, CryptoService.kdfIterationsCurrent);
    expect(after.salt, isNot(equals(oldSalt)));

    // Confirmar que la master key envuelta es la misma.
    final session = container.read(profileControllerProvider).session;
    expect(session, isNotNull);
    final unlockedBytes = await session!.exportMasterKeyBytes();
    expect(unlockedBytes, equals(masterKeyBytes));
    unlockedBytes.fillRange(0, unlockedBytes.length, 0);

    // También confirmar que se puede volver a desbloquear con el PIN de 4 dígitos
    // ahora usando 600k iteraciones.
    ctrl.lock();
    final secondSession = await ProfileSession.unlockWithPin(
      profileId: profileId,
      pin: '1234',
      salt: after.salt,
      pinHash: after.pinHash,
      encryptedMasterKeyWithPin: after.encryptedMasterKeyWithPin,
    );
    final secondBytes = await secondSession.exportMasterKeyBytes();
    expect(secondBytes, equals(masterKeyBytes));
    secondBytes.fillRange(0, secondBytes.length, 0);
    secondSession.dispose();
    masterKeyBytes.fillRange(0, masterKeyBytes.length, 0);
  });
}
