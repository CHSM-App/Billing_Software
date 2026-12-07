import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../api.dart' as api;
import '../providers.dart';
import '../services/stock_report_export.dart';
import '../theme/app_theme.dart';
import '../widgets/report_page.dart';
import '../widgets/shell_app_bar.dart';

final _shortDayFmt = DateFormat('dd MMM yy');

// Each report keeps its own period. Stock opens on today (the daily question
// is "what did I start with and end with today"); profit on the current month.
final stockPeriodProvider =
    StateProvider.autoDispose<ReportPeriod>((ref) => periodFor(ReportPreset.today));
final profitPeriodProvider =
    StateProvider.autoDispose<ReportPeriod>((ref) => periodFor(ReportPreset.thisMonth));

final _stockProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  final r = ref.watch(stockPeriodProvider).range;
  return api.getStockSummary(from: isoDate(r.start), to: isoDate(r.end));
});

final _profitProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  final r = ref.watch(profitPeriodProvider).range;
  return api.getItemProfit(from: isoDate(r.start), to: isoDate(r.end));
});

final _stockDailyProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, (DateTimeRange, String?, String?)>((ref, k) =>
        api.getStockDaily(
            from: isoDate(k.$1.start), to: isoDate(k.$1.end), itemId: k.$2, variantId: k.$3));

List<Map<String, dynamic>> _rows(Map<String, dynamic> d) => ((d['rows'] as List?) ?? const [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

// ---------------------------------------------------------------------------
// Opening & closing stock
// ---------------------------------------------------------------------------
class StockReportScreen extends ConsumerStatefulWidget {
  const StockReportScreen({super.key});
  @override
  ConsumerState<StockReportScreen> createState() => _StockReportScreenState();
}

class _StockReportScreenState extends ConsumerState<StockReportScreen> {
  String _search = '';

  static const _cols = [
    ReportCol('Item', 120, left: true),
    ReportCol('Open', 52),
    ReportCol('Purchased', 60),
    ReportCol('Sold', 48),
    ReportCol('Close', 52),
  ];

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(stockPeriodProvider);
    final range = period.range;
    final data = ref.watch(_stockProvider);
    final d = data.valueOrNull;
    return ReportShell(
      title: 'Opening & closing stock',
      period: period,
      onPeriod: (p) => ref.read(stockPeriodProvider.notifier).state = p,
      onSearch: (v) => setState(() => _search = v),
      onRefresh: () => ref.invalidate(_stockProvider),
      onExport: d == null
          ? null
          : () => exportReport(context,
              name: 'Stock',
              xlsx: () => StockReportExport.stockXlsx(_rows(d)),
              pdf: () => StockReportExport.stockPdf(_rows(d),
                  businessName: ref.read(businessNameProvider), period: periodLabel(range))),
      data: data,
      body: (d) {
        final rows = _rows(d)
            .where((r) => '${r['name']}'.toLowerCase().contains(_search.toLowerCase()))
            .toList();
        double sum(String k) => rows.fold(0, (s, r) => s + reportNum(r[k]));
        final historyFrom = d['history_from'] as String?;
        return Column(children: [
          if (historyFrom != null && isoDate(range.start).compareTo(historyFrom) <= 0)
            reportNote('Stock history starts on $historyFrom; earlier days show no data.'),
          reportNote('Tap an item to see it day by day.'),
          Expanded(
            child: ReportGrid(
              cols: _cols,
              rows: [
                for (final r in rows)
                  [
                    '${r['name']}',
                    reportQty(r['opening']),
                    reportQty(r['purchased']),
                    // Net of voided bills, so Close = Open + Purchased − Sold.
                    reportQty(reportNum(r['sold']) - reportNum(r['returned'])),
                    // Voided-bill returns and manual corrections, one column.
                    reportQty(r['closing']),
                  ],
              ],
              footer: [
                'Total (${rows.length})',
                reportQty(sum('opening')),
                reportQty(sum('purchased')),
                reportQty(sum('sold') - sum('returned')),
                reportQty(sum('closing')),
              ],
              onRowTap: (i) => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => _StockDailyScreen(rows[i], range))),
            ),
          ),
        ]);
      },
    );
  }
}

// Day-by-day chain for one item: each day closes on what the next opens with.
class _StockDailyScreen extends ConsumerWidget {
  final Map<String, dynamic> r;
  final DateTimeRange range;
  const _StockDailyScreen(this.r, this.range);

