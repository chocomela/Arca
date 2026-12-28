/// Monedas soportadas por la aplicación para mostrar y convertir importes.
enum Currency {
  usd('USD', 'Dólar', r'$'),
  ves('VES', 'Bolívar', 'Bs'),
  eur('EUR', 'Euro', '€');

  final String code;
  final String displayName;
  final String symbol;

  const Currency(this.code, this.displayName, this.symbol);

  static Currency fromCode(String code) =>
      values.firstWhere((c) => c.code == code, orElse: () => Currency.usd);
}
