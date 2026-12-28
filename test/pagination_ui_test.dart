import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
import 'package:arca/features/finances/state/products_controller.dart';
import 'package:arca/features/finances/ui/screens/products_screen.dart';
import 'package:arca/features/profiles/profile_controller.dart';
import 'package:arca/l10n/generated/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    CryptoService.setTestKdfIterations(1000);
  });

  tearDownAll(() {
    CryptoService.resetKdfIterations();
  });

  testWidgets('ProductsScreen carga la siguiente página con scroll infinito', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(
      name: 'Tienda',
      pin: '123456',
      profileType: 'business',
    );
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    final repo = container.read(financesRepositoryProvider)!;
    final total = ProductsController.pageSize + 5;
    for (var i = 0; i < total; i++) {
      await repo.createProduct(
        name: 'Producto ${i.toString().padLeft(3, '0')}',
      );
    }

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      container.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: const [Locale('es', 'VE')],
          locale: const Locale('es', 'VE'),
          theme: ThemeData(useMaterial3: true),
          home: const ProductsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    var state = container.read(productsControllerProvider);
    expect(state.products, hasLength(ProductsController.pageSize));
    expect(state.hasMore, isTrue);

    // Desplazar hasta el final dispara el listener y loadMore().
    final listView = find.byType(ListView).first;
    await tester.drag(listView, const Offset(0, -8000));
    await tester.pump();
    for (
      var i = 0;
      i < 100 &&
          container.read(productsControllerProvider).products.length <=
              ProductsController.pageSize;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    state = container.read(productsControllerProvider);
    expect(state.products, hasLength(total));
    expect(state.hasMore, isFalse);
    expect(state.products.map((p) => p.id).toSet(), hasLength(total));
  });
}
