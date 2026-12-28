import 'dart:math' as math;

import 'package:arca/l10n/l10n.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatters/money_formatter.dart';
import '../../state/business_reports_controller.dart';
import '../widgets/charts/chart_utils.dart';
import '../widgets/shipment_status_ui.dart';

class BusinessReportsScreen extends ConsumerStatefulWidget {
  const BusinessReportsScreen({super.key});

  @override
  ConsumerState<BusinessReportsScreen> createState() =>
      _BusinessReportsScreenState();
}

class _BusinessReportsScreenState extends ConsumerState<BusinessReportsScreen> {
  late DateTime _from;
  late DateTime _to; // exclusivo

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from = DateTime(now.year, now.month - 2, 1);
    _to = DateTime(now.year, now.month + 1, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reload();
    });
  }

  int _monthsInRange() {
    final months = (_to.year - _from.year) * 12 + (_to.month - _from.month);
    return months < 1 ? 1 : months;
  }

  Future<void> _reload() async {
    await ref
        .read(businessReportsControllerProvider.notifier)
        .loadAll(from: _from, to: _to, months: _monthsInRange());
  }

  Future<void> _pickFrom() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _from = DateTime(picked.year, picked.month, picked.day));
    await _reload();
  }

  Future<void> _pickTo() async {
    final lastIncluded = _to.subtract(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: lastIncluded,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _to = DateTime(picked.year, picked.month, picked.day + 1);
    });
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(businessReportsControllerProvider);
    final lastIncluded = _to.subtract(const Duration(days: 1));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reports_title)),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFrom,
                    icon: const Icon(
                      Icons.date_range,
                      size: 18,
                      semanticLabel: '',
                    ),
                    label: Text(l10n.reports_from(shipmentShortDate(_from))),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTo,
                    icon: const Icon(
                      Icons.date_range,
                      size: 18,
                      semanticLabel: '',
                    ),
                    label: Text(
                      l10n.reports_to(shipmentShortDate(lastIncluded)),
                    ),
                  ),
                ),
              ],
            ),
            if (state.error != null) ...[
              const SizedBox(height: 10),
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
            if (state.loading) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
            const SizedBox(height: 16),
            _SectionHeader(
              title: l10n.reports_monthlyProfit,
              subtitle: l10n.reports_monthlyProfitSubtitle,
            ),
            const SizedBox(height: 8),
            _buildProfitSection(state),
            const SizedBox(height: 20),
            _SectionHeader(title: l10n.reports_topProductsByRevenue),
            const SizedBox(height: 8),
            _buildTopProductsSection(
              items: state.topByRevenue,
              trailing: (item) => MoneyFormatter.formatCents(item.revenueCents),
              subtitle: (item) => l10n.reports_units(item.quantitySold),
            ),
            const SizedBox(height: 20),
            _SectionHeader(title: l10n.reports_topProductsByQuantity),
            const SizedBox(height: 8),
            _buildTopProductsSection(
              items: state.topByQuantity,
              trailing: (item) => l10n.reports_units(item.quantitySold),
              subtitle: (item) => MoneyFormatter.formatCents(item.revenueCents),
            ),
            const SizedBox(height: 20),
            _SectionHeader(title: l10n.reports_marginByProduct),
            const SizedBox(height: 8),
            _buildMarginsSection(state, theme, scheme),
            const SizedBox(height: 20),
            _SectionHeader(title: l10n.reports_topCustomers),
            const SizedBox(height: 8),
            _buildTopCustomersSection(state, theme, scheme),
            const SizedBox(height: 20),
            _SectionHeader(
              title: l10n.reports_slowMovers,
              subtitle: l10n.reports_slowMoversSubtitle,
            ),
            const SizedBox(height: 8),
            _buildSlowMoversSection(state, theme, scheme),
          ],
        ),
      ),
    );
  }

  Widget _emptyData(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          context.l10n.reports_noData,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildProfitSection(BusinessReportsState state) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = state.monthlyProfit;
    final hasData =
        data.isNotEmpty &&
        data.any(
          (m) =>
              m.salesCents != 0 || m.purchasesCents != 0 || m.profitCents != 0,
        );
    if (data.isEmpty) return _emptyData(context);

    const salesColor = Color(0xFF16A34A);
    const purchasesColor = Color(0xFFDC2626);
    const profitColor = Color(0xFF2563EB);

    final maxCents = data.fold<int>(0, (maxVal, m) {
      final localMax = [
        m.salesCents,
        m.purchasesCents,
        m.profitCents,
        0,
      ].reduce(math.max);
      return math.max(maxVal, localMax);
    });
    final minCents = data.fold<int>(0, (minVal, m) {
      return math.min(minVal, m.profitCents);
    });
    final maxY = maxCents <= 0 ? 1.0 : maxCents * 1.2;
    final minY = minCents < 0 ? minCents * 1.2 : 0.0;
    final interval = ((maxY - minY) / 4).abs() < 1 ? 1.0 : (maxY - minY) / 4;

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!hasData)
              Text(
                l10n.reports_noData,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else ...[
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  ChartLegendDot(color: salesColor, label: l10n.reports_sales),
                  ChartLegendDot(
                    color: purchasesColor,
                    label: l10n.reports_purchases,
                  ),
                  ChartLegendDot(
                    color: profitColor,
                    label: l10n.reports_profit,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 190,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    minY: minY,
                    maxY: maxY,
                    barGroups: [
                      for (var i = 0; i < data.length; i++)
                        BarChartGroupData(
                          x: i,
                          barsSpace: 3,
                          barRods: [
                            BarChartRodData(
                              toY: data[i].salesCents.toDouble(),
                              color: salesColor,
                              width: 7,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            BarChartRodData(
                              toY: data[i].purchasesCents.toDouble(),
                              color: purchasesColor,
                              width: 7,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            BarChartRodData(
                              toY: data[i].profitCents.toDouble(),
                              color: profitColor,
                              width: 7,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ],
                        ),
                    ],
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: interval,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: scheme.outlineVariant.withValues(alpha: 0.4),
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 46,
                          interval: interval,
                          getTitlesWidget: (value, meta) {
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              space: 4,
                              child: Text(
                                compactMoney(value),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: 1,
                          getTitlesWidget: (value, meta) {
                            final index = value.round();
                            if ((value - index).abs() > 0.001 ||
                                index < 0 ||
                                index >= data.length) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              space: 4,
                              child: Text(
                                monthLabelFromKey(data[index].monthKey),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            for (final month in data) ...[
              Row(
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(
                      monthLabelFromKey(month.monthKey),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l10n.reports_monthSummary(
                        MoneyFormatter.formatCents(month.salesCents),
                        MoneyFormatter.formatCents(month.purchasesCents),
                        MoneyFormatter.formatCents(month.profitCents),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: month.profitCents < 0
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopProductsSection({
    required List<
      ({int productId, String productName, int quantitySold, int revenueCents})
    >
    items,
    required String Function(
      ({int productId, String productName, int quantitySold, int revenueCents}),
    )
    trailing,
    required String Function(
      ({int productId, String productName, int quantitySold, int revenueCents}),
    )
    subtitle,
  }) {
    if (items.isEmpty) return _emptyData(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: scheme.secondaryContainer,
                foregroundColor: scheme.onSecondaryContainer,
                child: Text(
                  '${i + 1}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              title: Text(items[i].productName),
              subtitle: Text(subtitle(items[i])),
              trailing: Text(
                trailing(items[i]),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMarginsSection(
    BusinessReportsState state,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final l10n = context.l10n;
    final items = state.margins;
    if (items.isEmpty) return _emptyData(context);
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Builder(
              builder: (context) {
                final item = items[i];
                final pct = item.unitMarginPercent;
                final color = pct > 40
                    ? Colors.green.shade700
                    : (pct >= 20 ? Colors.amber.shade800 : scheme.error);
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.productName,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${pct.toStringAsFixed(1)}%',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.reports_priceCost(
                          MoneyFormatter.formatCents(item.priceCents),
                          MoneyFormatter.formatCents(item.costCents),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (item.soldQuantity > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          l10n.reports_soldEstimatedMargin(
                            item.soldQuantity,
                            MoneyFormatter.formatCents(
                              item.estimatedMarginCents,
                            ),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopCustomersSection(
    BusinessReportsState state,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final l10n = context.l10n;
    final items = state.topCustomers;
    if (items.isEmpty) return _emptyData(context);
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: scheme.tertiaryContainer,
                foregroundColor: scheme.onTertiaryContainer,
                child: Text(
                  '${i + 1}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              title: Text(items[i].customerName),
              subtitle: Text(
                l10n.reports_customerStats(
                  items[i].orderCount,
                  MoneyFormatter.formatCents(items[i].revenueCents),
                ),
              ),
              trailing: Text(
                MoneyFormatter.formatCents(items[i].revenueCents),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSlowMoversSection(
    BusinessReportsState state,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final l10n = context.l10n;
    final items = state.slowMovers;
    if (items.isEmpty) return _emptyData(context);
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(items[i].name),
              subtitle: Text(
                l10n.reports_stockNoSales(
                  items[i].currentStock,
                  items[i].unitLabel,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _SectionHeader({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleMedium),
        if (subtitle != null)
          Text(
            subtitle!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
