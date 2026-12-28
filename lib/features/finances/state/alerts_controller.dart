import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/finances_repository.dart';

/// Alertas inteligentes del perfil activo para el mes en curso.
final alertsProvider =
    AsyncNotifierProvider<AlertsController, List<SmartAlert>>(
      AlertsController.new,
    );

class AlertsController extends AsyncNotifier<List<SmartAlert>> {
  @override
  Future<List<SmartAlert>> build() async {
    final repo = ref.watch(financesRepositoryProvider);
    if (repo == null) return const [];
    final profileId = repo.session.profileId;
    if (profileId == null) return const [];
    return repo.computeSmartAlerts(profileId, DateTime.now());
  }

  Future<void> refresh() async {
    final repo = ref.read(financesRepositoryProvider);
    final profileId = repo?.session.profileId;
    if (repo == null || profileId == null) {
      state = const AsyncData([]);
      return;
    }
    state = await AsyncValue.guard(
      () => repo.computeSmartAlerts(profileId, DateTime.now()),
    );
  }

  /// Descarta una alerta registrándola en `alert_log` y la quita de la lista.
  Future<void> dismiss(SmartAlert alert) async {
    final repo = ref.read(financesRepositoryProvider);
    final profileId = repo?.session.profileId;
    if (repo == null || profileId == null) return;
    await repo.markAlertShown(profileId, alert.alertKey);
    final current = state.valueOrNull ?? const <SmartAlert>[];
    state = AsyncData(
      current
          .where((item) => item.alertKey != alert.alertKey)
          .toList(growable: false),
    );
  }
}
