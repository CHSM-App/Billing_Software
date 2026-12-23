import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/file_export.dart';
import '../api.dart';
import '../services/printer_service.dart';
import '../services/table_qr_image.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../providers.dart';
import '../providers/open_drafts_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/tab_selectable.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/shell_app_bar.dart';
import '../widgets/skeletons.dart';
import 'home_screen.dart';

/// Side length (px) of a table tile on the floor plan. Used both to render the
/// tile and to bound dragging within the viewport, so the two never drift.
const double _kTableSize = 80;

// ── The floor's invisible grid ──────────────────────────────────────────────
// One table per cell, 16 px apart and 16 px in from the edge. A table can sit
// in ANY cell — the grid only stops tables landing between cells or on top of
// each other, which is what made hand-placed floors look messy.
const double _kGridOrigin = 16;
const double _kCell = _kTableSize + 16; // cell pitch

typedef _CellRC = (int col, int row);

_CellRC _cellOf(Offset p) => (
      math.max(0, ((p.dx - _kGridOrigin) / _kCell).round()),
      math.max(0, ((p.dy - _kGridOrigin) / _kCell).round()),
    );

Offset _offsetOf(_CellRC c) =>
    Offset(_kGridOrigin + c.$1 * _kCell, _kGridOrigin + c.$2 * _kCell);

/// The top-left of the grid cell nearest [p] (never off the canvas).
@visibleForTesting
Offset snapToCell(Offset p) => _offsetOf(_cellOf(p));

/// [p]'s cell, or — when a table already has it — the nearest free cell,
/// searched ring by ring around it.
@visibleForTesting
Offset nearestFreeCell(Offset p, Iterable<Offset> taken) {
  final used = {for (final t in taken) _cellOf(t)};
  final home = _cellOf(p);
  if (!used.contains(home)) return _offsetOf(home);
  for (var r = 1;; r++) {
    Offset? best;
    var bestD = double.infinity;
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        if (math.max(dx.abs(), dy.abs()) != r) continue; // the ring only
        final c = (home.$1 + dx, home.$2 + dy);
        if (c.$1 < 0 || c.$2 < 0 || used.contains(c)) continue;
        final o = _offsetOf(c);
        final d = (o - p).distanceSquared;
        if (d < bestD) {
          best = o;
          bestD = d;
        }
      }
    }
    if (best != null) return best;
  }
}

/// Every table on a cell of its own, as near to where it was saved as the
/// tables before it allow. Placed top-to-bottom, left-to-right (then by id),
/// so every device works out the same floor.
@visibleForTesting
Map<String, Offset> snapLayout(List<TableModel> tables) {
  final order = [...tables]..sort((a, b) {
      final y = a.floorY.compareTo(b.floorY);
      if (y != 0) return y;
      final x = a.floorX.compareTo(b.floorX);
      return x != 0 ? x : a.id.compareTo(b.id);
    });
  final out = <String, Offset>{};
  for (final t in order) {
    out[t.id] = nearestFreeCell(Offset(t.floorX, t.floorY), out.values);
  }
  return out;
}

/// Where a new table goes: the first free cell reading row by row, [cols]
/// cells to a row.
@visibleForTesting
Offset firstFreeCell(Iterable<Offset> taken, int cols) {
  final used = {for (final t in taken) _cellOf(t)};
  final n = cols < 1 ? 1 : cols;
  for (var i = 0;; i++) {
    final c = (i % n, i ~/ n);
    if (!used.contains(c)) return _offsetOf(c);
  }
}

/// Public surface the parent [OrdersScreen] uses to drive [TablesScreen] from
/// its shared FAB (via a GlobalKey), without exposing the private State type.
abstract class TablesScreenApi {
  void addTable();
}

class TablesScreen extends ConsumerStatefulWidget {
  /// When true, this screen is embedded inside the Orders tab's TabBarView:
  /// the parent [OrdersScreen] supplies the shared app bar and the "add table"
  /// FAB, so we render only the tables body/canvas here.
  final bool embedded;

