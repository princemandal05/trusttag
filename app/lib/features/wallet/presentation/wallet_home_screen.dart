import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/metric_tile.dart';
import '../../../core/widgets/warranty_card.dart';
import '../../../data/mock/mock_dataset.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';
import 'warranty_detail_screen.dart';

enum _WalletFilter { all, active, expiringSoon, expired }

/// DigiLocker-inspired digital warranty wallet home for customers.
class WalletHomeScreen extends ConsumerStatefulWidget {
  const WalletHomeScreen({super.key});

  @override
  ConsumerState<WalletHomeScreen> createState() => _WalletHomeScreenState();
}

class _WalletHomeScreenState extends ConsumerState<WalletHomeScreen> {
  final _searchController = TextEditingController();
  _WalletFilter _filter = _WalletFilter.all;
  String? _selectedCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<WarrantyRecord> _applyFilters(List<WarrantyRecord> all) {
    final query = _searchController.text.trim().toLowerCase();
    return all.where((w) {
      final days = Formatters.daysUntil(w.expiresOn, mockNowUtc);
      final isExpired = w.status == StoredWarrantyStatus.expired || days < 0;
      final isExpiring = !isExpired && days <= 30;

      final matchesFilter = switch (_filter) {
        _WalletFilter.all => true,
        _WalletFilter.active => !isExpired,
        _WalletFilter.expiringSoon => isExpiring,
        _WalletFilter.expired => isExpired,
      };
      if (!matchesFilter) return false;
      if (_selectedCategory != null && w.category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return w.brand.toLowerCase().contains(query) ||
          w.model.toLowerCase().contains(query) ||
          w.serialDisplay.toLowerCase().contains(query);
    }).toList();
  }

  void _openAddWarrantyDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => const _AddWarrantyDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(mockAppProvider);
    final textTheme = Theme.of(context).textTheme;
    final palette = context.palette;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    final allWarranties = appState.warranties;
    final activeCount = allWarranties
        .where((w) =>
            w.status != StoredWarrantyStatus.expired &&
            Formatters.daysUntil(w.expiresOn, mockNowUtc) >= 0)
        .length;
    final expiringCount = allWarranties
        .where((w) {
          final days = Formatters.daysUntil(w.expiresOn, mockNowUtc);
          return w.status != StoredWarrantyStatus.expired &&
              days >= 0 &&
              days <= 30;
        })
        .length;
    final filtered = _applyFilters(allWarranties);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppStrings.walletGreeting, style: textTheme.titleLarge),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        AppStrings.walletSubtitle,
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                FilledButton.icon(
                  onPressed: _openAddWarrantyDialog,
                  icon: const Icon(Icons.add, size: AppSizes.iconDense),
                  label: const Text(AppStrings.addWarrantyAction),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.l),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: AppStrings.filterActive,
                    value: '$activeCount',
                    icon: Icons.verified_user_outlined,
                    accentColor: palette.success,
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: MetricTile(
                    label: AppStrings.filterExpiring,
                    value: '$expiringCount',
                    icon: Icons.schedule_outlined,
                    accentColor: palette.warning,
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: MetricTile(
                    label: AppStrings.navClaims,
                    value: '${appState.claims.length}',
                    icon: Icons.assignment_outlined,
                    accentColor: palette.info,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.l),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: AppSizes.iconDense),
                hintText: AppStrings.searchWarrantiesHint,
              ),
            ),
            const SizedBox(height: AppSpace.m),
            Wrap(
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              children: [
                for (final f in _WalletFilter.values)
                  ChoiceChip(
                    label: Text(
                      switch (f) {
                        _WalletFilter.all => AppStrings.filterAll,
                        _WalletFilter.active => AppStrings.filterActive,
                        _WalletFilter.expiringSoon => AppStrings.filterExpiring,
                        _WalletFilter.expired => AppStrings.filterExpired,
                      },
                    ),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.m),
            Text(AppStrings.categoriesHeading, style: textTheme.labelLarge),
            const SizedBox(height: AppSpace.xs),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _CategoryPill(
                    label: AppStrings.filterAll,
                    icon: Icons.apps_outlined,
                    selected: _selectedCategory == null,
                    onTap: () => setState(() => _selectedCategory = null),
                  ),
                  const SizedBox(width: AppSpace.s),
                  _CategoryPill(
                    label: 'Washing',
                    icon: Icons.local_laundry_service_outlined,
                    selected: _selectedCategory == 'washing_machine',
                    onTap: () =>
                        setState(() => _selectedCategory = 'washing_machine'),
                  ),
                  const SizedBox(width: AppSpace.s),
                  _CategoryPill(
                    label: 'TV',
                    icon: Icons.tv_outlined,
                    selected: _selectedCategory == 'television',
                    onTap: () => setState(() => _selectedCategory = 'television'),
                  ),
                  const SizedBox(width: AppSpace.s),
                  _CategoryPill(
                    label: 'Laptop',
                    icon: Icons.laptop_outlined,
                    selected: _selectedCategory == 'laptop',
                    onTap: () => setState(() => _selectedCategory = 'laptop'),
                  ),
                  const SizedBox(width: AppSpace.s),
                  _CategoryPill(
                    label: 'Fridge',
                    icon: Icons.kitchen_outlined,
                    selected: _selectedCategory == 'refrigerator',
                    onTap: () =>
                        setState(() => _selectedCategory = 'refrigerator'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.l),
            Text(
              AppStrings.issuedDocumentsHeading,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpace.s),
            if (filtered.isEmpty)
              EmptyState(
                icon: Icons.inventory_2_outlined,
                title: AppStrings.previewEmptyTitle,
                message: AppStrings.previewEmptyBody,
                actionLabel: AppStrings.addWarrantyAction,
                onAction: _openAddWarrantyDialog,
              )
            else
              for (final warranty in filtered) ...[
                WarrantyCard(
                  warranty: warranty,
                  now: mockNowUtc,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            WarrantyDetailScreen(warrantyId: warranty.id),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpace.m),
              ],
          ],
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.m,
          vertical: AppSpace.s,
        ),
        decoration: BoxDecoration(
          color: selected ? palette.primarySoft : palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: selected ? palette.primary : palette.border,
            width: AppSizes.borderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: AppSizes.iconDense,
              color: selected ? palette.primary : palette.textSecondary,
            ),
            const SizedBox(width: AppSpace.xs),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected ? palette.primary : palette.textPrimary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddWarrantyDialog extends ConsumerStatefulWidget {
  const _AddWarrantyDialog();

  @override
  ConsumerState<_AddWarrantyDialog> createState() => _AddWarrantyDialogState();
}

class _AddWarrantyDialogState extends ConsumerState<_AddWarrantyDialog> {
  final _brandController = TextEditingController(text: 'Aster');
  final _modelController = TextEditingController(text: 'AirCool 1.5T AC');
  final _serialController = TextEditingController(text: 'AC-901244');
  final _dateController = TextEditingController(text: '2026-12-01');
  final _monthsController = TextEditingController(text: '12');

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _serialController.dispose();
    _dateController.dispose();
    _monthsController.dispose();
    super.dispose();
  }

  void _save() {
    final months = int.tryParse(_monthsController.text.trim()) ?? 12;
    ref.read(mockAppProvider.notifier).addCustomerWarranty(
          brand: _brandController.text,
          model: _modelController.text,
          category: 'air_conditioner',
          serialNumber: _serialController.text,
          purchaseOn: _dateController.text.trim(),
          warrantyMonths: months,
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text(AppStrings.addWarrantyTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.dialogMaxWidth),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.addWarrantyNote, style: textTheme.bodySmall),
              const SizedBox(height: AppSpace.m),
              TextField(
                controller: _brandController,
                decoration: const InputDecoration(labelText: 'Brand'),
              ),
              const SizedBox(height: AppSpace.s),
              TextField(
                controller: _modelController,
                decoration: const InputDecoration(labelText: 'Model'),
              ),
              const SizedBox(height: AppSpace.s),
              TextField(
                controller: _serialController,
                decoration: const InputDecoration(
                  labelText: AppStrings.serialNumberLabel,
                ),
              ),
              const SizedBox(height: AppSpace.s),
              TextField(
                controller: _dateController,
                decoration: const InputDecoration(
                  labelText: AppStrings.purchaseDateLabel,
                ),
              ),
              const SizedBox(height: AppSpace.s),
              TextField(
                controller: _monthsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Warranty months',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text(AppStrings.addWarrantyAction),
        ),
      ],
    );
  }
}
