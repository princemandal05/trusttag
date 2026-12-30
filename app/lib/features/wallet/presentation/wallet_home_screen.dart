import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/router/page_transitions.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/debouncer.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/pagination.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/floating_elements.dart';
import '../../../core/widgets/skeleton_loaders.dart';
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
  final _searchDebouncer = Debouncer(delay: const Duration(milliseconds: 250));
  String _debouncedQuery = '';
  String _activeChip = 'all';
  int _loadedCount = AppPagination.defaultWalletPageSize;

  @override
  void dispose() {
    _searchDebouncer.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _searchDebouncer.run(() {
      if (!mounted) return;
      final next = raw.trim().toLowerCase();
      if (next != _debouncedQuery) {
        setState(() {
          _debouncedQuery = next;
          _loadedCount = AppPagination.defaultWalletPageSize;
        });
      }
    });
  }

  void _clearSearch() {
    _searchDebouncer.cancel();
    _searchController.clear();
    setState(() {
      _debouncedQuery = '';
      _loadedCount = AppPagination.defaultWalletPageSize;
    });
  }

  List<WarrantyRecord> _applyFilters(List<WarrantyRecord> all) {
    final query = _debouncedQuery;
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

  void _refreshWallet() {
    final notifier = ref.read(walletLoadingProvider.notifier);
    notifier.setLoading(true);
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      notifier.setLoading(false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(mockAppProvider);
    final isLoading = ref.watch(walletLoadingProvider);
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final allWarranties = appState.warranties;
    final filtered = _applyFilters(allWarranties);
    final page = paginateItems<WarrantyRecord>(
      filtered,
      cursorOf: (w) => w.id,
      limit: _loadedCount,
    );
    final visible = page.items;
    final remaining = filtered.length - visible.length;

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
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.l,
                AppSpace.m,
                AppSpace.l,
                AppSpace.m,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: AppSizes.inputHeight,
                            decoration: AppDecorations.neuTile(palette),
                            child: TextField(
                              controller: _searchController,
                              onChanged: _onSearchChanged,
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
                                suffixIconConstraints: const BoxConstraints(
                                  minWidth: AppSizes.touchTarget,
                                  minHeight: AppSizes.inputHeight,
                                ),
                                suffixIcon: Visibility(
                                  visible: _debouncedQuery.isNotEmpty ||
                                      _searchController.text.isNotEmpty,
                                  maintainSize: true,
                                  maintainAnimation: true,
                                  maintainState: true,
                                  child: IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: AppStrings.close,
                                    onPressed: _clearSearch,
                                    icon: Icon(
                                      Icons.close_rounded,
                                      color: palette.textSecondary,
                                      size: AppSizes.iconDense,
                                    ),
                                  ),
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
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            minimumSize:
                                const Size(0, AppSizes.buttonDesktopHeight),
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
                              onTap: () => setState(() {
                                _activeChip = chip.$1;
                                _loadedCount =
                                    AppPagination.defaultWalletPageSize;
                              }),
                            ),
                            const SizedBox(width: AppSpace.s),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.l),
                    SizedBox(
                      height: AppSizes.touchTarget,
                      child: Row(
                        children: [
                          ClayAssetThumb(
                            assetPath: AppAssets.shield,
                            size: AppSizes.avatarSize,
                            fallbackIcon: Icons.verified_user_rounded,
                            fallbackColor: palette.primary,
                            fallbackBg: palette.primarySoft,
                            borderRadius: AppRadius.input,
                          ),
                          const SizedBox(width: AppSpace.s),
                          Expanded(
                            child: Text(
                              AppStrings.walletGreeting,
                              style: textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${filtered.length} warranties',
                            style: textTheme.bodySmall?.copyWith(
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: AppStrings.retry,
                            onPressed: isLoading ? null : _refreshWallet,
                            icon: Icon(
                              Icons.refresh_rounded,
                              size: AppSizes.iconDense,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isLoading)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.l,
                  0,
                  AppSpace.l,
                  AppSpace.l,
                ),
                sliver: WarrantyGridSkeleton(itemCount: 6),
              )
            else if (filtered.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
                sliver: SliverToBoxAdapter(
                  child: (_debouncedQuery.isNotEmpty || _activeChip != 'all')
                      ? EmptyState(
                          icon: Icons.search_off_rounded,
                          title: AppStrings.noMatchingWarrantiesTitle,
                          message: AppStrings.noMatchingWarrantiesBody,
                          actionLabel: AppStrings.clearFiltersAction,
                          onAction: () {
                            _searchDebouncer.cancel();
                            _searchController.clear();
                            setState(() {
                              _debouncedQuery = '';
                              _activeChip = 'all';
                              _loadedCount =
                                  AppPagination.defaultWalletPageSize;
                            });
                          },
                        )
                      : EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: AppStrings.previewEmptyTitle,
                          message: AppStrings.previewEmptyBody,
                          actionLabel: AppStrings.addWarrantyAction,
                          onAction: _openAddWarrantyDialog,
                        ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.l,
                  0,
                  AppSpace.l,
                  AppSpace.l,
                ),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.crossAxisExtent;
                    final int columns = width >= AppSizes.threeColBreakpoint
                        ? 3
                        : (width >= AppSizes.twoColBreakpoint ? 2 : 1);

                    if (columns == 1) {
                      return SliverList.separated(
                        itemCount: visible.length,
                        addAutomaticKeepAlives: false,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpace.l),
                        itemBuilder: (context, index) {
                          final warranty = visible[index];
                          return WarrantyCard(
                            warranty: warranty,
                            now: mockNowUtc,
                            onTap: () {
                              Navigator.of(context).push(
                                TrustTagPageRoute<void>(
                                  builder: (_) => WarrantyDetailScreen(
                                    warrantyId: warranty.id,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    }

                    return SliverGrid.builder(
                      itemCount: visible.length,
                      addAutomaticKeepAlives: false,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: AppSpace.l,
                        mainAxisSpacing: AppSpace.l,
                        mainAxisExtent: AppSizes.cardGridExtent,
                      ),
                      itemBuilder: (context, index) {
                        final warranty = visible[index];
                        return WarrantyCard(
                          warranty: warranty,
                          now: mockNowUtc,
                          onTap: () {
                            Navigator.of(context).push(
                              TrustTagPageRoute<void>(
                                builder: (_) => WarrantyDetailScreen(
                                  warrantyId: warranty.id,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            if (page.hasMore)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.l,
                  0,
                  AppSpace.l,
                  AppSpace.xl,
                ),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _loadedCount += AppPagination.defaultWalletPageSize;
                      }),
                      icon: const Icon(
                        Icons.expand_more_rounded,
                        size: AppSizes.iconDense,
                      ),
                      label: Text('Load more ($remaining left)'),
                    ),
                  ),
                ),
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

  Future<void> _save() async {
    final months = int.tryParse(_monthsController.text.trim()) ?? 12;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(mockAppProvider.notifier).addCustomerWarrantyLive(
            brand: _brandController.text,
            model: _modelController.text,
            category: 'air_conditioner',
            serialNumber: _serialController.text,
            purchaseOn: _dateController.text.trim(),
            warrantyMonths: months,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (err) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not save warranty: $err')),
      );
    }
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
