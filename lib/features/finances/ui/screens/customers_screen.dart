import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/customers_controller.dart';
import 'customer_form_screen.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(customersControllerProvider.notifier).loadAll();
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
      ref.read(customersControllerProvider.notifier).loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm({CustomerView? customer}) async {
    await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => CustomerFormScreen(customer: customer)),
    );
    if (!mounted) return;
    await ref.read(customersControllerProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(CustomerView customer) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.customers_deleteTitle),
        content: Text(l10n.customers_deleteMessage(customer.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.customers_deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ctrl = ref.read(customersControllerProvider.notifier);
    try {
      await ctrl.delete(customer.id);
      if (!mounted) return;
      _showSnack(l10n.customers_deleted);
    } on ProfileException catch (e) {
      if (!mounted) return;
      _showSnack(e.userMessage);
    }
  }

  Future<void> _showActions(CustomerView customer) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                customer.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: customer.phone != null ? Text(customer.phone!) : null,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.commonEdit),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(
                customer.isActive
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              title: Text(
                customer.isActive
                    ? l10n.customers_deactivate
                    : l10n.customers_activate,
              ),
              onTap: () => Navigator.of(ctx).pop('toggle'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.customers_deleteAction,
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
      await _openForm(customer: customer);
      return;
    }
    if (action == 'toggle') {
      try {
        await ref
            .read(customersControllerProvider.notifier)
            .setActive(customer.id, !customer.isActive);
        if (!mounted) return;
        _showSnack(
          customer.isActive
              ? l10n.customers_deactivated
              : l10n.customers_activated,
        );
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
      return;
    }
    if (action == 'delete') {
      await _confirmDelete(customer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(customersControllerProvider);
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = state.customers
        .where((c) {
          if (query.isEmpty) return true;
          return c.name.toLowerCase().contains(query) ||
              (c.phone?.toLowerCase().contains(query) ?? false) ||
              (c.email?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.customers_title)),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: l10n.customers_newCustomer,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add, semanticLabel: ''),
        label: Text(l10n.customers_newCustomer),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(customersControllerProvider.notifier).refresh();
        },
        child: Builder(
          builder: (context) {
            final children = <Widget>[
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.customers_searchLabel,
                  hintText: l10n.customers_searchHint,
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
              if (state.loading && state.customers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                Card(
                  elevation: 0,
                  color: scheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.people_outline),
                    title: Text(
                      state.customers.isEmpty
                          ? l10n.customers_emptyTitle
                          : l10n.commonNoResults,
                    ),
                    subtitle: Text(
                      state.customers.isEmpty
                          ? l10n.customers_emptySubtitle
                          : l10n.customers_emptySearchSubtitle,
                    ),
                  ),
                )
              else
                for (final customer in filtered)
                  Dismissible(
                    key: ValueKey('customer_${customer.id}'),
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
                      await _confirmDelete(customer);
                      return false;
                    },
                    child: Card(
                      elevation: 0,
                      color: scheme.surfaceContainerLow,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => _openForm(customer: customer),
                        onLongPress: () => _showActions(customer),
                        leading: CircleAvatar(
                          backgroundColor: customer.isActive
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          foregroundColor: customer.isActive
                              ? scheme.onPrimaryContainer
                              : scheme.onSurfaceVariant,
                          child: Text(
                            customer.name.trim().isNotEmpty
                                ? customer.name.trim()[0].toUpperCase()
                                : '?',
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                customer.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: customer.isActive
                                      ? null
                                      : scheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!customer.isActive)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text(
                                  l10n.customers_inactive,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle:
                            (customer.phone == null ||
                                    customer.phone!.isEmpty) &&
                                (customer.email == null ||
                                    customer.email!.isEmpty)
                            ? null
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (customer.phone != null &&
                                      customer.phone!.isNotEmpty)
                                    Text(customer.phone!),
                                  if (customer.email != null &&
                                      customer.email!.isNotEmpty)
                                    Text(customer.email!),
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
