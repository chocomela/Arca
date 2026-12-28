import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  ProfileController ctrl() =>
      container.read(profileControllerProvider.notifier);

  test('crear perfil + unlock con PIN', () async {
    final r = await ctrl().createProfile(name: 'Personal', pin: '123456');
    expect(r.profileId, greaterThan(0));
    expect(r.recoveryCode.split('-').length, 8);

    await ctrl().unlockWithPin(profileId: r.profileId, pin: '123456');
    expect(container.read(profileControllerProvider).hasSession, isTrue);
    expect(
      container.read(profileControllerProvider).activeProfile?.name,
      'Personal',
    );
  });

  test('PIN incorrecto no bloquea hasta llegar a 5', () async {
    final r = await ctrl().createProfile(name: 'X', pin: '123456');
    for (var i = 0; i < 4; i++) {
      await expectLater(
        ctrl().unlockWithPin(profileId: r.profileId, pin: '000000'),
        throwsA(isA<ProfileException>()),
      );
      expect(ctrl().isLockedOut(r.profileId), isFalse);
    }
    await expectLater(
      ctrl().unlockWithPin(profileId: r.profileId, pin: '000000'),
      throwsA(isA<ProfileException>()),
    );
    expect(ctrl().isLockedOut(r.profileId), isTrue);
  });

  test('unlock con recovery funciona y permite nuevo PIN', () async {
    final r = await ctrl().createProfile(name: 'X', pin: '123456');
    await ctrl().unlockWithRecovery(
      profileId: r.profileId,
      recoveryCode: r.recoveryCode,
    );
    expect(container.read(profileControllerProvider).hasSession, isTrue);

    await ctrl().setNewPinAfterRecovery(newPin: '567890');
    ctrl().lock();
    expect(container.read(profileControllerProvider).hasSession, isFalse);

    await expectLater(
      ctrl().unlockWithPin(profileId: r.profileId, pin: '123456'),
      throwsA(isA<ProfileException>()),
    );
    await ctrl().unlockWithPin(profileId: r.profileId, pin: '567890');
    expect(container.read(profileControllerProvider).hasSession, isTrue);
  });

  test('límite de 5 perfiles', () async {
    for (var i = 0; i < 5; i++) {
      await ctrl().createProfile(name: 'P$i', pin: '123456');
    }
    await expectLater(
      ctrl().createProfile(name: 'P5', pin: '123456'),
      throwsA(isA<ProfileException>()),
    );
  });

  test('viewRecoveryCode devuelve el mismo código que se creó', () async {
    final r = await ctrl().createProfile(name: 'X', pin: '123456');
    await ctrl().unlockWithPin(profileId: r.profileId, pin: '123456');
    expect(await ctrl().viewRecoveryCode(), r.recoveryCode);
  });

  test('regenerate invalida el código anterior', () async {
    final r = await ctrl().createProfile(name: 'X', pin: '123456');
    await ctrl().unlockWithPin(profileId: r.profileId, pin: '123456');
    final newCode = await ctrl().regenerateRecoveryCode(currentPin: '123456');
    expect(newCode, isNot(r.recoveryCode));
    ctrl().lock();

    await expectLater(
      ctrl().unlockWithRecovery(
        profileId: r.profileId,
        recoveryCode: r.recoveryCode,
      ),
      throwsA(isA<ProfileException>()),
    );
    await ctrl().unlockWithRecovery(
      profileId: r.profileId,
      recoveryCode: newCode,
    );
    expect(container.read(profileControllerProvider).hasSession, isTrue);
  });

  test('deleteProfile limpia la sesión si era el activo', () async {
    final r = await ctrl().createProfile(name: 'X', pin: '123456');
    await ctrl().unlockWithPin(profileId: r.profileId, pin: '123456');
    await ctrl().deleteProfile(r.profileId);
    expect(container.read(profileControllerProvider).hasSession, isFalse);
    expect(container.read(profileControllerProvider).profiles, isEmpty);
  });

  test('resetApp elimina todos los perfiles y cierra sesión', () async {
    final r = await ctrl().createProfile(name: 'X', pin: '123456');
    await ctrl().unlockWithPin(profileId: r.profileId, pin: '123456');
    await ctrl().resetApp();
    expect(container.read(profileControllerProvider).hasSession, isFalse);
    expect(container.read(profileControllerProvider).profiles, isEmpty);
  });
}
