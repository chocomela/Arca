import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../../../l10n/l10n.dart';
import '../../data/finances_repository.dart';
import '../../state/products_controller.dart';
import '../widgets/add_stock_movement_sheet.dart';
import 'product_form_screen.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final int productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  Future<List<MovementView>> _movementsFuture = Future.value(
    const <MovementView>[],
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reloadMovements();
    });
  }

  void _reloadMovements() {
    final repo = ref.read(financesRepositoryProvider);
    setState(() {
      _movementsFuture = repo == null
          ? Future.value(const <MovementView>[])
          : repo.listMovements(productId: widget.productId, limit: 20);
    });
  }

  Future<void> _openMovementSheet(ProductView product, String type) async {
    final result = await showAddStockMovementSheet(
      context,
      product: product,
      initialType: type,
    );
    if (!mounted) return;
    if (result == true) {
      _reloadMovements();
    }
  }

  Future<void> _edit(ProductView product) async {
    await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => ProductFormScreen(product: product)),
    );
    if (!mounted) return;
    await ref.read(productsControllerProvider.notifier).refresh();
    _reloadMovements();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final productsState = ref.watch(productsControllerProvider);
    final product = productsState.byId(widget.productId);

    return Scaffold(
      appBar: AppBar(
        title: Text(product?.name ?? l10n.products_detailTitle),
        actions: [
          if (product != null)
            IconButton(
              tooltip: l10n.commonEdit,
              onPressed: () => _edit(product),
              icon: const Icon(Icons.edit_outlined, semanticLabel: ''),
            ),
        ],
      ),
      body: product == null
          ? Center(
              child: productsState.loading
                  ? const CircularProgressIndicator()
                  : Text(l10n.products_notFound),
            )
          : RefreshIndicator(
              onRefresh: () async {
                await ref.read(productsControllerProvider.notifier).refresh();
                _reloadMovements();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  _StockCard(product: product),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openMovementSheet(product, 'in'),
                          icon: const Icon(Icons.add, semanticLabel: ''),
                          label: Text(l10n.products_movementIn),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openMovementSheet(product, 'out'),
                          icon: const Icon(Icons.remove, semanticLabel: ''),
                          label: Text(l10n.products_movementOut),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _openMovementSheet(product, 'adjust'),
                          icon: const Icon(Icons.tune, semanticLabel: ''),
                          label: Text(l10n.products_adjustAction),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.products_details,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    color: scheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          _InfoRow(label: l10n.commonName, value: product.name),
                          if (product.description != null &&
                              product.description!.trim().isNotEmpty)
                            _InfoRow(
                              label: l10n.commonDescription,
                              value: product.description!,
                            ),
                          if (product.sku != null && product.sku!.isNotEmpty)
                            _InfoRow(label: 'SKU', value: product.sku!),
                          if (product.barcode != null &&
                              product.barcode!.isNotEmpty)
                            _InfoRow(
                              label: l10n.products_barcode,
                              value: product.barcode!,
                            ),
                          _InfoRow(
                            label: l10n.products_category,
                            value:
                                product.categoryName ??
                                l10n.products_uncategorized,
                          ),
                          _InfoRow(
                            label: l10n.products_cost,
                            value: MoneyFormatter.formatCents(
                              product.costCents,
                              currency: 'USD',
                            ),
                          ),
                          _InfoRow(
                            label: l10n.products_salePriceLabel,
                            value: MoneyFormatter.formatCents(
                              product.priceCents,
                              currency: 'USD',
                            ),
                          ),
                          _InfoRow(
                            label: l10n.products_minStock,
                            value: '${product.minStock} ${product.unitLabel}',
                          ),
                          _InfoRow(
                            label: l10n.commonStatus,
                            value: product.isActive
                                ? l10n.products_active
                                : l10n.products_inactive,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.products_recentMovements,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<List<MovementView>>(
                    future: _movementsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasError) {
                        return Card(
                          elevation: 0,
                          color: scheme.surfaceContainerLow,
                          child: ListTile(
                            leading: const Icon(Icons.error_outline),
                            title: Text(l10n.products_movementsLoadError),
                          ),
                        );
                      }
                      final movements = snapshot.data ?? const <MovementView>[];
                      if (movements.isEmpty) {
                        return Card(
                          elevation: 0,
                          color: scheme.surfaceContainerLow,
                          child: ListTile(
                            leading: const Icon(Icons.swap_vert),
                            title: Text(l10n.products_noMovementsRecorded),
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (final movement in movements)
                            _DetailMovementTile(movement: movement),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}

class _StockCard extends StatelessWidget {
  final ProductView product;

  const _StockCard({required this.product});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final low = product.isLowStock;

    return Card(
      elevation: 0,
      color: low ? scheme.errorContainer : scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.products_currentStockValue(
                product.currentStock,
                product.unitLabel,
              ),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: low
                    ? scheme.onErrorContainer
                    : scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.products_minStockValue(product.minStock, product.unitLabel),
              style: theme.textTheme.bodySmall?.copyWith(
                color: low
                    ? scheme.onErrorContainer
                    : scheme.onPrimaryContainer.withValues(alpha: 0.85),
              ),
            ),
            if (low) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.error,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  l10n.products_lowStockBadge,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onError,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailMovementTile extends StatelessWidget {
  final MovementView movement;

  const _DetailMovementTile({required this.movement});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final isIn = movement.isIn;
    final local = movement.date.toLocal();
    final date =
        '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';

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
          isIn
              ? l10n.products_movementInQty(movement.quantity)
              : l10n.products_movementOutQty(movement.quantity),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(date, style: theme.textTheme.bodySmall),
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
        trailing: movement.unitCostCents == null
            ? null
            : Text(
                MoneyFormatter.formatCents(
                  movement.unitCostCents!,
                  currency: 'USD',
                ),
                style: theme.textTheme.bodySmall,
              ),
      ),
    );
  }
}
