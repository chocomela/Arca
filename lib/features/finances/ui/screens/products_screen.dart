import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../l10n/l10n.dart';
import '../../../profiles/profile_controller.dart';
import '../../domain/finances_models.dart';
import '../../state/inventory_controller.dart';
import '../../state/products_controller.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

// -----------------------------------------------------------------------------
// ALMACÉN (fase 7.1): pestañas Productos y Movimientos
// -----------------------------------------------------------------------------
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  int _tabIndex = 0;
  bool _lowStockOnly = false;
  bool _showAllMovements = false;
  int? _movementProductId;
  DateTime? _fromDate;
  DateTime? _toDate;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(productsControllerProvider.notifier).loadAll();
      ref.read(inventoryControllerProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(productsControllerProvider.notifier).loadMore();
    }
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    if (_tabController.index == _tabIndex) return;
    setState(() => _tabIndex = _tabController.index);
    if (_tabController.index == 1) {
      _reloadMovements();
    } else {
      ref.read(productsControllerProvider.notifier).refresh();
    }
  }

  Future<void> _reloadMovements() async {
    await ref
        .read(inventoryControllerProvider.notifier)
        .loadAll(
          productId: _movementProductId,
          from: _fromDate,
          to: _toDate?.add(const Duration(days: 1)),
          limit: _showAllMovements ? -1 : null,
        );
  }

  void _openNewProduct() {
    Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => const ProductFormScreen()));
  }

  void _openDetail(ProductView product) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(productId: product.id),
      ),
    );
  }

  Future<void> _showProductActions(ProductView product) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                product.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                l10n.products_stockSummary(
                  product.currentStock,
                  product.unitLabel,
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.commonEdit),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(
                product.isActive
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              title: Text(
                product.isActive
                    ? l10n.products_deactivate
                    : l10n.products_activate,
              ),
              onTap: () => Navigator.of(ctx).pop('toggle'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.products_delete,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    final ctrl = ref.read(productsControllerProvider.notifier);
    if (action == 'edit') {
      await Navigator.of(context).push<int>(
        MaterialPageRoute(builder: (_) => ProductFormScreen(product: product)),
      );
      if (mounted) await ctrl.refresh();
      return;
    }
    if (action == 'toggle') {
      try {
        await ctrl.setActive(product.id, !product.isActive);
        if (!mounted) return;
        _showSnack(
          product.isActive
              ? l10n.products_deactivated
              : l10n.products_activated,
        );
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
      return;
    }
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.products_deleteTitle),
          content: Text(l10n.products_deleteConfirm(product.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.products_delete),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      try {
        await ctrl.delete(product.id);
        if (!mounted) return;
        _showSnack(l10n.products_deleted);
      } on ProfileException catch (e) {
        if (!mounted) return;
        _showSnack(e.userMessage);
      }
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.products_title),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              text: l10n.products_tabProducts,
              icon: const Icon(Icons.inventory_2_outlined, semanticLabel: ''),
            ),
            Tab(
              text: l10n.products_tabMovements,
              icon: const Icon(Icons.swap_vert, semanticLabel: ''),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildProductsTab(theme, scheme),
          _buildMovementsTab(theme, scheme),
        ],
      ),
      floatingActionButton: _tabIndex == 0
          ? FloatingActionButton.extended(
              tooltip: l10n.products_new,
              onPressed: _openNewProduct,
              icon: const Icon(Icons.add, semanticLabel: ''),
              label: Text(l10n.products_new),
            )
          : null,
    );
  }

  Widget _buildProductsTab(ThemeData theme, ColorScheme scheme) {
    final l10n = context.l10n;
    final productsState = ref.watch(productsControllerProvider);
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = productsState.products
        .where((p) {
          if (_lowStockOnly && !p.isLowStock) return false;
          if (query.isEmpty) return true;
          return p.name.toLowerCase().contains(query) ||
              (p.sku?.toLowerCase().contains(query) ?? false) ||
              (p.barcode?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(productsControllerProvider.notifier).refresh();
      },
      child: Builder(
        builder: (context) {
          final children = <Widget>[
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.products_searchLabel,
                hintText: l10n.products_searchHint,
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
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text(l10n.products_lowStockOnly),
                selected: _lowStockOnly,
                onSelected: (value) => setState(() => _lowStockOnly = value),
              ),
            ),
            if (productsState.error != null) ...[
              const SizedBox(height: 8),
              _ErrorBanner(message: productsState.error!),
            ],
            const SizedBox(height: 8),
            if (productsState.loading && productsState.products.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              Card(
                elevation: 0,
                color: scheme.surfaceContainerLow,
                child: ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text(
                    productsState.products.isEmpty
                        ? l10n.products_emptyTitle
                        : l10n.commonNoResults,
                  ),
                  subtitle: Text(
                    productsState.products.isEmpty
                        ? l10n.products_emptySubtitle
                        : l10n.products_noResultsSubtitle,
                  ),
                ),
              )
            else
              for (final product in filtered)
                _ProductTile(
                  key: ValueKey('product_${product.id}'),
                  product: product,
                  onTap: () => _openDetail(product),
                  onLongPress: () => _showProductActions(product),
                ),
            const SizedBox(height: 24),
            Center(
              child: productsState.loadingMore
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
    );
  }

  Widget _buildMovementsTab(ThemeData theme, ColorScheme scheme) {
    final l10n = context.l10n;
    final inventoryState = ref.watch(inventoryControllerProvider);
    final productsState = ref.watch(productsControllerProvider);
    final products = productsState.products;
    final hasFilters =
        _movementProductId != null || _fromDate != null || _toDate != null;

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(productsControllerProvider.notifier).refresh();
        await _reloadMovements();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          DropdownButtonFormField<int>(
            key: ValueKey('movement_product_${_movementProductId ?? 0}'),
            initialValue: _movementProductId ?? 0,
            decoration: InputDecoration(
              labelText: l10n.products_filterByProduct,
              prefixIcon: const Icon(Icons.inventory_2_outlined),
            ),
            items: [
              DropdownMenuItem<int>(
                value: 0,
                child: Text(l10n.products_allProducts),
              ),
              for (final p in products)
                DropdownMenuItem<int>(value: p.id, child: Text(p.name)),
            ],
            onChanged: (value) {
              setState(() {
                _movementProductId = (value == null || value == 0)
                    ? null
                    : value;
              });
              _reloadMovements();
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickFromDate,
                  icon: const Icon(
                    Icons.date_range,
                    size: 18,
                    semanticLabel: '',
                  ),
                  label: Text(
                    _fromDate == null
                        ? l10n.products_from
                        : l10n.products_fromDate(_formatDate(_fromDate!)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickToDate,
                  icon: const Icon(
                    Icons.date_range,
                    size: 18,
                    semanticLabel: '',
                  ),
                  label: Text(
                    _toDate == null
                        ? l10n.products_to
                        : l10n.products_toDate(_formatDate(_toDate!)),
                  ),
                ),
              ),
            ],
          ),
          if (hasFilters) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _movementProductId = null;
                    _fromDate = null;
                    _toDate = null;
                  });
                  _reloadMovements();
                },
                icon: const Icon(
                  Icons.filter_alt_off_outlined,
                  size: 18,
                  semanticLabel: '',
                ),
                label: Text(l10n.products_clearFilters),
              ),
            ),
          ],
          if (inventoryState.error != null) ...[
            const SizedBox(height: 8),
            _ErrorBanner(message: inventoryState.error!),
          ],
          const SizedBox(height: 8),
          if (inventoryState.loading && inventoryState.movements.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (inventoryState.movements.isEmpty)
            Card(
              elevation: 0,
              color: scheme.surfaceContainerLow,
              child: ListTile(
                leading: const Icon(Icons.swap_vert),
                title: Text(l10n.products_noMovements),
                subtitle: Text(
                  hasFilters
                      ? l10n.products_noMovementsFiltered
                      : l10n.products_noMovementsHint,
                ),
              ),
            )
          else ...[
            for (final movement in inventoryState.movements)
              _MovementTile(movement: movement),
            if (!hasFilters &&
                !_showAllMovements &&
                inventoryState.movements.length >= 200)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  onPressed: () {
                    setState(() => _showAllMovements = true);
                    _reloadMovements();
                  },
                  child: Text(l10n.products_viewAll),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickFromDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _fromDate = DateTime(picked.year, picked.month, picked.day));
    _reloadMovements();
  }

  Future<void> _pickToDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate ?? _fromDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _toDate = DateTime(picked.year, picked.month, picked.day));
    _reloadMovements();
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    return '$dd/$mm/${local.year}';
  }
}