  const TablesScreen({super.key, this.embedded = false});

  @override
  ConsumerState<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends ConsumerState<TablesScreen>
    implements TablesScreenApi {
  final Map<String, Offset> _dragOffsets = {};
  // The table under the finger: it follows the drag freely (no slide), and a
  // faint outline shows the cell it will land in.
  String? _draggingId;
  // Tables already saved onto the grid from this device (owner only), so an
  // off-grid floor is tidied once, not on every rebuild.
  final Set<String> _snapSaved = {};
  // The floor's visible width, for how many new-table cells fit in a row.
  double? _floorWidth;

  Color _tableColor(String status) {
    return switch (status) {
      'occupied' => AppColors.tableOccupied,
      'billed' => AppColors.tableBilled,
      _ => AppColors.tableEmpty,
    };
  }

  /// Maps the raw API status value to a localized display label.
  static String tableStatusLabel(AppLocalizations l10n, String status) {
    return switch (status) {
      'occupied' => l10n.tablesOccupied,
      'billed' => l10n.tablesBilled,
      _ => l10n.tablesEmpty,
    };
  }

  void _onTableTap(TableModel table) async {
    // Finalizing a table's bill frees it straight away, so every table opens
    // the same way. (A legacy 'billed' row has no active bill and opens empty.)
    // The cart is shared across all billing screens (retail Billing tab and
    // each table). Always start a table session from a clean cart: an empty
    // table opens empty; an occupied table's draft is loaded fresh below.
    ref.read(cartProvider.notifier).clear();

    // Retrieve from cache — populated when tables were last fetched.
    final cachedBill = ref
        .read(tablesProvider.notifier)
        .cachedBill(table.activeBillId);

    await Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 120),
        reverseTransitionDuration: const Duration(milliseconds: 120),
        pageBuilder: (_, __, ___) => HomeScreen(
          tableId: table.id,
          tableNumber: table.tableNumber,
          activeBillId: table.activeBillId,
          activeBillFuture: cachedBill != null
              ? Future.value(cachedBill)
              : table.activeBillId != null
                  ? getBill(table.activeBillId!)
                      .then<Bill?>((d) => Bill.fromJson(d))
                      .catchError((_) => null)
                  : null,
          // Occupied table → straight to its cart; an empty one opens on items.
          openCart: table.activeBillId != null,
        ),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );

    // Back from the table screen: clear the borrowed cart so a table draft's
    // items never leak into the standalone Billing tab (both share the same
    // cartProvider, and the Billing tab stays alive in the shell's
    // IndexedStack). This runs on every exit path — save, finalize, or back.
    if (!mounted) return;
    ref.read(cartProvider.notifier).clear();

