import 'dart:async';

import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/notifications/notification_service.dart';
import '../../../profiles/profile_controller.dart';
import '../../state/charts_controller.dart';
import '../widgets/add_transaction_sheet.dart';
import 'charts_screen.dart';
import 'home_screen.dart';
import 'products_screen.dart';
import 'settings_screen.dart';
import 'transactions_screen.dart';

class RootShell extends ConsumerStatefulWidget {
  const RootShell({super.key});

  @override
  ConsumerState<RootShell> createState() => _RootShellState();
}

class _RootShellState extends ConsumerState<RootShell> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final profileId = ref.read(profileControllerProvider).unlockedProfileId;
      unawaited(
        ref.read(notificationServiceProvider).syncActiveProfile(profileId),
      );
    });
  }

  void _onTabSelected(int index, {bool isBusiness = false}) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    final chartsIndex = isBusiness ? 3 : 2;
    if (index == chartsIndex) {
      unawaited(ref.read(chartsControllerProvider.notifier).refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusiness = ref.watch(
      profileControllerProvider.select(
        (s) => s.activeProfile?.profileType == 'business',
      ),
    );

    final screens = <Widget>[
      HomeScreen(
        showFab: false,
        onViewAllTransactions: () => setState(() => _currentIndex = 1),
        onOpenWarehouse: isBusiness
            ? () => setState(() => _currentIndex = 2)
            : null,
      ),
      const TransactionsScreen(),
      if (isBusiness) const ProductsScreen(),
      const ChartsScreen(),
      const SettingsScreen(),
    ];

    final safeIndex = _currentIndex >= screens.length
        ? screens.length - 1
        : _currentIndex;

    final l10n = context.l10n;
    final navDestinations = <NavigationDestination>[
      NavigationDestination(
        icon: const Icon(Icons.home_outlined, semanticLabel: ''),
        selectedIcon: const Icon(Icons.home),
        label: l10n.navHome,
      ),
      NavigationDestination(
        icon: const Icon(Icons.receipt_long_outlined, semanticLabel: ''),
        selectedIcon: const Icon(Icons.receipt_long),
        label: l10n.txTitle,
      ),
      if (isBusiness)
        NavigationDestination(
          icon: const Icon(Icons.inventory_2_outlined, semanticLabel: ''),
          selectedIcon: const Icon(Icons.inventory_2),
          label: l10n.products_title,
        ),
      NavigationDestination(
        icon: const Icon(Icons.pie_chart_outline, semanticLabel: ''),
        selectedIcon: const Icon(Icons.pie_chart),
        label: l10n.charts_title,
      ),
      NavigationDestination(
        icon: const Icon(Icons.settings_outlined, semanticLabel: ''),
        selectedIcon: const Icon(Icons.settings),
        label: l10n.navSettings,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: safeIndex, children: screens),
      floatingActionButton: safeIndex == 0
          ? FloatingActionButton.extended(
              tooltip: l10n.txNewExpense,
              onPressed: () => showAddTransactionSheet(context),
              icon: const Icon(Icons.add, semanticLabel: ''),
              label: Text(l10n.txNewExpense),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (index) =>
            _onTabSelected(index, isBusiness: isBusiness),
        destinations: navDestinations,
      ),
    );
  }
}
