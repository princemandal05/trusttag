import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/warranty_card.dart';
import '../../../data/mock/mock_dataset.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';
import 'warranty_detail_screen.dart';

/// Compact claymorphism + glassmorphism warranty wallet home screen
/// with pill search, animated filter chips, and responsive 1/2/3-column grid.
class WalletHomeScreen extends ConsumerStatefulWidget {
  const WalletHomeScreen({super.key});

  @override
  ConsumerState<WalletHomeScreen> createState() => _WalletHomeScreenState();
}

class _WalletHomeScreenState extends ConsumerState<WalletHomeScreen> {
  final _searchController = TextEditingController();
  String _activeChip = 'all';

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

      final matchesChip = switch (_activeChip) {
        'all' => true,
        'active' => !isExpired,
        'expiring' => isExpiring,
        'expired' => isExpired,
        _ => w.category == _activeChip,
      };
      if (!matchesChip) return false;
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
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final allWarranties = appState.warranties;
    final filtered = _applyFilters(allWarranties);

    const chips = [
      ('all', AppStrings.filterAll),
      ('active', AppStrings.filterActive),
      ('expiring', AppStrings.filterExpiring),
      ('expired', AppStrings.filterExpired),
      ('washing_machine', 'Washing'),
      ('television', 'TV'),
      ('laptop', 'Laptop'),
      ('refrigerator', 'Fridge'),
    ];

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.l,
            vertical: AppSpace.m,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: AppSizes.inputHeight,
                    decoration: AppDecorations.neuTile(palette),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.m,
                          vertical: AppSpace.s,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: palette.textSecondary,
                          size: AppSizes.iconDense,
                        ),
                        hintText: AppStrings.searchWarrantiesHint,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                FilledButton.icon(
                  onPressed: _openAddWarrantyDialog,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    minimumSize: const Size(0, AppSizes.buttonDesktopHeight),
                  ),
                  icon: const Icon(Icons.add, size: AppSizes.iconDense),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.m),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final chip in chips) ...[
                    _ClayChip(
                      label: chip.$2,
                      selected: _activeChip == chip.$1,
                      palette: palette,
                      onTap: () => setState(() => _activeChip = chip.$1),
                    ),
                    const SizedBox(width: AppSpace.s),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpace.l),
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.walletGreeting,
                    style: textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${filtered.length} warranties',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.m),
            if (filtered.isEmpty)
              EmptyState(
                icon: Icons.inventory_2_outlined,
                title: AppStrings.previewEmptyTitle,
                message: AppStrings.previewEmptyBody,
                actionLabel: AppStrings.addWarrantyAction,
                onAction: _openAddWarrantyDialog,
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final int columns = width >= AppSizes.threeColBreakpoint
                      ? 3
                      : (width >= AppSizes.twoColBreakpoint ? 2 : 1);
                  const double gap = AppSpace.l;
                  final double cardWidth =
                      (width - gap * (columns - 1)) / columns;

                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final warranty in filtered)
                        SizedBox(
                          width: cardWidth,
                          child: WarrantyCard(
                            warranty: warranty,
                            now: mockNowUtc,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => WarrantyDetailScreen(
                                    warrantyId: warranty.id,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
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

class _ClayChip extends StatelessWidget {
  const _ClayChip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: selected
          ? AppDecorations.neuSelected(palette)
          : AppDecorations.neuTile(palette),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.m,
              vertical: AppSpace.s,
            ),
            child: Text(
              label,
              style: AppTypography.chipLabel(
                selected ? palette.onPrimary : palette.textPrimary,
              ),
            ),
          ),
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