    // We intentionally do NOT refresh tables here. Saving a draft pops this
    // screen immediately (optimistic) while the create/update commits in the
    // background; a refresh fired now would race that uncommitted write and
    // could momentarily flip the table back to empty. _saveDraft runs its own
    // refreshSilently() once the write commits, keeping the list correct.
  }

  Future<void> _addTable() async {
    final l10n = context.l10n;
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l10n.tablesAddTable),
        content: TextField(
          controller: ctrl,
          decoration:
              InputDecoration(labelText: l10n.tablesTableNumberLabel),
          autofocus: true,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.commonCancel)),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.commonAdd),
          ),
        ],
      ),
    );
    if (confirmed != true || ctrl.text.trim().isEmpty || !mounted) return;
    // The first free cell, as many to a row as fit the floor — every new table
    // used to land on (100, 100), on top of the last one.
    final tables = ref.read(tablesProvider).valueOrNull ?? const <TableModel>[];
    final layout = snapLayout(tables);
    final width = _floorWidth ?? MediaQuery.sizeOf(context).width;
    final spot = firstFreeCell(
        [for (final t in tables) _dragOffsets[t.id] ?? layout[t.id]!],
        ((width - _kGridOrigin) / _kCell).floor());
    try {
      await ref.read(tablesProvider.notifier).addTable({
        'table_number': ctrl.text.trim(),
        'floor_x': spot.dx,
        'floor_y': spot.dy,
      });
    } on ApiException catch (e) {
      _showSnack(e.message, isError: true);
    }
  }

  Future<void> _deleteTable(TableModel table) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l10n.tablesDeleteTitle),
        content: Text(l10n.tablesDeleteBody(table.tableNumber)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.commonDelete,
                style: const TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(tablesProvider.notifier).removeTable(table.id);
    } on ApiException catch (e) {
      _showSnack(e.message, isError: true);
    }
  }

  /// Owner long-press: table management options (QR + delete).
  void _showTableOptions(TableModel table) {
    final l10n = context.l10n;
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.space16),
              child: Text(l10n.tablesTableLabel(table.tableNumber),
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: Text(l10n.tablesShowQr),
              subtitle: Text(l10n.tablesShowQrSubtitle),
              onTap: () {
                Navigator.pop(context);
                _showQrDialog(table);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.error),
              title: Text(l10n.commonDelete,
                  style: const TextStyle(color: AppColors.error)),
              onTap: () {
                Navigator.pop(context);
                _deleteTable(table);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Shows the table's customer-ordering QR. Customers scan it to open the menu
  /// and order to this table. Owner can rotate it to invalidate an old sticker.
  void _showQrDialog(TableModel table) {
    final l10n = context.l10n;
    if (table.qrToken == null || table.qrToken!.isEmpty) {
      _showSnack(l10n.tablesQrNotReady, isError: true);
      return;
    }
    showDialog(
      context: context,
      builder: (dialogCtx) {
        // Read the freshest table (qrToken may change after a rotate).
        return Consumer(builder: (ctx, dialogRef, __) {
          final current = dialogRef.watch(tablesProvider).maybeWhen(
                data: (list) => list.firstWhere((t) => t.id == table.id,
                    orElse: () => table),
                orElse: () => table,
              );
          final url = tableOrderUrl(current.qrToken ?? table.qrToken!);
          return AlertDialog(
            title: Text(l10n.tablesQrTitle(table.tableNumber)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Preview matches exactly what shares/prints — QR with the
                  // table name in the centre.
                  FutureBuilder<Uint8List>(
                    future: TableQrImage.renderPng(
                        data: url, label: table.tableNumber, pixelSize: 440),
                    builder: (ctx, snap) {
                      if (!snap.hasData) {
                        return const SizedBox(
                          width: 220,
                          height: 220,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(AppSpacing.space8),
                        child: Image.memory(snap.data!, width: 220, height: 220),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.space12),
                  Text(l10n.tablesQrHint,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.space8),
                  SelectableText(url,
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpacing.space12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            _shareQr(url, table.tableNumber),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: Text(l10n.commonShare),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            _printQr(url, table.tableNumber),
                        icon: const Icon(Icons.print_outlined, size: 18),
                        label: Text(l10n.tablesPrintQr),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => _rotateQr(table.id),
                child: Text(l10n.tablesRotateQr,
                    style: const TextStyle(color: AppColors.error)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(l10n.commonClose),
              ),
            ],
          );
        });
      },
    );
  }

  Future<void> _rotateQr(String tableId) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l10n.tablesRotateQr),
        content: Text(l10n.tablesRotateQrBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.tablesRotateQr,
                style: const TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await rotateTableQr(tableId);
      ref.invalidate(tablesProvider);
      if (mounted) _showSnack(l10n.tablesQrRotated);
    } on ApiException catch (e) {
      _showSnack(e.message, isError: true);
    }
  }

  /// Share the table QR as a PNG via the system share sheet.
  Future<void> _shareQr(String url, String tableNumber) async {
    final l10n = context.l10n;
    try {
      final png = await TableQrImage.renderPng(
          data: url, label: tableNumber, pixelSize: 800);
      await shareFile(png, 'table_${tableNumber}_qr.png', 'image/png',
          text: l10n.tablesQrShareText(tableNumber));
    } catch (e) {
      if (mounted) _showSnack(l10n.tablesQrShareFailed, isError: true);
    }
  }

  /// Print the table QR to the connected thermal printer.
  Future<void> _printQr(String url, String tableNumber) async {
    final l10n = context.l10n;
    try {
      final image = await TableQrImage.render(
          data: url, label: tableNumber, pixelSize: 600);
      await PrinterService.instance.printQrImage(image);
      image.dispose();
      if (mounted) _showSnack(l10n.tablesQrPrinted);
    } on PrinterException catch (e) {
      if (mounted) _showSnack(e.message, isError: true);
    } catch (e) {
      if (mounted) _showSnack(l10n.tablesQrPrintFailed, isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : null,
    ));
  }

  /// Public entry point for the parent [OrdersScreen]'s shared FAB.
  @override
  void addTable() => _addTable();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final userRole = ref.watch(userRoleProvider);

    final body = _buildBody(userRole);

    // Embedded in the Orders tab: the parent provides the app bar + FAB, so
    // render just the body.
    if (widget.embedded) return body;

    return Scaffold(
      body: Column(children: [
        ShellAppBar(
          // Bottom-bar root tab: never show a back arrow (open dialogs would
          // otherwise flip Navigator.canPop() and reveal one).
          automaticallyImplyLeading: false,
          title: Text(l10n.tablesTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_outlined),
              onPressed: () => ref.invalidate(tablesProvider),
              tooltip: l10n.commonRefresh,
            ),
          ],
        ),
        Expanded(child: body),
      ]),
      floatingActionButton: userRole == 'owner'
          // Lifted clear of the floating glass nav bar.
          ? Padding(
              padding:
                  EdgeInsets.only(bottom: AppBottomNavBar.fabLift(context)),
              child: FloatingActionButton.extended(
              // Explicit tag: all tab screens live in the shell's IndexedStack
              // at once, so tag-less FABs would share the default hero tag and
              // collide ("multiple heroes share the same tag").
              heroTag: 'addTableFab',
              onPressed: _addTable,
              icon: const Icon(Icons.add),
              label: Text(l10n.tablesAddTable),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          )
          : null,
    );
  }

  Widget _buildBody(String userRole) {
    final l10n = context.l10n;
    final tablesAsync = ref.watch(tablesProvider);

    return tablesAsync.when(
      loading: () => const TablesSkeleton(),
      error: (e, _) => AppErrorWidget(
        error: e,
        onRetry: () => ref.invalidate(tablesProvider),
      ),
      data: (tables) {
        if (tables.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.table_restaurant_outlined,
                    size: 48, color: AppColors.textDisabled),
                const SizedBox(height: AppSpacing.space16),
                Text(l10n.tablesNoTablesYet,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: AppColors.textSecondary)),
                if (userRole == 'owner') ...[
                  const SizedBox(height: AppSpacing.space16),
                  ElevatedButton.icon(
                    onPressed: _addTable,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.tablesAddTable),
                  ),
                ],
              ],
            ),
          );
        }

        return _buildCanvas(tables, userRole);
      },
    );
  }

  Widget _buildCanvas(List<TableModel> tables, String userRole) {
    // The floor is a pan + pinch-zoom canvas (InteractiveViewer):
    //   - It expands toward the right and bottom as tables are placed, so the
    //     owner can lay out the room however they like.
    //   - One-finger drag on a table moves that table; one-finger drag on empty
    //     space pans the canvas; two-finger pinch zooms in/out.
    // Where every table sits: its own grid cell (see snapLayout). The table
    // being dragged follows the finger instead; a dropped one keeps its cell
    // in _dragOffsets until the server copy catches up.
    final layout = snapLayout(tables);
    Offset posOf(TableModel t) => _dragOffsets[t.id] ?? layout[t.id]!;

    // The owner's device saves tables that were off the grid (or stacked)
    // onto their cells, once. Other devices show the same snapped floor anyway.
    if (userRole == 'owner') {
      final off = [
        for (final t in tables)
          if (!_snapSaved.contains(t.id) &&
              layout[t.id] != Offset(t.floorX, t.floorY))
            t,
      ];
      if (off.isNotEmpty) {
        _snapSaved.addAll(off.map((t) => t.id));
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          final notifier = ref.read(tablesProvider.notifier);
          for (final t in off) {
            final p = layout[t.id]!;
            try {
              await notifier.updatePosition(t.id, p.dx, p.dy);
            } catch (_) {}
          }
        });
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        final viewportHeight = constraints.maxHeight;
        _floorWidth = viewportWidth;

        // Grow the canvas to fit the furthest table on each axis, plus a
        // viewport of headroom to the right and below for placing more tables.
        // Never smaller than the viewport itself.
        double maxRight = 0;
        double maxBottom = 0;
        for (final t in tables) {
          final o = posOf(t);
          if (o.dx + _kTableSize > maxRight) maxRight = o.dx + _kTableSize;
          if (o.dy + _kTableSize > maxBottom) maxBottom = o.dy + _kTableSize;
        }
        final canvasWidth =
            (maxRight + viewportWidth).clamp(viewportWidth, double.infinity);
        final canvasHeight =
            (maxBottom + viewportHeight).clamp(viewportHeight, double.infinity);

        // Served / ordered dish counts per table, from its open order — the
        // corner badge. The shell's realtime refresh keeps them live.
        final served = <String, (double, double)>{
          for (final b
              in ref.watch(openDraftsProvider).valueOrNull ?? const <Bill>[])
            if (b.tableId != null && b.items.isNotEmpty)
              b.tableId!: (
                b.items
                    .where((i) => i.kitchenStatus == 'delivered')
                    .fold(0.0, (s, i) => s + i.quantity),
                b.items.fold(0.0, (s, i) => s + i.quantity),
              ),
        };

        /// The cell [table] would land in if dropped at [at].
        Offset landing(TableModel table, Offset at) => nearestFreeCell(at, [
              for (final t in tables)
                if (t.id != table.id) posOf(t),
            ]);

        final dragging =
            tables.where((t) => t.id == _draggingId).firstOrNull;

        return InteractiveViewer(
          constrained: false,
          minScale: 0.5,
          maxScale: 3.0,
          boundaryMargin: const EdgeInsets.all(120),
          child: SizedBox(
            width: canvasWidth,
            height: canvasHeight,
            child: Stack(
              // The served badge pokes out past a table's corner; don't cut
              // it off for a table placed against the canvas edge.
              clipBehavior: Clip.none,
              children: [
                // The cell the dragged table will land in. The grid itself
                // stays invisible.
                if (dragging != null)
                  Builder(builder: (_) {
                    final cell = landing(dragging, posOf(dragging));
                    return Positioned(
                      left: cell.dx,
                      top: cell.dy,
                      child: IgnorePointer(
                        child: Container(
                          width: _kTableSize,
                          height: _kTableSize,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.06),
                            border: Border.all(
                                color:
                                    AppColors.primary.withValues(alpha: 0.4),
                                width: 1.5),
                            borderRadius:
                                BorderRadius.circular(AppRadius.medium),
                          ),
                        ),
                      ),
                    );
                  }),
                for (final table in tables)
                  _placedTable(table, posOf(table), userRole,
                      served[table.id], landing),
              ],
            ),
          ),
        );
      },
    );
  }

  /// One table on the floor. It slides into its cell when dropped (and when
  /// the floor is tidied); under the finger it follows the drag directly.
  Widget _placedTable(
      TableModel table,
      Offset offset,
      String userRole,
      (double, double)? served,
      Offset Function(TableModel, Offset) landing) {
    final color = _tableColor(table.status);
    final owner = userRole == 'owner';
    return AnimatedPositioned(
      key: ValueKey(table.id),
      left: offset.dx,
      top: offset.dy,
      duration: table.id == _draggingId ||
              MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      // Windows: Tab between tables, Enter selects one.
      child: TabSelectable(
        onSelect: () => _onTableTap(table),
        child: GestureDetector(
          onTap: () => _onTableTap(table),
          onLongPress: owner ? () => _showTableOptions(table) : null,
          // A one-finger pan starting on a table moves it. The GestureDetector
          // wins the gesture arena over the InteractiveViewer's pan, so the
          // canvas stays put while a table is being dragged. (Pinch-zoom uses
          // two pointers, so it never conflicts with this one-finger drag.)
          onPanStart: owner
              ? (_) => setState(() {
                    _draggingId = table.id;
                    _dragOffsets[table.id] = offset;
                  })
              : null,
          onPanUpdate: owner
              ? (details) {
                  setState(() {
                    final next =
                        (_dragOffsets[table.id] ?? offset) + details.delta;
                    _dragOffsets[table.id] = Offset(
                      next.dx.clamp(0.0, double.infinity),
                      next.dy.clamp(0.0, double.infinity),
                    );
                  });
                }
              : null,
          onPanEnd: owner ? (_) => _drop(table, landing) : null,
          onPanCancel: owner ? () => _drop(table, landing) : null,
          child: _TableWidget(table: table, color: color, served: served),
        ),
      ),
    );
  }

  /// Snap the dragged table into the free cell nearest where it was let go,
  /// and save that.
  Future<void> _drop(
      TableModel table, Offset Function(TableModel, Offset) landing) async {
    final at = _dragOffsets[table.id];
    if (_draggingId != table.id || at == null) return;
    final cell = landing(table, at);
    setState(() {
      _draggingId = null;
      _dragOffsets[table.id] = cell;
    });
    try {
      await ref
          .read(tablesProvider.notifier)
          .updatePosition(table.id, cell.dx, cell.dy);
    } catch (_) {}
  }
}

