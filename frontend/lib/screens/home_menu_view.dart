part of 'home_screen.dart';

/// Billing layout "Menu View" (Settings → Billing screen layout): majors down
/// the left; on the right the picked major's minor-category sections and item
/// rows — the very same table as Standard (_itemTable: rows, swipe, steppers,
/// qty box). The one difference: a sized item's +/− opens the size picker
/// instead of unfolding its size rows. Checkout is the same cart sheet / side
/// panel.
class _MenuViewPanel extends ConsumerStatefulWidget {
  final _HomeScreenState host;
  const _MenuViewPanel({required this.host});

  @override
  ConsumerState<_MenuViewPanel> createState() => _MenuViewPanelState();
}

class _MenuViewPanelState extends ConsumerState<_MenuViewPanel> {
  // The picked left-pane row: null = All, '' = Uncategorized.
  String? _major;
  // Each left-pane row's scroll offset, restored when the cashier comes back.
  final Map<String?, double> _offsets = {};

  _HomeScreenState get _host => widget.host;
  TextEditingController get _search => _host._searchController;
  ScrollController get _scroll => _host._itemsScrollCtrl;

  static String _majorOf(Item i) => i.majorCategory?.trim() ?? '';

  void _pick(String? major) {
    if (_search.text.trim().isNotEmpty) _search.clear();
    if (_scroll.hasClients) _offsets[_major] = _scroll.offset;
    setState(() => _major = major);
    // A row not opened before starts at the top.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo((_offsets[major] ?? 0)
          .clamp(0.0, _scroll.position.maxScrollExtent));
    });
  }

  Future<void> _plusSized(Item item) async {
    final v = await _host._pickScannedSize(item);
    if (v != null && mounted) await _host._addItemAsking(item, v);
  }

  Future<void> _minusSized(Item item) async {
    final lines = [
      for (final e in ref.read(cartProvider)) if (e.item.id == item.id) e
    ];
    if (lines.isEmpty) return;
    final cart = ref.read(cartProvider.notifier);
    // Only one size on the bill: no picker needed.
    if (lines.length == 1) return cart.changeQty(lines.single.key, -1);
    final v = await _host._pickScannedSize(item);
    if (v != null) cart.changeQty(CartNotifier.keyFor(item.id, v.id), -1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final itemsAsync = ref.watch(itemsProvider);
    final cart = ref.watch(cartProvider);
    final cats = ref.watch(categoriesProvider).valueOrNull ?? const <String>[];
    final majors =
        ref.watch(majorCategoryOrderProvider).valueOrNull ?? const <String>[];
    final searching = _search.text.trim().isNotEmpty;
    final wide = MediaQuery.sizeOf(context).width >= 720;

    final searchRow = Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.space8, AppSpacing.space8,
          AppSpacing.space8, AppSpacing.space4),
      child: Row(children: [
        Expanded(
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: _search,
              onSubmitted: _host._onSearchSubmitted,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: l10n.menuViewSearch,
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 10),
                prefixIcon: const Icon(Icons.search, size: 18),
                prefixIconConstraints: const BoxConstraints(minWidth: 36),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.space4),
        TextButton(
          onPressed: () {
            _search.clear();
            FocusScope.of(context).unfocus();
          },
          child: Text(l10n.menuViewClear,
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
    );

    final body = itemsAsync.when(
      loading: () => const BillingSkeleton(),
      error: (e, _) => NoInternetWidget(
          onRetry: _host._retryItems, detail: 'Item list failed: $e'),
      data: (allItems) {
        final hasUncategorized =
            allItems.any((i) => i.isActive && _majorOf(i).isEmpty);
        final rows = <String?>[null, ...majors, if (hasUncategorized) ''];
        // A picked major that has since vanished falls back to All.
        final picked = rows.contains(_major) ? _major : null;
        // Search ignores the picked major — it looks across the whole menu.
        final matched = _host._filteredItems(allItems);
        final shown = searching || picked == null
            ? matched
            : matched.where((i) => _majorOf(i) == picked).toList();

        final List<_MajorSection> tree;
        if (searching || picked == null) {
          tree = _host._groupByMajor(shown, cats, majors);
        } else {
          // One major picked: its minor-category sections with no major bar
          // above them (the left pane already says which major this is).
          final subs = _host._groupByCategory(shown, cats, null);
          tree = [
            _MajorSection.flat(subs.length == 1 && subs.first.category.isEmpty
                ? [_CategorySection('', shown, expanded: true, headerless: true)]
                : subs)
          ];
        }
        // The host's fold/scroll handlers read the rendered tree.
        _host._tree = tree;

        final left = ColoredBox(
          color: AppColors.surfaceVariant,
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final c = rows[i];
              final sel = c == picked;
              final label = c == null
                  ? l10n.menuViewAll
                  : c.isEmpty
                      ? l10n.menuViewUncategorized
                      : c;
              return Material(
                color: sel ? AppColors.primary : Colors.transparent,
                child: InkWell(
                  onTap: () => _pick(c),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.space8, vertical: 14),
                    decoration: const BoxDecoration(
                      border:
                          Border(bottom: BorderSide(color: AppColors.border)),
                    ),
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                        color: sel ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );

        final Widget right = shown.isEmpty
            ? EmptyState(
                icon: searching
                    ? Icons.search_off_outlined
                    : Icons.inventory_2_outlined,
                message: searching
                    ? l10n.menuViewNoResults
                    : l10n.menuViewNoItemsInCategory)
            : LayoutBuilder(builder: (context, box) {
                _host._twoColumns = box.maxWidth >= 720;
                return _host._itemTable(
                    tree, cart, const AlwaysScrollableScrollPhysics(),
                    onVariantAdd: _plusSized, onVariantRemove: _minusSized);
              });

        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 27, child: left),
          const VerticalDivider(width: 1, color: AppColors.border),
          Expanded(flex: 73, child: right),
        ]);
      },
    );

    return Column(children: [
      searchRow,
      const Divider(height: 1, color: AppColors.border),
      Expanded(child: body),
      // Wide screens already show the bill beside the items.
      if (!wide) _bottomBar(l10n),
    ]);
  }

  Widget _bottomBar(AppLocalizations l10n) {
    final count = ref.watch(cartItemCountProvider);
    final total = ref.watch(cartTotalProvider);
    // Clear of the floating nav bar while it shows, of the system inset when
    // scrolling has hidden it — as the Standard layout's park/cart row.
    return ValueListenableBuilder<bool>(
      valueListenable: AppBottomNavBar.shown,
      builder: (context, navShown, _) => Container(
        padding: EdgeInsets.fromLTRB(
            AppSpacing.space16,
            AppSpacing.space8,
            AppSpacing.space16,
            AppSpacing.space8 +
                (navShown
                    ? MediaQuery.paddingOf(context).bottom
                    : MediaQuery.viewPaddingOf(context).bottom)),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.billingOrderItemCount(count),
                    style: Theme.of(context).textTheme.bodySmall),
                Text('₹${total.toStringAsFixed(2)}',
                    style: AppFont.style(
                        fontWeight: FontWeight.w700, fontSize: 18)),
              ],
            ),
          ),
          // Where an added item lands (see _HomeScreenState._flyToCart).
          ScaleTransition(
            key: _host._cartTargetKey,
            scale: _host._cartBumpScale,
            child: FilledButton(
              onPressed: count == 0 ? null : _host._openCartSheet,
              child: Text(l10n.menuViewCheckout),
            ),
          ),
        ]),
      ),
    );
  }
}
