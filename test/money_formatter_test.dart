import 'package:arca/core/formatters/money_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_VE', null);
  });

  test('formatCents formatea USD, EUR y VES con es_VE', () {
    final usd = formatCents(123450, currency: 'USD');
    final eur = formatCents(500, currency: 'EUR');
    final ves = formatCents(0, currency: 'VES');

    expect(usd, contains(r'$'));
    expect(usd, contains('1.234,50'));
    expect(eur, contains('€'));
    expect(eur, contains('5,00'));
    expect(ves, contains('Bs'));
    expect(ves, contains('0,00'));
  });

  test('MoneyFormatter.parseToCents interpreta formatos es_VE y estándar', () {
    expect(MoneyFormatter.parseToCents('1.234,50'), 123450);
    expect(MoneyFormatter.parseToCents('1234.50'), 123450);
    expect(MoneyFormatter.parseToCents('100'), 10000);
    expect(MoneyFormatter.parseToCents(''), isNull);
  });
}