class _TableWidget extends StatelessWidget {
  final TableModel table;
  final Color color;

  /// (served, ordered) dishes on this table's open order; null = no order.
  final (double, double)? served;

  const _TableWidget({required this.table, required this.color, this.served});

  @override
  Widget build(BuildContext context) {
    final box = _box(context);
    if (served == null) return box;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        box,
        Positioned(
          top: -9,
          right: -9,
          child: _ServedBadge(
              served: served!.$1, total: served!.$2, color: color),
        ),
      ],
    );
  }

  Widget _box(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      width: _kTableSize,
      height: _kTableSize,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            table.tableNumber,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppFont.style(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _TablesScreenState.tableStatusLabel(l10n, table.status),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppFont.style(fontSize: 10, color: color),
          ),
        ],
      ),
    );
  }
}

/// Corner pill on a table with an open order: dishes served / dishes ordered.
/// It fills green from the left as dishes go out, and turns solid green with
/// a tick once everything has been served.
class _ServedBadge extends StatelessWidget {
  final double served;
  final double total;

  /// The table's status colour, for the outline while dishes are still due.
  final Color color;

  const _ServedBadge(
      {required this.served, required this.total, required this.color});

  @override
  Widget build(BuildContext context) {
    final done = served >= total;
    final p = total > 0 ? (served / total).clamp(0.0, 1.0) : 0.0;
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: done ? AppColors.success : null,
        // Hard-stop gradient: the served share as a green fill.
        gradient: done
            ? null
            : LinearGradient(
                colors: const [
                  AppColors.successLight,
                  AppColors.successLight,
                  AppColors.surface,
                  AppColors.surface,
                ],
                stops: [0, p, p, 1],
              ),
        border: Border.all(
            color: done ? AppColors.success : color, width: 1.5),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (done) ...[
            const Icon(Icons.check, size: 12, color: Colors.white),
            const SizedBox(width: 2),
          ],
          Text(
            '${formatQty(served)}/${formatQty(total)}',
            style: AppFont.style(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: done ? Colors.white : AppColors.textPrimary,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}
