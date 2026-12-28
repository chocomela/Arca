import 'package:arca/core/database/app_database.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:arca/main.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
    await initializeDateFormatting('en_US', null);
  });

  testWidgets('lifecycle: paused -> resumed mantiene sesión; detached bloquea', (
    tester,
  ) async {
    late AppDatabase db;
    late ProviderContainer container;
    await tester.runAsync(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      final ctrl = container.read(profileControllerProvider.notifier);
      final created = await ctrl.createProfile(name: 'Test', pin: '123456');
      await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    });
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    expect(container.read(profileControllerProvider).hasSession, isTrue);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FinanzasApp(),
      ),
    );
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(container.read(profileControllerProvider).hasSession, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    await tester.pump();

    expect(container.read(profileControllerProvider).hasSession, isFalse);
  });
}
