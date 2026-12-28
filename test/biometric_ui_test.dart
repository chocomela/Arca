import 'dart:typed_data';

import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/core/security/biometric_service.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:arca/main.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'test_locale.dart';

class _FakeBiometricService extends BiometricService {
  bool available = true;
  bool authenticateResult = true;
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
  Future<void> clearAll() async => stored.clear();

  @override
  Future<bool> authenticate({required String reason}) async =>
      authenticateResult;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  testWidgets(
    'UnlockDialog muestra "Usar biometría" y Settings permite activar/desactivar',
    (WidgetTester tester) async {
      useSpanishLocale(tester);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final fake = _FakeBiometricService();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await db.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            biometricServiceProvider.overrideWithValue(fake),
          ],
          child: const FinanzasApp(),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      final ctrl = container.read(profileControllerProvider.notifier);
      final created = await ctrl.createProfile(name: 'Bio', pin: '123456');
      await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
      await ctrl.enableBiometric();
      expect(fake.stored.containsKey(created.profileId), isTrue);
      ctrl.lock();
      await tester.pumpAndSettle();

      // Selector de perfil → dialog con botón de biometría.
      await tester.tap(find.text('Bio'));
      await tester.pumpAndSettle();
      expect(find.text('Usar biometría'), findsOneWidget);
      await tester.tap(find.text('Usar biometría'));
      await tester.pumpAndSettle();

      expect(find.text('Dinero restante'), findsOneWidget);

      // Settings muestra el switch activo y permite desactivarlo.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Desbloqueo biométrico'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Desbloqueo biométrico'), findsOneWidget);
      final switchTile = tester.widget<SwitchListTile>(
        find.ancestor(
          of: find.text('Desbloqueo biométrico'),
          matching: find.byType(SwitchListTile),
        ),
      );
      expect(switchTile.value, isTrue);

      await tester.tap(find.text('Desbloqueo biométrico'));
      await tester.pumpAndSettle();
      expect(fake.stored, isEmpty);
      expect(find.text('Desbloqueo biométrico desactivado.'), findsOneWidget);
    },
  );
}
