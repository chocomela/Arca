import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profiles/profile_controller.dart';
import '../data/finances_repository.dart';

final templatesControllerProvider =
    NotifierProvider<TemplatesController, TemplatesState>(
      TemplatesController.new,
    );

@immutable
class TemplatesState {
  final List<TransactionTemplate> items;
  final bool loading;
  final bool busy;
  final String? errorMessage;

  const TemplatesState({
    this.items = const [],
    this.loading = false,
    this.busy = false,
    this.errorMessage,
  });

  TemplatesState copyWith({
    List<TransactionTemplate>? items,
    bool? loading,
    bool? busy,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TemplatesState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class TemplatesController extends Notifier<TemplatesState> {
  int _generation = 0;

  FinancesRepository? get _repo => ref.read(financesRepositoryProvider);

  @override
  TemplatesState build() {
    final repo = ref.watch(financesRepositoryProvider);
    final gen = ++_generation;
    ref.onDispose(() => _generation++);

    if (repo == null) {
      return const TemplatesState();
    }

    Future.microtask(() => _load(repo, gen));
    return const TemplatesState(loading: true);
  }

  Future<void> _load(FinancesRepository repo, int gen) async {
    try {
      final list = await repo.listTemplates();
      if (_generation != gen) return;
      state = state.copyWith(items: list, loading: false, clearError: true);
    } on ProfileException catch (e) {
      if (_generation != gen) return;
      state = state.copyWith(loading: false, errorMessage: e.userMessage);
    } catch (_) {
      if (_generation != gen) return;
      state = state.copyWith(
        loading: false,
        errorMessage: 'No se pudieron cargar las plantillas.',
      );
    }
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    await _load(repo, _generation);
  }

  Future<TransactionTemplate> createTemplate({
    required String name,
    required String direction,
    int? bankId,
    int? categoryId,
    int? amountCents,
    String? description,
    String? note,
    bool isAntExpense = false,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final created = await repo.createTemplate(
        name: name,
        direction: direction,
        bankId: bankId,
        categoryId: categoryId,
        amountCents: amountCents,
        description: description,
        note: note,
        isAntExpense: isAntExpense,
      );
      await refresh();
      return created;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<TransactionTemplate> updateTemplate({
    required int id,
    String? name,
    String? direction,
    int? bankId,
    bool clearBankId = false,
    int? categoryId,
    bool clearCategoryId = false,
    int? amountCents,
    bool clearAmountCents = false,
    String? description,
    bool clearDescription = false,
    String? note,
    bool clearNote = false,
    bool? isAntExpense,
  }) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final updated = await repo.updateTemplate(
        id: id,
        name: name,
        direction: direction,
        bankId: bankId,
        clearBankId: clearBankId,
        categoryId: categoryId,
        clearCategoryId: clearCategoryId,
        amountCents: amountCents,
        clearAmountCents: clearAmountCents,
        description: description,
        clearDescription: clearDescription,
        note: note,
        clearNote: clearNote,
        isAntExpense: isAntExpense,
      );
      await refresh();
      return updated;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> deleteTemplate(int id) async {
    final repo = _requireRepo();
    state = state.copyWith(busy: true, clearError: true);
    try {
      await repo.deleteTemplate(id);
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> incrementUsage(int id) async {
    final repo = _repo;
    if (repo == null) return;
    await repo.incrementTemplateUsage(id);
    await refresh();
  }

  FinancesRepository _requireRepo() {
    final repo = _repo;
    if (repo == null) {
      throw const ProfileException(
        'Debes desbloquear un perfil para realizar esta acción.',
      );
    }
    return repo;
  }
}