class _ProductTile extends StatelessWidget {
  final ProductView product;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ProductTile({
    super.key,
    required this.product,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final low = product.isLowStock;
    final codeParts = <String>[
      if (product.sku != null && product.sku!.isNotEmpty)
        l10n.products_skuValue(product.sku!),
      if (product.barcode != null && product.barcode!.isNotEmpty)
        l10n.products_codeValue(product.barcode!),
    ];

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        onLongPress: onLongPress,
        leading: CircleAvatar(
          backgroundColor: product.isActive
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          foregroundColor: product.isActive
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
          child: const Icon(Icons.inventory_2_outlined),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                product.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: product.decryptionFailed
                      ? Colors.orange.shade800
                      : (product.isActive ? null : scheme.onSurfaceVariant),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (product.decryptionFailed)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: Colors.orange.shade800,
                ),
              ),
            if (!product.isActive)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(
                  l10n.products_inactive,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (codeParts.isNotEmpty)
              Text(
                codeParts.join(' · '),
                style: theme.textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 2),
            Text(
              l10n.products_stockLabel(product.currentStock, product.unitLabel),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: low ? scheme.error : scheme.onSurface,
              ),
            ),
          ],
        ),
        trailing: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                MoneyFormatter.formatCents(product.priceCents, currency: 'USD'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                l10n.products_salePrice,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  final MovementView movement;

  const _MovementTile({required this.movement});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final isIn = movement.isIn;
    final isAdjust =
        movement.referenceType == 'adjust' ||
        movement.referenceType == 'ajuste';
    final typeLabel = isAdjust
        ? (isIn ? l10n.products_adjustIn : l10n.products_adjustOut)
        : (isIn ? l10n.products_movementIn : l10n.products_movementOut);
    final signed = isIn ? '+${movement.quantity}' : '-${movement.quantity}';

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isIn
              ? scheme.primaryContainer
              : scheme.errorContainer,
          foregroundColor: isIn
              ? scheme.onPrimaryContainer
              : scheme.onErrorContainer,
          child: Icon(
            isIn ? Icons.arrow_downward : Icons.arrow_upward,
            size: 20,
          ),
        ),
        title: Text(
          movement.productName,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: movement.decryptionFailed ? Colors.orange.shade800 : null,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$typeLabel · ${_ProductsScreenState._formatDate(movement.date)}',
              style: theme.textTheme.bodySmall,
            ),
            if (movement.note != null && movement.note!.trim().isNotEmpty)
              Text(
                movement.note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              signed,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: isIn ? scheme.primary : scheme.error,
              ),
            ),
            if (movement.unitCostCents != null)
              Text(
                l10n.products_costValue(
                  MoneyFormatter.formatCents(
                    movement.unitCostCents!,
                    currency: 'USD',
                  ),
                ),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
    );
  }
}
