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

  test('validatePinFormat rechaza 4 dígitos y acepta 6 dígitos', () {
    expect(ProfileController.validatePinFormat('1234'), isFalse);
    expect(ProfileController.validatePinFormat('12345'), isFalse);
    expect(ProfileController.validatePinFormat('1234567'), isFalse);
    expect(ProfileController.validatePinFormat('abcdef'), isFalse);
    expect(ProfileController.validatePinFormat('123456'), isTrue);
  });

  test('validateUnlockPinFormat acepta legacy 4 dígitos y 6 dígitos', () {
    expect(ProfileController.validateUnlockPinFormat('1234'), isTrue);
    expect(ProfileController.validateUnlockPinFormat('123456'), isTrue);
    expect(ProfileController.validateUnlockPinFormat('12345'), isFalse);
  });

  test('createProfile rechaza PIN de 4 dígitos', () async {
    await expectLater(
      () => ctrl().createProfile(name: 'LegacyTest', pin: '1234'),
      throwsA(
        isA<ProfileException>().having(
          (e) => e.userMessage,
          'userMessage',
          contains('6 dígitos'),
        ),
      ),
    );
  });

  test('createProfile acepta PIN de 6 dígitos', () async {
    final created = await ctrl().createProfile(name: 'NewUser', pin: '123456');
    expect(created.profileId, greaterThan(0));
    await ctrl().unlockWithPin(profileId: created.profileId, pin: '123456');
    expect(container.read(profileControllerProvider).hasSession, isTrue);
  });
}
