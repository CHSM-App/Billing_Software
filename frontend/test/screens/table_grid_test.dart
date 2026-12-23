import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/models/models.dart';
import 'package:Vittam/providers/open_drafts_provider.dart';
import 'package:Vittam/providers/session_provider.dart';
import 'package:Vittam/providers/tables_provider.dart';
import 'package:Vittam/screens/tables_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The tables floor's invisible grid: 96 px cells (an 80 px table + 16 px
/// gap) from a 16 px edge. Tables sit in any cell, never between or on top of
/// each other.
void main() {
  // Cell (col, row) → its top-left.
  Offset cell(int c, int r) => Offset(16.0 + c * 96, 16.0 + r * 96);

  TableModel t(String id, double x, double y,
          {String n = '1', String? qr = 'qr-x'}) =>
      TableModel(
          id: id, businessId: 'b', tableNumber: n,
          floorX: x, floorY: y, status: 'empty', qrToken: qr);

  group('snapToCell', () {
    test('rounds to the nearest cell', () {
      expect(snapToCell(const Offset(16, 16)), cell(0, 0));
      expect(snapToCell(const Offset(100, 100)), cell(1, 1)); // the old default
      expect(snapToCell(const Offset(63, 64)), cell0or1(63, 64));
      expect(snapToCell(const Offset(300, 20)), cell(3, 0));
    });

    test('never off the canvas', () {
      expect(snapToCell(const Offset(-500, -3)), cell(0, 0));
    });
  });

  group('nearestFreeCell', () {
    test('its own cell when free', () {
      expect(nearestFreeCell(const Offset(110, 110), const []), cell(1, 1));
    });

    test('taken: the nearest free neighbour', () {
      // Just right of the taken cell's centre → the cell to its right.
      expect(nearestFreeCell(const Offset(140, 112), [cell(1, 1)]), cell(2, 1));
      // Just below → the cell below.
      expect(nearestFreeCell(const Offset(112, 140), [cell(1, 1)]), cell(1, 2));
    });

    test('a corner cell taken never spills off the canvas', () {
      final p = nearestFreeCell(const Offset(0, 0), [cell(0, 0)]);
      expect(p.dx, greaterThanOrEqualTo(16));
      expect(p.dy, greaterThanOrEqualTo(16));
      expect(p, anyOf(cell(1, 0), cell(0, 1)));
    });

    test('a packed neighbourhood: the next ring out', () {
      final taken = [
        for (var c = 0; c < 3; c++)
          for (var r = 0; r < 3; r++) cell(c, r),
      ];
      final p = nearestFreeCell(cell(1, 1), taken);
      expect(taken, isNot(contains(p)));
      expect((p - cell(1, 1)).distance, lessThanOrEqualTo(96 * 2 * 1.5));
    });

    test('slightly off-grid takers still count as their cell', () {
      expect(nearestFreeCell(cell(1, 1), [const Offset(115, 109)]),
          isNot(cell(1, 1)));
    });
  });

  group('snapLayout', () {
    test('tables stacked on one spot spread to distinct cells', () {
      final layout = snapLayout([
        t('a', 100, 100),
        t('b', 100, 100),
        t('c', 100, 100),
      ]);
      expect(layout.values.toSet(), hasLength(3));
      expect(layout['a'], cell(1, 1)); // first by id keeps the spot
    });

    test('an already tidy floor is left exactly as it is', () {
      final tidy = [t('a', 16, 16), t('b', 112, 16), t('c', 16, 112)];
      final layout = snapLayout(tidy);
      for (final x in tidy) {
        expect(layout[x.id], Offset(x.floorX, x.floorY));
      }
    });

    test('the same floor comes out the same whatever order it arrives in', () {
      final tables = [t('a', 100, 100), t('b', 101, 99), t('c', 300, 40)];
      expect(snapLayout(tables), snapLayout(tables.reversed.toList()));
    });
  });

  group('firstFreeCell', () {
    test('reading order: along the row, then the next row', () {
      expect(firstFreeCell(const [], 3), cell(0, 0));
      expect(firstFreeCell([cell(0, 0), cell(1, 0)], 3), cell(2, 0));
      expect(firstFreeCell([cell(0, 0), cell(1, 0), cell(2, 0)], 3), cell(0, 1));
    });

    test('fills a gap first', () {
      expect(firstFreeCell([cell(0, 0), cell(2, 0)], 3), cell(1, 0));
    });

    test('a screen too narrow for one cell still gets a column', () {
      expect(firstFreeCell([cell(0, 0)], 0), cell(0, 1));
    });
  });

  group('tables screen', () {
    Future<_Tables> open(WidgetTester tester, List<TableModel> tables,
        {String role = 'owner'}) async {
      final notifier = _Tables(tables);
      tester.view.physicalSize = const Size(500, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          tablesProvider.overrideWith(() => notifier),
          openDraftsProvider.overrideWith(() => _Drafts()),
          userRoleProvider.overrideWithValue(role),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TablesScreen(embedded: true)),
        ),
      ));
      await tester.pumpAndSettle();
      return notifier;
    }

    Offset topLeft(WidgetTester tester, String n) => tester.getTopLeft(find
        .ancestor(of: find.text(n), matching: find.byType(Container))
        .first);

    testWidgets("the owner's device tidies an off-grid floor, once",
        (tester) async {
      final n = await open(tester, [
        t('a', 100, 100, n: 'T1'),
        t('b', 100, 100, n: 'T2'), // stacked on T1
        t('c', 16, 16, n: 'T3'), // already on the grid
      ]);
      expect(n.moves.keys, unorderedEquals(['a', 'b']));
      expect(n.moves['a'], cell(1, 1));
      expect(n.moves['b'], isNot(cell(1, 1)));
      // On screen, no two tables share a spot.
      expect(topLeft(tester, 'T1'), isNot(topLeft(tester, 'T2')));
      // Rebuilds do not save again.
      n.moves.clear();
      await tester.pump(const Duration(seconds: 1));
      expect(n.moves, isEmpty);
    });

    testWidgets('other roles see the tidy floor but save nothing',
        (tester) async {
      final n = await open(tester,
          [t('a', 100, 100, n: 'T1'), t('b', 100, 100, n: 'T2')],
          role: 'cashier');
      expect(n.moves, isEmpty);
      expect(topLeft(tester, 'T1'), isNot(topLeft(tester, 'T2')));
    });

    testWidgets('a dropped table snaps into the nearest free cell and is saved',
        (tester) async {
      final n = await open(tester, [
        t('a', 16, 16, n: 'T1'),
        t('b', 112, 16, n: 'T2'),
      ]);
      // Drag T1 most of the way onto T2's cell: it lands beside it instead.
      final g = await tester.startGesture(tester.getCenter(find.text('T1')));
      await g.moveBy(const Offset(20, 0));
      await g.moveBy(const Offset(70, 10));
      await tester.pump();
      // The landing outline shows while dragging.
      expect(
          find.byWidgetPredicate((w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).border != null &&
              w.constraints?.maxWidth == 80 &&
              w.child == null),
          findsOneWidget);
      await g.up();
      await tester.pumpAndSettle();
      final landed = n.moves['a']!;
      expect(landed, isNot(cell(1, 0))); // not on T2
      expect(snapToCell(landed), landed); // exactly on a cell
      expect(topLeft(tester, 'T1'), landed);
    });

    testWidgets('only the owner can drag tables', (tester) async {
      final n = await open(tester, [t('a', 16, 16, n: 'T1')], role: 'cashier');
      await tester.drag(find.text('T1'), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(n.moves, isEmpty);
    });
  });
}

/// Which cell (0 or 1 on each axis) a point near the boundary rounds to.
Offset cell0or1(double x, double y) =>
    Offset(16.0 + ((x - 16) / 96).round() * 96, 16.0 + ((y - 16) / 96).round() * 96);

class _Tables extends TablesNotifier {
  _Tables(this.initial);
  final List<TableModel> initial;
  final Map<String, Offset> moves = {};

  @override
  Future<List<TableModel>> build() async => initial;

  @override
  Future<void> updatePosition(String id, double x, double y) async {
    moves[id] = Offset(x, y);
    // As the real notifier does after the server save.
    state = AsyncData([
      for (final t in state.value!)
        t.id == id
            ? TableModel(
                id: t.id, businessId: t.businessId, tableNumber: t.tableNumber,
                floorX: x, floorY: y, status: t.status,
                activeBillId: t.activeBillId, qrToken: t.qrToken)
            : t,
    ]);
  }
}

class _Drafts extends OpenDraftsNotifier {
  @override
  Future<List<Bill>> build() async => [];
}