  static const _cols = [
    ReportCol('Date', 90, left: true),
    ReportCol('Open', 52),
    ReportCol('Purchased', 60),
    ReportCol('Sold', 48),
    ReportCol('Close', 52),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_stockDailyProvider(
        (range, r['item_id'] as String?, r['variant_id'] as String?)));
    final days = async.valueOrNull == null
        ? null
        : ((async.valueOrNull!['days'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [
        ShellAppBar(
          title: Text('${r['name']}'),
          actions: [
            IconButton(
              icon: const Icon(Icons.download_outlined),
              tooltip: 'Export',
              onPressed: days == null
                  ? null
                  : () => exportReport(context,
                      name: 'Stock-${r['name']}'.replaceAll(RegExp(r'[^w-]+'), '_'),
                      xlsx: () => StockReportExport.dailyXlsx(days, item: '${r['name']}'),
                      pdf: () => StockReportExport.dailyPdf(days,
                          businessName: ref.read(businessNameProvider),
                          item: '${r['name']}',
                          period: periodLabel(range))),
            ),
          ],
        ),
        reportNote('${periodLabel(range)}  ·  each day closes on what the next day opens with'),
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text(api.sanitizeUiErrorMessage(e))),
            data: (d) {
              final days = ((d['days'] as List?) ?? const []).cast<Map>();
              return ReportGrid(cols: _cols, rows: [
                for (final x in days)
                  [
                    _shortDayFmt.format(DateTime.parse('${x['date']}')),
                    reportQty(x['opening']),
                    reportQty(x['purchased']),
                    reportQty(x['sold']),
                    reportQty(x['closing']),
                  ],
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Item-wise net profit
// ---------------------------------------------------------------------------
class ItemProfitScreen extends ConsumerStatefulWidget {
  const ItemProfitScreen({super.key});
  @override
  ConsumerState<ItemProfitScreen> createState() => _ItemProfitScreenState();
}

class _ItemProfitScreenState extends ConsumerState<ItemProfitScreen> {
  String _search = '';

  static const _cols = [
    ReportCol('Item', 110, left: true),
    ReportCol('Qty', 40),
    ReportCol('Buy', 50),
    ReportCol('Sell', 50),
    ReportCol('Margin', 50),
    ReportCol('Profit', 66),
    ReportCol('%', 38),
  ];

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(profitPeriodProvider);
    final range = period.range;
    final data = ref.watch(_profitProvider);
    final d = data.valueOrNull;
    return ReportShell(
      title: 'Item-wise net profit',
      period: period,
      onPeriod: (p) => ref.read(profitPeriodProvider.notifier).state = p,
      onSearch: (v) => setState(() => _search = v),
      onRefresh: () => ref.invalidate(_profitProvider),
      onExport: d == null
          ? null
          : () => exportReport(context,
              name: 'Item-profit',
              xlsx: () => StockReportExport.profitXlsx(_rows(d)),
              pdf: () => StockReportExport.profitPdf(_rows(d),
                  businessName: ref.read(businessNameProvider),
                  period: periodLabel(range),
                  totalProfit: reportNum((d['totals'] as Map)['profit']))),
      data: data,
      body: (d) {
        final t = Map<String, dynamic>.from(d['totals'] as Map);
        final rows = _rows(d)
            .where((r) => '${r['name']}'.toLowerCase().contains(_search.toLowerCase()))
            .toList();
        final noCost = reportNum(t['qty_no_cost']);
        return Column(children: [
          if (noCost > 0)
            reportNote(
                '${reportQty(noCost)} units have no buying price (never purchased, or sold before '
                'costs were tracked). They show "–" and are left out of cost and profit.',
                color: Colors.deepOrange),
          Expanded(
            child: ReportGrid(
              cols: _cols,
              rows: [
                for (final r in rows)
                  [
                    '${r['name']}',
                    reportQty(r['qty']),
                    reportMoney(r['avg_cost']),
                    reportMoney(r['avg_sell']),
                    (r['avg_sell'] == null || r['avg_cost'] == null)
                        ? '–'
                        : reportMoney(reportNum(r['avg_sell']) - reportNum(r['avg_cost'])),
                    r['avg_cost'] == null ? '–' : reportMoney(r['profit']),
                    r['margin_pct'] == null
                        ? '–'
                        : reportNum(r['margin_pct']).toStringAsFixed(1),
                  ],
              ],
              footer: [
                'Total (${rows.length})',
                reportQty(t['qty']),
                '',
                '',
                '',
                reportMoney(t['profit']),
                '',
              ],
            ),
          ),
        ]);
      },
    );
  }
}
