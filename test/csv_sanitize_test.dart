import 'package:arca/core/database/app_database.dart';
import 'package:arca/core/encryption/crypto_service.dart';
import 'package:arca/features/finances/data/export_service.dart';
import 'package:arca/features/finances/data/finances_repository.dart';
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

  test('sanitizeCsvCell antepone comilla simple a prefijos de fórmula', () {
    expect(
      FinanceExportService.sanitizeCsvCell("=cmd|'/c calc'!A0"),
      "'=cmd|'/c calc'!A0",
    );
    expect(FinanceExportService.sanitizeCsvCell('+1+1'), "'+1+1");
    expect(FinanceExportService.sanitizeCsvCell('-2+3'), "'-2+3");
    expect(FinanceExportService.sanitizeCsvCell('@SUM(A1)'), "'@SUM(A1)");
    expect(FinanceExportService.sanitizeCsvCell('\tfoo'), "'\tfoo");
    expect(FinanceExportService.sanitizeCsvCell('\rbar'), "'\rbar");
    expect(FinanceExportService.sanitizeCsvCell('Almuerzo'), 'Almuerzo');
    expect(FinanceExportService.sanitizeCsvCell(''), '');
  });

  test('exportTransactionsToCsv escapa descripción y nota peligrosas', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final ctrl = container.read(profileControllerProvider.notifier);
    final created = await ctrl.createProfile(name: 'CsvSec', pin: '123456');
    await ctrl.unlockWithPin(profileId: created.profileId, pin: '123456');
    final session = container.read(profileControllerProvider).session!;
    final repo = FinancesRepository(db: db, session: session);
    final banks = await repo.listBanks();
    final categories = await repo.listCategories(direction: 'expense');

    await repo.createTransaction(
      bankId: banks.first.id,
      categoryId: categories.first.id,
      direction: 'expense',
      amountCents: 500,
      date: DateTime(2026, 6, 1),
      description: "=cmd|'/c calc'!A0",
      note: '+HYPERLINK("https://evil")',
    );

    final exporter = FinanceExportService(db: db, session: session);
    final csv = await exporter.exportTransactionsToCsv();
    expect(csv, contains("'=cmd|'/c calc'!A0"));
    expect(csv, contains("'+HYPERLINK(\"\"https://evil\"\")"));
  });
}
