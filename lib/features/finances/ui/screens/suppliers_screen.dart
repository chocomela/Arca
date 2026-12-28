import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/suppliers_controller.dart';
import 'supplier_form_screen.dart';

class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(suppliersControllerProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(suppliersControllerProvider.notifier).loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm({SupplierView? supplier}) async {
    await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => SupplierFormScreen(supplier: supplier)),
    );
    if (!mounted) return;
    await ref.read(suppliersControllerProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(SupplierView supplier) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.suppliers_deleteTitle),
        content: Text(l10n.suppliers_deleteMessage(supplier.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.suppliers_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ctrl = ref.read(suppliersControllerProvider.notifier);
    try {
      await ctrl.delete(supplier.id);
      if (!mounted) return;
      _showSnack(l10n.suppliers_deleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showActions(SupplierView supplier) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                supplier.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: supplier.phone != null ? Text(supplier.phone!) : null,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.commonEdit),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(
                supplier.isActive
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              title: Text(
                supplier.isActive
                    ? l10n.suppliers_deactivate
                    : l10n.suppliers_activate,
              ),
              onTap: () => Navigator.of(ctx).pop('toggle'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.suppliers_deleteAction,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'edit') {
      await _openForm(supplier: supplier);
      return;
    }
    if (action == 'toggle') {
      try {
        await ref
            .read(suppliersControllerProvider.notifier)
            .setActive(supplier.id, !supplier.isActive);
        if (!mounted) return;
        _showSnack(
          supplier.isActive
              ? l10n.suppliers_deactivated
              : l10n.suppliers_activated,
        );
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
      return;
    }
    if (action == 'delete') {
      await _confirmDelete(supplier);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(suppliersControllerProvider);
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = state.suppliers
        .where((s) {
          if (query.isEmpty) return true;
          return s.name.toLowerCase().contains(query) ||
              (s.phone?.toLowerCase().contains(query) ?? false) ||
              (s.email?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.suppliers_title)),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.suppliers_new,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.suppliers_new),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(suppliersControllerProvider.notifier).refresh();
        },
        child: Builder(
          builder: (context) {
            final children = <Widget>[
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.suppliers_searchLabel,
                  hintText: l10n.suppliers_searchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.commonClearSearch,
                          icon: const Icon(Icons.clear, semanticLabel: ''),
                          onPressed: () => setState(() => _searchCtrl.clear()),
                        ),
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    state.error!,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (state.loading && state.suppliers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(
                      state.suppliers.isEmpty
                          ? l10n.suppliers_emptyTitle
                          : l10n.commonNoResults,
                    ),
                    subtitle: Text(
                      state.suppliers.isEmpty
                          ? l10n.suppliers_emptySubtitle
                          : l10n.suppliers_emptySearchSubtitle,
                    ),
                  ),
                )
              else
                for (final supplier in filtered)
                  Dismissible(
                    key: ValueKey('supplier_${supplier.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.delete_outline,
                        color: scheme.onErrorContainer,
                      ),
                    ),
                    confirmDismiss: (_) async {
                      await _confirmDelete(supplier);
                      return false;
                    },
                    child: Card(
                      elevation: 0,
                      color: scheme.surfaceContainerLow,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => _openForm(supplier: supplier),
                        onLongPress: () => _showActions(supplier),
                        leading: CircleAvatar(
                          backgroundColor: supplier.isActive
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          foregroundColor: supplier.isActive
                              ? scheme.onPrimaryContainer
                              : scheme.onSurfaceVariant,
                          child: Text(
                            supplier.name.trim().isNotEmpty
                                ? supplier.name.trim()[0].toUpperCase()
                                : '?',
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                supplier.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: supplier.isActive
                                      ? null
                                      : scheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!supplier.isActive)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text(
                                  l10n.suppliers_inactive,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle:
                            (supplier.phone == null ||
                                    supplier.phone!.isEmpty) &&
                                (supplier.email == null ||
                                    supplier.email!.isEmpty)
                            ? null
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (supplier.phone != null &&
                                      supplier.phone!.isNotEmpty)
                                    Text(supplier.phone!),
                                  if (supplier.email != null &&
                                      supplier.email!.isNotEmpty)
                                    Text(supplier.email!),
                                ],
                              ),
                      ),
                    ),
                  ),
              const SizedBox(height: 24),
              Center(
                child: state.loadingMore
                    ? const CircularProgressIndicator()
                    : const SizedBox.shrink(),
              ),
            ];
            return ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: children.length,
              itemBuilder: (_, index) => children[index],
            );
          },
        ),
      ),
    );
  }
}
