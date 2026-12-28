import 'dart:typed_data';

import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/encryption/profile_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final c = CryptoService.instance;

  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  test('iteraciones KDF por defecto son 600000 (legacy 120000)', () {
    expect(CryptoService.kdfIterationsLegacy, 120000);
    expect(CryptoService.kdfIterationsCurrent, 600000);
    expect(CryptoService.defaultKdfIterations, 600000);
  });

  test('AES-GCM roundtrip string y JSON', () async {
    final key = SecretKey(c.generateMasterKey());
    final blob = await c.encryptString(key, 'Hola 🌮');
    expect(await c.decryptString(key, blob), 'Hola 🌮');

    final jsonBlob = await c.encryptJson(key, {'monto': 1250, 'moneda': 'USD'});
    expect(
      await c.decryptJson(key, jsonBlob),
      equals({'monto': 1250, 'moneda': 'USD'}),
    );
  });

  test('AES-GCM detecta manipulación y blobs inválidos', () async {
    final key = SecretKey(c.generateMasterKey());
    final blob = await c.encryptString(key, 'texto');
    final tampered = Uint8List.fromList(blob);
    tampered[tampered.length - 1] ^= 0xFF;

    expect(
      () => c.decryptString(key, tampered),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
    expect(
      () => c.decryptString(key, Uint8List.fromList([1, 2, 3])),
      throwsA(isA<CryptoException>()),
    );

    final wrongVersion = Uint8List.fromList(blob)..[0] = 99;
    expect(
      () => c.decryptString(key, wrongVersion),
      throwsA(isA<CryptoException>()),
    );
  });

  test('base32 Crockford roundtrip con minúsculas y confusables O/I/L', () {
    final src = c.generateRecoveryCode();
    final bytes1 = c.recoveryCodeToBytes(src);
    expect(bytes1.length, 20);

    final messy = src
        .toLowerCase()
        .replaceAll('-', ' ')
        .replaceAll('0', 'o')
        .replaceAll('1', 'l');
    final messyI = src.replaceAll('1', 'I');

    expect(c.recoveryCodeToBytes(messy), equals(bytes1));
    expect(c.recoveryCodeToBytes(messyI), equals(bytes1));
  });

  test(
    'código de recuperación inválido o incompleto lanza CryptoException',
    () {
      expect(
        () => c.recoveryCodeToBytes('UUUU-UUUU-UUUU-UUUU-UUUU-UUUU-UUUU-UUUU'),
        throwsA(isA<CryptoException>()),
      );
      expect(
        () => c.recoveryCodeToBytes('1234'),
        throwsA(isA<CryptoException>()),
      );
    },
  );

  test('crear perfil, asignar ID y desbloquear con PIN', () async {
    final r = await ProfileSession.create(pin: '1234');
    expect(r.session.profileId, isNull);

    final bound = r.session.withProfileId(1);
    expect(bound.profileId, 1);

    final unlocked = await ProfileSession.unlockWithPin(
      profileId: 1,
      pin: '1234',
      salt: r.material.salt,
      pinHash: r.material.pinHash,
      encryptedMasterKeyWithPin: r.material.encryptedMasterKeyWithPin,
    );

    final enc = await unlocked.encryptString('BAC');
    expect(await unlocked.decryptString(enc), 'BAC');
    expect(await unlocked.exportMasterKeyBytes(), hasLength(32));

    unlocked.dispose();
    expect(unlocked.isDisposed, isTrue);
    expect(() => unlocked.encryptString('x'), throwsStateError);
  });

  test('PIN incorrecto lanza InvalidPinException', () async {
    final r = await ProfileSession.create(pin: '1234');
    expect(
      () => ProfileSession.unlockWithPin(
        profileId: 1,
        pin: '0000',
        salt: r.material.salt,
        pinHash: r.material.pinHash,
        encryptedMasterKeyWithPin: r.material.encryptedMasterKeyWithPin,
      ),
      throwsA(isA<InvalidPinException>()),
    );
  });

  test(
    'desbloquear con código de recuperación da la MISMA master key',
    () async {
      final r = await ProfileSession.create(pin: '1234');

      final viaPin = await ProfileSession.unlockWithPin(
        profileId: 1,
        pin: '1234',
        salt: r.material.salt,
        pinHash: r.material.pinHash,
        encryptedMasterKeyWithPin: r.material.encryptedMasterKeyWithPin,
      );
      final viaRecovery = await ProfileSession.unlockWithRecovery(
        profileId: 1,
        recoveryCode: r.material.recoveryCode,
        recoverySalt: r.material.recoverySalt,
        recoveryCodeHash: r.material.recoveryCodeHash,
        encryptedMasterKeyWithRecovery:
            r.material.encryptedMasterKeyWithRecovery,
      );

      final enc = await viaRecovery.encryptString('secreto');
      expect(await viaPin.decryptString(enc), 'secreto');
    },
  );

  test('código de recuperación erróneo o malformado lanza InvalidRecoveryCodeException', () async {
    final r = await ProfileSession.create(pin: '1234');
    await expectLater(
      ProfileSession.unlockWithRecovery(
        profileId: 1,
        recoveryCode: 'AAAA-BBBB-CCCC-DDDD-EEEE-FFFF-GGGG-HHHH',
        recoverySalt: r.material.recoverySalt,
        recoveryCodeHash: r.material.recoveryCodeHash,
        encryptedMasterKeyWithRecovery:
            r.material.encryptedMasterKeyWithRecovery,
      ),
      throwsA(isA<InvalidRecoveryCodeException>()),
    );
    await expectLater(
      ProfileSession.unlockWithRecovery(
        profileId: 1,
        recoveryCode: 'INVALIDO-CON-U-!',
        recoverySalt: r.material.recoverySalt,
        recoveryCodeHash: r.material.recoveryCodeHash,
        encryptedMasterKeyWithRecovery:
            r.material.encryptedMasterKeyWithRecovery,
      ),
      throwsA(isA<InvalidRecoveryCodeException>()),
    );
  });
}
