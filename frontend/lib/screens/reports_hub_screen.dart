import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../theme/app_theme.dart';
import '../widgets/report_page.dart';
import '../widgets/shell_app_bar.dart';
import 'gst_pack_screen.dart';
import 'gstr1_screen.dart';
import 'gstr2_screen.dart';
import 'gstr3b_screen.dart';
import 'reports_screen.dart';
import 'stock_profit_screens.dart';

// ---------------------------------------------------------------------------
// The reports. A ReportDef is a whole page (widgets/report_page.dart); the
// bespoke screens (sales dashboard, stock, profit, GST) are linked as they are.
// ---------------------------------------------------------------------------

const _tables = ReportDef(
  title: 'Table-wise sales',
  subtitle: 'Bills, sales, average bill and profit per table',
  icon: Icons.table_restaurant_outlined,
  color: Color(0xFF7C3AED),
  endpoint: 'tables-report',
  searchHint: 'Search table',
  note: 'Sales = money taken, with GST. Seat time: first order to bill settled. '
      'Profit counts only items with a buying price.',
  kpis: [
    ReportKpi('Sales', 'revenue'),
    ReportKpi('Bills', 'bills', fmt: ReportFmt.count),
    ReportKpi('Average bill', 'avg_bill'),
    ReportKpi('Profit', 'profit'),
    ReportKpi('Idle tables', 'idle_tables', fmt: ReportFmt.count),
  ],
  fields: [
    ReportField('Table', 'name', width: 90),
    ReportField('Bills', 'bills', fmt: ReportFmt.count, width: 44, total: true),
    ReportField('Sales', 'revenue', fmt: ReportFmt.money, width: 70, total: true),
    ReportField('Avg bill', 'avg_bill', fmt: ReportFmt.money, width: 60),
    ReportField('Profit', 'profit', fmt: ReportFmt.money, width: 66, total: true),
    ReportField('Seat time', 'avg_mins', fmt: ReportFmt.mins, width: 60),
  ],
);

const _itemSales = ReportDef(
  title: 'Best & worst sellers',
  subtitle: 'Items ranked by sales; items that did not sell at all',
  icon: Icons.emoji_events_outlined,
  color: Color(0xFFCA8A04),
  endpoint: 'item-sales',
  searchHint: 'Search item or category',
  note: 'Tap a column to sort. Sales are after discounts, before GST, less returns.',
  kpis: [
    ReportKpi('Sales', 'sales'),
    ReportKpi('Qty sold', 'qty', fmt: ReportFmt.qty),
    ReportKpi('Items sold', 'items_sold', fmt: ReportFmt.count),
    ReportKpi('Not sold', 'not_sold', fmt: ReportFmt.count),
  ],
  fields: [
    ReportField('#', 'rank', fmt: ReportFmt.count, width: 30),
    ReportField('Item', 'name', width: 120),
    ReportField('Category', 'major_category', width: 80),
    ReportField('Qty', 'qty', fmt: ReportFmt.qty, width: 44, total: true),
    ReportField('Sales', 'sales', fmt: ReportFmt.money, width: 70, total: true),
    ReportField('Bills', 'bills', fmt: ReportFmt.count, width: 44),
    ReportField('Share', 'share', fmt: ReportFmt.pct, width: 50),
  ],
);

const _categorySales = ReportDef(
  title: 'Category-wise sales',
  subtitle: 'Sales per category and sub-category',
  icon: Icons.category_outlined,
  color: Color(0xFFDB2777),
  endpoint: 'category-sales',
  searchHint: 'Search category',
  chart: ReportChart.pie,
  kpis: [
    ReportKpi('Sales', 'sales'),
    ReportKpi('Categories', 'categories', fmt: ReportFmt.count),
  ],
  fields: [
    ReportField('Category', 'major_category', width: 100),
    ReportField('Sub-category', 'category', width: 100),
    ReportField('Items', 'items', fmt: ReportFmt.count, width: 44, total: true),
    ReportField('Sold', 'items_sold', fmt: ReportFmt.count, width: 40, total: true),
    ReportField('Qty', 'qty', fmt: ReportFmt.qty, width: 44, total: true),
    ReportField('Sales', 'sales', fmt: ReportFmt.money, width: 70, total: true),
    ReportField('Share', 'share', fmt: ReportFmt.pct, width: 50),
  ],
);

typedef _Entry = ({String title, String subtitle, IconData icon, Color color, Widget Function() open});

_Entry _page(ReportDef d) =>
    (title: d.title, subtitle: d.subtitle, icon: d.icon, color: d.color, open: () => ReportPage(d));

_Entry _screen(String title, String subtitle, IconData icon, Color color, Widget Function() open) =>
    (title: title, subtitle: subtitle, icon: icon, color: color, open: open);

class ReportsHubScreen extends ConsumerWidget {
  const ReportsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tables = ref.watch(businessTypeProvider) == 'restaurant_with_tables';
    // With GST off no bill carries tax, so the returns would be empty.
    final gst = ref.watch(gstEnabledProvider);
    final sections = <(String, List<_Entry>)>[
      ('Sales', [
        _screen('Sales dashboard', 'Sales, expenses, payment modes, daily trend',
            Icons.bar_chart_outlined, const Color(0xFF16A34A), () => const ReportsScreen()),
        if (tables) _page(_tables),
      ]),
      ('Items', [
        _page(_itemSales),
        _page(_categorySales),
        _screen('Item-wise net profit', 'Sell price minus buying price, per item',
            Icons.trending_up, const Color(0xFF16A34A), () => const ItemProfitScreen()),
      ]),
      ('Stock', [
        _screen('Opening & closing stock', 'Per item: opening, purchased, sold, closing',
            Icons.inventory_2_outlined, const Color(0xFF0D9488), () => const StockReportScreen()),
      ]),
      if (gst) ('GST returns', [
        _screen('GSTR-1', 'Sales — outward supplies', Icons.description_outlined,
            const Color(0xFF7C3AED), () => const Gstr1Screen()),
        _screen('GSTR-2', 'Purchase ITC summary and 2B reconciliation',
            Icons.shopping_bag_outlined, const Color(0xFF0891B2), () => const Gstr2Screen()),
        _screen('GSTR-3B', 'Monthly summary — tax payable after credit',
            Icons.account_balance_outlined, const Color(0xFFEA580C), () => const Gstr3bScreen()),
        _screen('GST reports pack', 'b2b, b2cs, HSN, docs, GSTR-3B detailed — Excel + JSON',
            Icons.folder_zip_outlined, const Color(0xFF2563EB), () => const GstPackScreen()),
      ]),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [
        const ShellAppBar(title: Text('Reports')),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            children: [
              for (final (name, entries) in sections) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                  child: Text(name.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700, color: Colors.black54)),
                ),
                // Cards flow two or three abreast on a wide screen, one per
                // row on a phone.
                LayoutBuilder(builder: (context, box) {
                  final perRow = box.maxWidth >= 900 ? 3 : box.maxWidth >= 560 ? 2 : 1;
                  final w = (box.maxWidth - 8 * (perRow - 1)) / perRow;
                  return Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in entries) SizedBox(width: w, child: _Card(e)),
                  ]);
                }),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  final _Entry e;
  const _Card(this.e);

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => e.open())),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: e.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                child: Icon(e.icon, color: e.color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(e.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Colors.black38),
            ]),
          ),
        ),
      );
}
