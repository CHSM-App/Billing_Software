import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/models/models.dart';
import 'package:Vittam/providers/cart_provider.dart';
import 'package:Vittam/providers/connectivity_provider.dart';
import 'package:Vittam/providers/items_provider.dart';
import 'package:Vittam/providers/session_provider.dart';
import 'package:Vittam/providers/tables_provider.dart';
import 'package:Vittam/screens/home_screen.dart';
import 'package:Vittam/theme/app_theme.dart';
import 'package:Vittam/widgets/app_widgets.dart';
import 'package:Vittam/widgets/shell_app_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Billing page says what kind of order it holds: the app bar title swaps
/// the business name for "Table N" / "Take away" plus the order no (in red),
/// the phone cart sheet has a back arrow and a table picker, and a missing
/// payment mode gets a red outline, a buzz and a shake; its blank choice
/// reads "Select".
void main() {
  const shop = 'Sai Cafe';

  Item item(int i) => Item(
      id: 'it$i', businessId: 'b', name: 'Item $i', price: 10, isActive: true);

  TableModel table(String id, String n,
          {String status = 'empty', String? bill}) =>
      TableModel(
          id: id,
          businessId: 'b',
          tableNumber: n,
          floorX: 0,
          floorY: 0,
          status: status,
          activeBillId: bill);

  Bill draft({int? orderNo, String? tableId, String? tableNumber}) => Bill(
        id: 'd1',
        businessId: 'b',
        billNumber: 'DRAFT-1',
        orderNo: orderNo,
        tableId: tableId,
        tableNumber: tableNumber,
        subtotal: 10,
        taxAmount: 0,
        total: 10,
        paymentMode: 'cash',
        status: 'draft',
        createdByUserId: 'u',
        createdAt: DateTime(2026, 12, 23),
        items: [
          BillItem(
              id: 'l0',
              billId: 'd1',
              itemId: 'it0',
              itemName: 'Item 0',
              quantity: 1,
              unitPrice: 10,
              lineTotal: 10),
        ],
      );

  /// A phone-sized Billing page. [screen] defaults to the root Billing tab.
  Future<void> pump(WidgetTester tester,
      {HomeScreen screen = const HomeScreen(),
      String type = 'restaurant_with_tables',
      List<TableModel> tables = const [],
      bool online = true}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        itemsProvider.overrideWith(() => _Items()),
        businessNameProvider.overrideWithValue(shop),
        businessTypeProvider.overrideWithValue(type),
        userRoleProvider.overrideWithValue('owner'),
        tablesProvider.overrideWith(() => _Tables(tables)),
        connectivityProvider.overrideWith(() => _Conn(online)),
      ],
      child: MaterialApp(
        theme: buildAppTheme('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ));
    await settle(tester);
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));

  /// The app bar title's text (one Text.rich, possibly mid-swap).
  Finder title(String text) => find.descendant(
      of: find.byType(ShellAppBar), matching: find.text(text, findRichText: true));

  Future<void> addToCart(WidgetTester tester) async {
    container(tester).read(cartProvider.notifier).addItem(item(0));
    await settle(tester);
  }

  Future<void> openCart(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.shopping_cart_outlined));
    await settle(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
  }

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byType(BottomSheet), matching: f);

  // The table picker, not the payment-mode field (which has its own
  // DropdownButton inside): the only dropdown offering "Take away".
  final tablePicker = find.byWidgetPredicate((w) =>
      w is DropdownButton<String> &&
      (w.items ?? const []).any((i) => i.child is Text && (i.child as Text).data == 'Take away'));
  // Any seat picker — a seated order's offers tables only, no "Take away".
  final seatPicker = find.byWidgetPredicate((w) =>
      w is DropdownButton<String> &&
      (w.items ?? const []).any((i) =>
          i.child is Text &&
          ((i.child as Text).data == 'Take away' ||
              ((i.child as Text).data ?? '').startsWith('Table '))));

  group('app bar title', () {
    testWidgets('no order yet: the business name', (tester) async {
      await pump(tester);
      expect(title(shop), findsOneWidget);
      expect(title('Take away'), findsNothing);
    });

    testWidgets('the first item swaps it for "Take away", animated',
        (tester) async {
      await pump(tester);
      container(tester).read(cartProvider.notifier).addItem(item(0));
      await tester.pump(); // the swap starts
      await tester.pump(const Duration(milliseconds: 100));
      // Mid-swap both are on screen: one sliding out, one in.
      expect(title(shop), findsOneWidget);
      expect(title('Take away'), findsOneWidget);
      expect(find.descendant(
              of: find.byType(ShellAppBar), matching: find.byType(FadeTransition)),
          findsWidgets);
      await settle(tester);
      expect(title(shop), findsNothing);
      expect(title('Take away'), findsOneWidget);
    });

    testWidgets('emptying the cart brings the business name back',
        (tester) async {
      await pump(tester);
      await addToCart(tester);
      container(tester).read(cartProvider.notifier).clear();
      await settle(tester);
      expect(title(shop), findsOneWidget);
    });

    testWidgets('a saved open order shows its order no, in red',
        (tester) async {
      await pump(tester,
          type: 'retail',
          screen: HomeScreen(
              activeBillId: 'd1',
              activeBillFuture: Future.value(draft(orderNo: 12))));
      expect(title('Take away · Order #12'), findsOneWidget);
      final rich = tester.widget<RichText>(title('Take away · Order #12'));
      TextSpan? no;
      rich.text.visitChildren((s) {
        if (s is TextSpan && (s.text ?? '').contains('#12')) no = s;
        return no == null;
      });
      expect(no!.style!.color, AppColors.error);
      expect(no!.style!.fontWeight, FontWeight.w800);
      // The order type itself keeps the title's colour.
      TextSpan? type;
      rich.text.visitChildren((s) {
        if (s is TextSpan && s.text == 'Take away') type = s;
        return type == null;
      });
      expect(type!.style?.color, isNot(AppColors.error));
    });

    testWidgets('a table order: "Table 5 · Order #12"', (tester) async {
      await pump(tester,
          screen: HomeScreen(
              tableId: 't5',
              tableNumber: '5',
              activeBillId: 'd1',
              activeBillFuture: Future.value(
                  draft(orderNo: 12, tableId: 't5', tableNumber: '5'))));
      expect(title('Table 5 · Order #12'), findsOneWidget);
      expect(title(shop), findsNothing);
    });

    // The order label sits in a tinted capsule; the business name does not.
    Finder capsule() => find.descendant(
        of: find.byType(ShellAppBar),
        matching: find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is ShapeDecoration &&
            (w.decoration as ShapeDecoration).shape is StadiumBorder));

    testWidgets('a table order sits in a capsule with a table icon',
        (tester) async {
      await pump(tester,
          screen: HomeScreen(
              tableId: 't5',
              tableNumber: '5',
              activeBillId: 'd1',
              activeBillFuture: Future.value(
                  draft(orderNo: 12, tableId: 't5', tableNumber: '5'))));
      expect(capsule(), findsOneWidget);
      expect(
          find.descendant(
              of: capsule(),
              matching: find.text('Table 5 · Order #12', findRichText: true)),
          findsOneWidget);
      expect(
          find.descendant(
              of: capsule(),
              matching: find.byIcon(Icons.table_restaurant_outlined)),
          findsOneWidget);
      final deco = tester.widget<Container>(capsule()).decoration!
          as ShapeDecoration;
      expect(deco.color, AppColors.primaryLight);
    });

    testWidgets('take away gets a takeaway icon in its capsule',
        (tester) async {
      await pump(tester);
      await addToCart(tester);
      expect(
          find.descendant(
              of: capsule(),
              matching: find.byIcon(Icons.takeout_dining_outlined)),
          findsOneWidget);
      expect(find.descendant(of: capsule(), matching: find.text('Take away',
          findRichText: true)), findsOneWidget);
    });

    testWidgets('no order open: the business name, no capsule',
        (tester) async {
      await pump(tester);
      expect(title(shop), findsOneWidget);
      expect(capsule(), findsNothing);
    });

    testWidgets('a new table order (not saved yet) has no order no',
        (tester) async {
      await pump(tester,
          screen: const HomeScreen(tableId: 't5', tableNumber: '5'));
      expect(title('Table 5'), findsOneWidget);
      expect(find.textContaining('Order #', findRichText: true), findsNothing);
    });

    testWidgets('a quotation is not an order: no order no', (tester) async {
      final quote = Quotation(
          id: 'q1',
          number: 'Q-1',
          total: 10,
          createdAt: DateTime(2026, 12, 23),
          bill: draft(orderNo: 99));
      await pump(tester, type: 'retail', screen: HomeScreen(quotation: quote));
      expect(find.textContaining('#99', findRichText: true), findsNothing);
    });
  });

  group('cart sheet header', () {
    testWidgets('no "Add more items" button: the ⌄ button is the way back',
        (tester) async {
      await pump(tester);
      await addToCart(tester);
      await openCart(tester);
      expect(inSheet(find.text('Add more items')), findsNothing);
      expect(inSheet(find.byIcon(Icons.keyboard_arrow_down_rounded)),
          findsOneWidget);
    });

    testWidgets('the round ⌄ button closes the cart too', (tester) async {
      await pump(tester);
      await addToCart(tester);
      await openCart(tester);
      await tester.tap(inSheet(find.byIcon(Icons.keyboard_arrow_down_rounded)));
      await settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('the order bar: title, "Order #12 · 1 item", actions',
        (tester) async {
      await pump(tester,
          type: 'retail',
          screen: HomeScreen(
              activeBillId: 'd1',
              openCart: true,
              activeBillFuture: Future.value(draft(orderNo: 12))));
      expect(inSheet(find.text('Take away')), findsOneWidget);
      expect(inSheet(find.text('Order #12 · 1 item')), findsOneWidget);
      expect(inSheet(find.byIcon(Icons.visibility_outlined)), findsOneWidget);
      expect(inSheet(find.byIcon(Icons.delete_outline)), findsOneWidget);
      // The old item-count chip is gone from the sheet (the subtitle says it).
      expect(inSheet(find.text('1 item')), findsNothing);
    });

    testWidgets('a new order has no order no yet: just the item count',
        (tester) async {
      await pump(tester, type: 'retail');
      await addToCart(tester);
      await openCart(tester);
      expect(inSheet(find.text('1 item')), findsOneWidget);
      expect(inSheet(find.textContaining('Order #')), findsNothing);
    });

    testWidgets('new order: defaults to "Take away", lists only free tables',
        (tester) async {
      await pump(tester, tables: [
        table('t1', '1'),
        table('t2', '2', status: 'occupied', bill: 'x'),
        table('t3', '3'),
        // A legacy 'billed' row with an order still on it is not free.
        table('t4', '4', status: 'billed', bill: 'y'),
      ]);
      await addToCart(tester);
      await openCart(tester);
      final picker = inSheet(tablePicker);
      expect(picker, findsOneWidget);
      expect(tester.widget<DropdownButton<String>>(picker).value, '');
      expect(inSheet(find.text('Take away')), findsOneWidget);

      await tester.tap(picker);
      await settle(tester);
      expect(find.text('Table 1'), findsWidgets);
      expect(find.text('Table 3'), findsWidgets);
      expect(find.text('Table 2'), findsNothing);
      expect(find.text('Table 4'), findsNothing);
    });

    testWidgets('picking a table re-labels the order', (tester) async {
      await pump(tester, tables: [table('t1', '1'), table('t3', '3')]);
      await addToCart(tester);
      await openCart(tester);
      await tester.tap(inSheet(tablePicker));
      await settle(tester);
      await tester.tap(find.text('Table 3').last);
      await settle(tester);
      expect(
          tester
              .widget<DropdownButton<String>>(
                  inSheet(tablePicker))
              .value,
          't3');
      // Close the sheet: the app bar now says which table.
      await tester.tap(inSheet(find.byIcon(Icons.keyboard_arrow_down_rounded)));
      await settle(tester);
      expect(title('Table 3'), findsOneWidget);
    });

    // A saved order can move (online): its own spot first, then the free
    // tables — and once seated, no way back to "Take away".
    HomeScreen seated() => HomeScreen(
        tableId: 't5',
        tableNumber: '5',
        activeBillId: 'd1',
        openCart: true,
        activeBillFuture: Future.value(
            draft(orderNo: 12, tableId: 't5', tableNumber: '5')));
    final seatTables = [
      table('t1', '1'),
      table('t2', '2', status: 'occupied', bill: 'x'),
      table('t5', '5', status: 'occupied', bill: 'd1'),
    ];
    List<String> choices(WidgetTester tester) => [
          for (final i in tester
              .widget<DropdownButton<String>>(inSheet(seatPicker))
              .items!)
            (i.child as Text).data!,
        ];

    testWidgets('a table order online: move to a free table, not back to take away',
        (tester) async {
      await pump(tester, tables: seatTables, screen: seated());
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
          tester.widget<DropdownButton<String>>(inSheet(seatPicker)).value, 't5');
      expect(choices(tester), ['Table 5', 'Table 1']);
    });

    testWidgets('a saved take-away order online can be seated at a free table',
        (tester) async {
      await pump(tester,
          tables: seatTables,
          screen: HomeScreen(
              activeBillId: 'd1',
              openCart: true,
              activeBillFuture: Future.value(draft(orderNo: 12))));
      expect(choices(tester), ['Take away', 'Table 1']);
    });

    testWidgets('offline, a saved order cannot move: its table, locked',
        (tester) async {
      await pump(tester, tables: seatTables, screen: seated(), online: false);
      expect(inSheet(seatPicker), findsNothing);
      expect(inSheet(find.text('Table 5')), findsOneWidget);
    });

    testWidgets('a shop (no tables) gets no table picker', (tester) async {
      await pump(tester, type: 'retail', tables: [table('t1', '1')]);
      await addToCart(tester);
      await openCart(tester);
      expect(inSheet(tablePicker), findsNothing);
      expect(inSheet(find.byIcon(Icons.keyboard_arrow_down_rounded)), findsOneWidget);
    });

    testWidgets('a restaurant whose tables list is empty gets no picker',
        (tester) async {
      await pump(tester);
      await addToCart(tester);
      await openCart(tester);
      expect(inSheet(tablePicker), findsNothing);
    });
  });

  group('add-to-cart feedback', () {
    // Swipe a row right — how a row adds (the pointer-down marks where the
    // add came from). Stops as soon as the item is in the cart.
    Future<void> swipeAdd(WidgetTester tester) async {
      await tester.drag(find.text('Item 0'), const Offset(200, 0));
      for (var i = 0;
          i < 20 && container(tester).read(cartProvider).isEmpty;
          i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump(); // the flight starts after the frame
    }

    // The dot that flies into the cart.
    final dot = find.byWidgetPredicate((w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).shape == BoxShape.circle &&
        (w.decoration as BoxDecoration).color == AppColors.primary);
    // The cart button's pop: the only ScaleTransition keyed as the target.
    double bump(WidgetTester tester) => tester
        .widget<ScaleTransition>(find.byWidgetPredicate(
            (w) => w is ScaleTransition && w.key is GlobalKey))
        .scale
        .value;

    testWidgets('tapping an item: a dot flies to the cart, which pops',
        (tester) async {
      await pump(tester);
      await swipeAdd(tester);
      expect(container(tester).read(cartProvider), hasLength(1));
      expect(dot, findsOneWidget);
      final start = tester.getCenter(dot);
      await tester.pump(const Duration(milliseconds: 200));
      // On its way to the cart button, and shrinking.
      final cart = tester.getCenter(find.byIcon(Icons.shopping_cart_outlined));
      expect((tester.getCenter(dot) - cart).distance,
          lessThan((start - cart).distance));
      expect(tester.getSize(dot).width, lessThan(26));
      // Quick: gone after 380 ms, and the cart button pops.
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 60));
      expect(dot, findsNothing);
      expect(bump(tester), greaterThan(1.0));
      await tester.pump(const Duration(milliseconds: 300));
      expect(bump(tester), 1.0);
    });

    testWidgets('an add with no tap on the list (a scan): just the pop',
        (tester) async {
      await pump(tester);
      await addToCart(tester); // first add makes the button appear
      container(tester).read(cartProvider.notifier).addItem(item(0));
      await tester.pump(); // the pop starts after the frame
      await tester.pump(); // its first tick only marks the start
      await tester.pump(const Duration(milliseconds: 60));
      expect(dot, findsNothing);
      expect(bump(tester), greaterThan(1.0));
    });

    testWidgets('reduced motion: the item is added, nothing flies',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pump(tester);
      await swipeAdd(tester);
      expect(container(tester).read(cartProvider), hasLength(1));
      for (var i = 0; i < 5; i++) {
        expect(dot, findsNothing);
        await tester.pump(const Duration(milliseconds: 80));
      }
      // (Flutter itself shortens the pop ~20x under reduced motion.)
      expect(bump(tester), 1.0);
    });

    testWidgets('opening a held order is not an add: no flight, no pop',
        (tester) async {
      await pump(tester,
          type: 'retail',
          screen: HomeScreen(
              activeBillId: 'd1',
              activeBillFuture: Future.value(draft(orderNo: 12))));
      expect(container(tester).read(cartProvider), hasLength(1));
      expect(dot, findsNothing);
      expect(bump(tester), 1.0);
    });

    testWidgets('Windows: no flight, no pop (phones only)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pump(tester);
      await addToCart(tester); // the cart button appears
      final before = container(tester).read(cartProvider).single.quantity;
      await tester.drag(find.text('Item 0'), const Offset(200, 0));
      // Watch every frame while the swipe lands and after: nothing flies,
      // nothing pops.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(dot, findsNothing);
        expect(bump(tester), 1.0);
      }
      expect(container(tester).read(cartProvider).single.quantity, before + 1);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('a wide screen: no flight, no pop', (tester) async {
      await pump(tester);
      tester.view.physicalSize = const Size(1200, 844);
      await tester.pump();
      container(tester).read(cartProvider.notifier).addItem(item(0));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        expect(dot, findsNothing);
      }
      // No cart button on a wide screen — and nothing pops on the panel.
      expect(
          find.byWidgetPredicate(
              (w) => w is ScaleTransition && w.key is GlobalKey),
          findsNothing);
    });

    testWidgets('closing the page mid-flight leaves nothing behind',
        (tester) async {
      await pump(tester);
      await swipeAdd(tester);
      expect(dot, findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 500));
      expect(dot, findsNothing);
    });
  });

  group('payment mode', () {
    Future<List<String>> settleWithoutMode(WidgetTester tester) async {
      final haptics = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await pump(tester,
          type: 'retail',
          screen: HomeScreen(
              activeBillId: 'd1',
              openCart: true,
              activeBillFuture: Future.value(draft())));
      final settleBtn = inSheet(find.byType(SettleButton));
      await tester.ensureVisible(settleBtn);
      await tester.pump();
      await tester.tap(settleBtn);
      await tester.pump();
      return haptics;
    }

    Finder modeField() =>
        inSheet(find.byType(DropdownButtonFormField<String>)).first;

    double shakeX(WidgetTester tester) => tester
        .widget<Transform>(find
            .ancestor(of: modeField(), matching: find.byType(Transform))
            .first)
        .transform
        .getTranslation()
        .x;

    testWidgets('the blank choice reads just "Select"', (tester) async {
      await pump(tester,
          type: 'retail',
          screen: HomeScreen(
              activeBillId: 'd1',
              openCart: true,
              activeBillFuture: Future.value(draft())));
      expect(inSheet(find.text('Select')), findsOneWidget);
      expect(find.text('Select payment mode'), findsNothing);
    });

    testWidgets('settling without a mode: red outline, a buzz, a shake',
        (tester) async {
      final haptics = await settleWithoutMode(tester);
      expect(haptics, containsAll(['HapticFeedbackType.heavyImpact', 'null']));
      // Mid-shake the field is off-centre...
      await tester.pump(const Duration(milliseconds: 40));
      expect(shakeX(tester).abs(), greaterThan(0.5));
      // ...and comes to rest once the 400 ms shake is over.
      await tester.pump(const Duration(milliseconds: 500));
      expect(shakeX(tester), 0);
      final field = tester.widget<InputDecorator>(find
          .descendant(of: modeField(), matching: find.byType(InputDecorator))
          .first);
      // Red outline only: the field is in its error state, with no error
      // text line under it.
      expect(field.decoration.error, isNotNull);
      expect(field.decoration.errorText, isNull);
      // Still on the blank choice, which reads just "Select".
      expect(find.descendant(of: modeField(), matching: find.text('Select')),
          findsOneWidget);
      // Still on the cart: nothing was settled.
      expect(find.byType(BottomSheet), findsOneWidget);
    });

    testWidgets('a second refused settle shakes it again', (tester) async {
      await settleWithoutMode(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(shakeX(tester), 0);
      await tester.tap(inSheet(find.byType(SettleButton)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(shakeX(tester).abs(), greaterThan(0.5));
    });
  });
}

/// Lets the screen's timers and animations run, without pumpAndSettle (the
/// Billing page has spinners that never settle while offline).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _Items extends ItemsNotifier {
  @override
  Future<List<Item>> build() async => [
        Item(
            id: 'it0',
            businessId: 'b',
            name: 'Item 0',
            price: 10,
            isActive: true),
      ];
}

class _Tables extends TablesNotifier {
  _Tables(this.tables);
  final List<TableModel> tables;

  @override
  Future<List<TableModel>> build() async => tables;
}

class _Conn extends ConnectivityNotifier {
  _Conn(this.online);
  final bool online;

  @override
  bool build() => online;
}
