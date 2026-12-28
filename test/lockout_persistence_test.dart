import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  test('lockout persiste tras recrear el ProviderContainer (kill+reopen)',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final c1 = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final ctrl1 = c1.read(profileControllerProvider.notifier);
    final created = await ctrl1.createProfile(name: 'Victim', pin: '123456');

    for (var i = 0; i < ProfileController.maxFailedAttempts; i++) {
      await expectLater(
        ctrl1.unlockWithPin(profileId: created.profileId, pin: '000000'),
        throwsA(isA<ProfileException>()),
      );
    }
    expect(ctrl1.isLockedOut(created.profileId), isTrue);

    final persisted = await db.getProfileById(created.profileId);
    expect(persisted!.failedAttempts, ProfileController.maxFailedAttempts);
    expect(persisted.lockedUntil, isNotNull);

    // Simular kill + reopen creando un nuevo ProviderContainer sobre la misma DB.
    c1.dispose();

    final c2 = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(c2.dispose);
    final ctrl2 = c2.read(profileControllerProvider.notifier);
    await ctrl2.refreshProfiles();

    expect(ctrl2.isLockedOut(created.profileId), isTrue);

    // Incluso con el PIN correcto, debe seguir bloqueado.
    await expectLater(
      ctrl2.unlockWithPin(profileId: created.profileId, pin: '123456'),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'userMessage',
          contains('Demasiados intentos'),
        ),
      ),
    );
  });
}
