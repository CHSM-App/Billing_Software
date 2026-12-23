import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/models/models.dart';
import 'package:Vittam/providers/billing_layout_provider.dart';
import 'package:Vittam/providers/cart_provider.dart';
import 'package:Vittam/providers/items_provider.dart';
import 'package:Vittam/providers/major_category_order_provider.dart';
import 'package:Vittam/providers/session_provider.dart';
import 'package:Vittam/screens/home_screen.dart';
import 'package:Vittam/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menu View (Settings → Billing screen layout): majors down the left, the
/// picked major's items on the right, a search across the whole menu, and on
/// phones a bottom bar (lines · total · Checkout) instead of the park/cart row.
void main() {
  Item item(String id, String name, {String? major, String? cat}) => Item(
      id: id,
      businessId: 'b',
      name: name,
      price: 20,
      isActive: true,
      majorCategory: major,
      category: cat);

  final menu = [
    item('tea', 'Masala Tea', major: 'Beverages', cat: 'Hot'),
    item('cof', 'Filter Coffee', major: 'Beverages', cat: 'Hot'),
    item('dosa', 'Plain Dosa', major: 'Food', cat: 'South'),
    item('odd', 'Paan', cat: 'Misc'), // no major
  ];

  Future<void> pump(WidgetTester tester,
      {List<Item>? items, List<String> majors = const ['Food', 'Beverages']}) async {
    // The layout is a per-device preference, read from storage.
    SharedPreferences.setMockInitialValues({'billing_layout': 'menu'});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final list = items ?? menu;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        itemsProvider.overrideWith(() => _Items(list)),
        categoriesProvider.overrideWith(() => _Cats(
            {for (final i in list) if (i.category != null) i.category!}
                .toList())),
        majorCategoryOrderProvider.overrideWith(() => _Majors(majors)),
        businessNameProvider.overrideWithValue('Sai Cafe'),
        businessTypeProvider.overrideWithValue('restaurant_no_tables'),
        userRoleProvider.overrideWithValue('owner'),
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
        home: const HomeScreen(),
      ),
    ));
    await settle(tester);
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));

  /// The left pane's rows, top to bottom.
  List<String> leftRows(WidgetTester tester) {
    final pane = find.byType(ListView).first;
    return tester
        .widgetList<Text>(find.descendant(of: pane, matching: find.byType(Text)))
        .map((t) => t.data ?? '')
        .toList();
  }

  Future<void> pick(WidgetTester tester, String row) async {
    await tester.tap(find.descendant(
        of: find.byType(ListView).first, matching: find.text(row)));
    await settle(tester);
  }

  Future<void> search(WidgetTester tester, String q) async {
    await tester.enterText(
        find.widgetWithText(TextField, 'Search..'), q);
    await settle(tester);
  }

  testWidgets('left pane: All, majors in their saved order, Uncategorized',
      (tester) async {
    await pump(tester);
    expect(leftRows(tester), ['All', 'Food', 'Beverages', 'Uncategorized']);
  });

  testWidgets('no item without a major: no Uncategorized row',
      (tester) async {
    await pump(tester, items: menu.where((i) => i.majorCategory != null).toList());
    expect(leftRows(tester), ['All', 'Food', 'Beverages']);
  });

  testWidgets('All shows the whole menu tree; a major shows only its own',
      (tester) async {
    await pump(tester);
    // All is the Standard tree: a bar for every category, across majors.
    for (final c in ['South', 'Hot', 'Misc']) {
      expect(find.text(c), findsWidgets, reason: c);
    }
    await pick(tester, 'Beverages');
    // One major picked: all its categories start open.
    expect(find.text('Masala Tea'), findsOneWidget);
    expect(find.text('Filter Coffee'), findsOneWidget);
    expect(find.text('Plain Dosa'), findsNothing);
    expect(find.text('Paan'), findsNothing);

    await pick(tester, 'Uncategorized');
    expect(find.text('Paan'), findsOneWidget);
    expect(find.text('Masala Tea'), findsNothing);
  });

  testWidgets('search looks across the whole menu, ignoring the picked major',
      (tester) async {
    await pump(tester);
    await pick(tester, 'Beverages');
    await search(tester, 'dosa');
    expect(find.text('Plain Dosa'), findsOneWidget);
    expect(find.text('Masala Tea'), findsNothing);
  });

  testWidgets('no match says so', (tester) async {
    await pump(tester);
    await search(tester, 'pizza');
    expect(find.text('No results found'), findsOneWidget);
  });

  testWidgets('CLEAR empties the search', (tester) async {
    await pump(tester);
    await search(tester, 'pizza');
    expect(find.text('No results found'), findsOneWidget);
    await tester.tap(find.text('CLEAR'));
    await settle(tester);
    expect(find.text('No results found'), findsNothing);
    expect(find.text('South'), findsWidgets); // the whole tree is back
    expect(
        tester.widget<TextField>(find.widgetWithText(TextField, 'Search..'))
            .controller!.text,
        isEmpty);
  });

  testWidgets('tapping a left-pane row clears the search', (tester) async {
    await pump(tester);
    await search(tester, 'dosa');
    await pick(tester, 'Beverages');
    expect(find.text('Masala Tea'), findsOneWidget);
    expect(find.text('Plain Dosa'), findsNothing);
  });

  testWidgets('a major with no active items: "No items in this category"',
      (tester) async {
    await pump(tester, majors: const ['Food', 'Beverages', 'Desserts']);
    await pick(tester, 'Desserts');
    expect(find.text('No items in this category'), findsOneWidget);
  });

  group('phone bottom bar', () {
    testWidgets('replaces the park / cart buttons', (tester) async {
      await pump(tester);
      container(tester).read(cartProvider.notifier).addItem(menu.first);
      await settle(tester);
      expect(find.text('View Bill / Checkout'), findsOneWidget);
      expect(find.byIcon(Icons.shopping_cart_outlined), findsNothing);
    });

    testWidgets('empty cart: Checkout is disabled', (tester) async {
      await pump(tester);
      final btn = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'View Bill / Checkout'));
      expect(btn.onPressed, isNull);
    });

    testWidgets('shows the lines and the total, and opens the cart',
        (tester) async {
      await pump(tester);
      final cart = container(tester).read(cartProvider.notifier);
      cart.addItem(menu[0]);
      cart.addItem(menu[0]); // same line, qty 2
      cart.addItem(menu[2]);
      await settle(tester);
      final bar = find
          .ancestor(
              of: find.text('View Bill / Checkout'), matching: find.byType(Row))
          .first;
      Finder onBar(String t) => find.descendant(of: bar, matching: find.text(t));
      expect(onBar('2 items'), findsOneWidget); // distinct lines, not qty
      expect(onBar('₹60.00'), findsOneWidget);
      await tester.tap(find.text('View Bill / Checkout'));
      await settle(tester);
      expect(find.byType(BottomSheet), findsOneWidget);
    });
  });

  testWidgets('the header toggle switches to Standard and keeps the cart',
      (tester) async {
    await pump(tester);
    container(tester).read(cartProvider.notifier).addItem(menu.first);
    await settle(tester);
    await tester.tap(find.byTooltip('Standard'));
    await settle(tester);
    expect(container(tester).read(billingLayoutProvider), 'standard');
    expect(find.text('View Bill / Checkout'), findsNothing);
    expect(container(tester).read(cartProvider), hasLength(1));
    // Saved for next time.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('billing_layout'), 'standard');
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _Items extends ItemsNotifier {
  _Items(this.items);
  final List<Item> items;
  @override
  Future<List<Item>> build() async => items;
}

class _Cats extends CategoriesNotifier {
  _Cats(this.cats);
  final List<String> cats;
  @override
  Future<List<String>> build() async => cats;
}

class _Majors extends MajorCategoryOrderNotifier {
  _Majors(this.majors);
  final List<String> majors;
  @override
  Future<List<String>> build() async => majors;
}
