import 'package:arca/features/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseDateClamped recorta fechas futuras a now + 5min', () {
    final now = DateTime.utc(2026, 12, 27, 12, 0, 0);
    final clamped = SyncService.parseDateClamped(
      '9999-12-31T23:59:59Z',
      now: now,
    );
    expect(clamped, now.add(SyncService.maxFutureSkew));
  });

  test('parseDateClamped deja intactas fechas pasadas o dentro del margen', () {
    final now = DateTime.utc(2026, 12, 27, 12, 0, 0);
    final past = DateTime.utc(2026, 1, 1, 0, 0, 0);
    final parsedPast = SyncService.parseDateClamped(
      past.toIso8601String(),
      now: now,
    );
    expect(parsedPast?.toUtc(), past);

    final withinSkew = now.add(const Duration(minutes: 2));
    final parsedWithin = SyncService.parseDateClamped(
      withinSkew.toIso8601String(),
      now: now,
    );
    expect(parsedWithin?.toUtc(), withinSkew);
  });

  test('parseDateClamped devuelve now para strings inválidos y null para vacío',
      () {
    final now = DateTime.utc(2026, 12, 27, 12, 0, 0);
    expect(SyncService.parseDateClamped('not-a-date', now: now), now);
    expect(SyncService.parseDateClamped('', now: now), isNull);
    expect(SyncService.parseDateClamped(null, now: now), isNull);
  });
}
