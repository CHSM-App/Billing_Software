import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../api.dart' as api;
import '../providers.dart';
import '../services/customer_export.dart';
import '../services/xlsx_writer.dart';
import '../theme/app_theme.dart';
import 'export_sheet.dart';
import 'shell_app_bar.dart';

// Shared parts of every report page: period presets, the filter bar, the
// spreadsheet grid, the page shell and export. ReportPage at the bottom puts
// them together for the reports that are just "one endpoint, one table".

final _qtyFmt = NumberFormat('#,##0.###');
final _moneyFmt = NumberFormat('#,##0.00');
final _dayFmt = DateFormat('dd MMM yyyy');

double reportNum(Object? v) => v == null ? 0 : double.tryParse(v.toString()) ?? 0;
String reportQty(Object? v) => _qtyFmt.format(reportNum(v));
String reportMoney(Object? v) => v == null ? '–' : _moneyFmt.format(reportNum(v));
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

enum ReportPreset {
  today('Today'),
  yesterday('Yesterday'),
  last7('Last 7 days'),
  thisMonth('This month'),
  lastMonth('Last month'),
  last3('Last 3 months'),
  last6('Last 6 months'),
  thisFy('This financial year'),
  thisYear('This year'),
  lastYear('Last year'),
  custom('Custom range…');

  final String label;
  const ReportPreset(this.label);
}

class ReportPeriod {
  final ReportPreset preset;
  final DateTimeRange range;
  const ReportPeriod(this.preset, this.range);
}

/// The dates a preset means right now. Never ends after today (no future
/// stock). Months back start on the 1st, so "Last 6 months" is six calendar
/// months including the current one. Financial year is Apr–Mar (India).
ReportPeriod periodFor(ReportPreset p) {
  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  DateTimeRange r(DateTime a, DateTime b) => DateTimeRange(start: a, end: b);
  switch (p) {
    case ReportPreset.yesterday:
      final y = today.subtract(const Duration(days: 1));
      return ReportPeriod(p, r(y, y));
    case ReportPreset.last7:
      return ReportPeriod(p, r(today.subtract(const Duration(days: 6)), today));
    case ReportPreset.thisMonth:
      return ReportPeriod(p, r(DateTime(n.year, n.month, 1), today));
    case ReportPreset.lastMonth:
      return ReportPeriod(p, r(DateTime(n.year, n.month - 1, 1), DateTime(n.year, n.month, 0)));
    case ReportPreset.last3:
      return ReportPeriod(p, r(DateTime(n.year, n.month - 2, 1), today));
    case ReportPreset.last6:
      return ReportPeriod(p, r(DateTime(n.year, n.month - 5, 1), today));
    case ReportPreset.thisFy:
      return ReportPeriod(p, r(DateTime(n.month >= 4 ? n.year : n.year - 1, 4, 1), today));
    case ReportPreset.thisYear:
      return ReportPeriod(p, r(DateTime(n.year, 1, 1), today));
    case ReportPreset.lastYear:
      return ReportPeriod(p, r(DateTime(n.year - 1, 1, 1), DateTime(n.year - 1, 12, 31)));
    case ReportPreset.today:
    case ReportPreset.custom:
      return ReportPeriod(p == ReportPreset.custom ? p : ReportPreset.today, r(today, today));
  }
}

String periodLabel(DateTimeRange r) => r.start == r.end
    ? _dayFmt.format(r.start)
    // "to", not an en dash: the PDF font cannot draw one (shows a box).
    : '${_dayFmt.format(r.start)} to ${_dayFmt.format(r.end)}';

Future<DateTimeRange?> pickReportRange(BuildContext context, DateTimeRange initial) =>
    showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: initial,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx)
            .copyWith(colorScheme: ColorScheme.light(primary: AppColors.primary)),
        child: child!,
      ),
    );

/// One compact row: period dropdown, the dates it resolves to, and a search
/// icon. The icon turns the whole row into a search field; closing it clears the
/// search and brings the row back. "Custom range…" opens the date picker
/// (cancelling keeps the period); tapping the dates re-opens it.
class ReportFilterBar extends StatefulWidget {
  final ReportPeriod period;
  final void Function(ReportPeriod) onChanged;
  final void Function(String) onSearch;
  final String searchHint;
  const ReportFilterBar(
      {super.key,
      required this.period,
      required this.onChanged,
      required this.onSearch,
      this.searchHint = 'Search item'});

  @override
  State<ReportFilterBar> createState() => _ReportFilterBarState();
}

class _ReportFilterBarState extends State<ReportFilterBar> {
  bool _searching = false;
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _custom() async {
    final picked = await pickReportRange(context, widget.period.range);
    if (picked != null) widget.onChanged(ReportPeriod(ReportPreset.custom, picked));
  }

  void _closeSearch() {
    _ctrl.clear();
    widget.onSearch('');
    setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    final period = widget.period;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
      child: SizedBox(
        height: 38,
        child: _searching
            ? TextField(
                controller: _ctrl,
                autofocus: true,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Close search',
                    onPressed: _closeSearch,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onChanged: widget.onSearch,
              )
            : Row(children: [
                Container(
                  height: 36,
                  padding: const EdgeInsets.only(left: 10, right: 4),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.white,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<ReportPreset>(
                      value: period.preset,
                      isDense: true,
                      style: const TextStyle(fontSize: 13, color: Colors.black87),
                      icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                      items: [
                        for (final x in ReportPreset.values)
                          DropdownMenuItem(value: x, child: Text(x.label)),
                      ],
                      onChanged: (x) {
                        if (x == null) return;
                        if (x == ReportPreset.custom) {
                          _custom();
                        } else {
                          widget.onChanged(periodFor(x));
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: _custom,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(periodLabel(period.range),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: widget.searchHint,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _searching = true),
                ),
              ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Spreadsheet-style grid: sticky header, scrolling rows, totals footer.
// Wider than the screen → scrolls sideways as one block (header included).
// ---------------------------------------------------------------------------
class ReportCol {
  final String label;
  final double width;
  final bool left;
  const ReportCol(this.label, this.width, {this.left = false});
}

class ReportGrid extends StatelessWidget {
  final List<ReportCol> cols;
  final List<List<String>> rows;
  final List<String>? footer;
  final void Function(int row)? onRowTap;

  /// Tapping a header calls [onSort] with its column; [sortCol] gets an arrow
  /// (up when [sortAsc]). No [onSort] → headers are plain.
  final void Function(int col)? onSort;
  final int? sortCol;
  final bool sortAsc;
  const ReportGrid(
      {super.key,
      required this.cols,
      required this.rows,
      this.footer,
      this.onRowTap,
      this.onSort,
      this.sortCol,
      this.sortAsc = false});

  static final _line = BorderSide(color: Colors.grey.shade300, width: 0.8);

  static const _fs = 12.0;

  // Natural width of a cell's text, so nothing is ever cut off with "…".
  static double _textWidth(String t, bool bold) {
    final tp = TextPainter(
      text: TextSpan(
          text: t,
          style: TextStyle(fontSize: _fs, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      maxLines: 1,
      textDirection: ui.TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  String _label(int i) =>
      sortCol == i ? '${cols[i].label} ${sortAsc ? '▲' : '▼'}' : cols[i].label;

  /// Each column is at least its declared width, and wide enough for its
  /// longest value (header and totals are bold, so measured bold).
  List<double> _widths() => [
        for (var i = 0; i < cols.length; i++)
          [
            cols[i].width,
            // Room for the sort arrow whether or not it is showing, so the
            // columns don't shift when the sort moves.
            _textWidth('${cols[i].label}${onSort != null ? ' ▼' : ''}', true) + 14,
            for (final r in rows) _textWidth(r[i], false) + 14,
            if (footer != null) _textWidth(footer![i], true) + 14,
          ].reduce((a, b) => a > b ? a : b),
      ];

  Widget _row(List<String> cells, List<double> w,
      {Color? bg, bool bold = false, bool header = false, VoidCallback? onTap}) {
    final child = Container(
      decoration: BoxDecoration(color: bg, border: Border(bottom: _line)),
      child: Row(children: [
        for (var i = 0; i < cols.length; i++)
          _cell(
            Container(
              width: w[i],
              height: header ? 32 : 30,
              alignment: cols[i].left ? Alignment.centerLeft : Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(border: Border(right: _line)),
              child: Text(
                cells[i],
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: _fs,
                  fontWeight: bold || header ? FontWeight.w700 : FontWeight.w400,
                  // Negative figures stand out, like a spreadsheet's red numbers.
                  color: !header && !cols[i].left && cells[i].startsWith('-')
                      ? Colors.red
                      : null,
                ),
              ),
            ),
            header && onSort != null ? () => onSort!(i) : null,
          ),
      ]),
    );
    return onTap == null ? child : InkWell(onTap: onTap, child: child);
  }

  static Widget _cell(Widget c, VoidCallback? onTap) =>
      onTap == null ? c : InkWell(onTap: onTap, child: c);

  @override
  Widget build(BuildContext context) {
    final base = _widths();
    final total = base.fold<double>(0, (s, c) => s + c);
    return LayoutBuilder(builder: (context, box) {
      // Room to spare → stretch the columns to fill it; too wide → scroll
      // sideways. The -2 leaves space for the table's own left border.
      final scale = box.maxWidth - 2 > total ? (box.maxWidth - 2) / total : 1.0;
      final w = [for (final x in base) x * scale];
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: total * scale + 2,
          child: Container(
            decoration: BoxDecoration(
                border: Border(top: _line, left: _line), color: Colors.white),
            // min size: the totals row sits right under the last data row, and
            // only reaches the screen bottom when the rows fill the screen.
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _row([for (var i = 0; i < cols.length; i++) _label(i)], w,
                  header: true, bg: Colors.grey.shade200),
              Flexible(
                child: rows.isEmpty
                    ? const SizedBox(
                        height: 60, child: Center(child: Text('No data in this period')))
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rows.length,
                        itemBuilder: (_, i) => _row(rows[i], w,
                            bg: i.isOdd ? Colors.grey.shade50 : null,
                            onTap: onRowTap == null ? null : () => onRowTap!(i)),
                      ),
              ),
              if (footer != null)
                _row(footer!, w, bold: true, bg: Colors.grey.shade200),
            ]),
          ),
        ),
      );
    });
  }
}

class ReportShell extends StatelessWidget {
  final String title;
  final ReportPeriod period;
  final void Function(ReportPeriod) onPeriod;
  final void Function(String) onSearch;
  final String searchHint;
  final VoidCallback onRefresh;
  final VoidCallback? onExport;
  final AsyncValue<Map<String, dynamic>> data;
  final Widget Function(Map<String, dynamic>) body;

  const ReportShell({
    super.key,
    required this.title,
    required this.period,
    required this.onPeriod,
    required this.onSearch,
    this.searchHint = 'Search item',
    required this.onRefresh,
    required this.onExport,
    required this.data,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [
        ShellAppBar(
          title: Text(title),
          actions: [
            IconButton(
                icon: const Icon(Icons.download_outlined),
                tooltip: 'Export',
                onPressed: onExport),
            IconButton(
                icon: const Icon(Icons.refresh_outlined),
                tooltip: 'Refresh',
                onPressed: onRefresh),
          ],
        ),
        ReportFilterBar(
            period: period, onChanged: onPeriod, onSearch: onSearch, searchHint: searchHint),
        Expanded(
          child: data.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Could not load report: ${api.sanitizeUiErrorMessage(e)}',
                  textAlign: TextAlign.center),
            )),
            data: body,
          ),
        ),
      ]),
    );
  }
}

Future<void> exportReport(BuildContext context,
    {required String name,
    required List<int> Function() xlsx,
    required Future<List<int>> Function() pdf}) async {
  final choice = await pickExport(context);
  if (choice == null || !context.mounted) return;
  final (format, action) = choice;
  final isPdf = format == ExportFormat.pdf;

  // Building a PDF runs on the UI thread and can take a couple of seconds;
  // without this the screen just sits there after "Share". Show a spinner,
  // wait for it to paint, then do the work.
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const PopScope(
        canPop: false, child: Center(child: CircularProgressIndicator())),
  );
  await WidgetsBinding.instance.endOfFrame;
  List<int> bytes;
  try {
    bytes = isPdf ? await pdf() : xlsx();
  } catch (e) {
    nav.pop();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create file: ${api.sanitizeUiErrorMessage(e)}')));
    }
    return;
  }
  nav.pop();
  if (!context.mounted) return;
  await deliverExport(
    context,
    action,
    Uint8List.fromList(bytes),
    '$name-${DateFormat('dd-MMM-yyyy').format(DateTime.now())}.${isPdf ? 'pdf' : 'xlsx'}',
    isPdf ? CustomerExport.pdfMime : CustomerExport.xlsxMime,
  );
}

Widget reportNote(String text, {Color? color}) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Text(text, style: TextStyle(fontSize: 11, color: color ?? Colors.black54)),
    );

// ===========================================================================
// ReportPage: a whole report from a ReportDef. The endpoint answers
// { summary: {key: n}, series: [{label, value}], rows: [{...}] }
// (backend routes/report_pages.js); the def says which keys to show and how.
// ===========================================================================

enum ReportFmt { text, qty, money, pct, count, mins }

String _fmt(ReportFmt f, Object? v) {
  if (f == ReportFmt.text) return v == null ? '–' : '$v';
  if (v == null) return '–';
  switch (f) {
    case ReportFmt.money:
      return reportMoney(v);
    case ReportFmt.pct:
      return '${reportNum(v).toStringAsFixed(1)}%';
    case ReportFmt.mins:
      return '${reportNum(v).round()} min';
    case ReportFmt.count:
      return NumberFormat('#,##0').format(reportNum(v));
    default:
      return reportQty(v);
  }
}

/// One column: [key] in each row, shown as [fmt]. [total] → the footer sums it
/// (leave off for averages and percentages, whose sum means nothing).
class ReportField {
  final String label;
  final String key;
  final ReportFmt fmt;
  final double width;
  final bool total;
  const ReportField(this.label, this.key,
      {this.fmt = ReportFmt.text, this.width = 60, this.total = false});
}

/// A headline figure: [key] in the response's summary.
class ReportKpi {
  final String label;
  final String key;
  final ReportFmt fmt;
  const ReportKpi(this.label, this.key, {this.fmt = ReportFmt.money});
}

enum ReportChart { none, bars, pie }

class ReportDef {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  /// GET /reports/{endpoint}?from&to
  final String endpoint;
  final List<ReportField> fields;
  final List<ReportKpi> kpis;
  final ReportChart chart;
  final ReportPreset preset;
  final String searchHint;
  final String? note;

  const ReportDef({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.endpoint,
    required this.fields,
    this.kpis = const [],
    this.chart = ReportChart.bars,
    this.preset = ReportPreset.thisMonth,
    this.searchHint = 'Search',
    this.note,
  });
}

final _reportProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, (String, String, String)>(
        (ref, k) => api.getReport(k.$1, from: k.$2, to: k.$3));

class ReportPage extends ConsumerStatefulWidget {
  final ReportDef def;
  const ReportPage(this.def, {super.key});

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  late ReportPeriod _period = periodFor(widget.def.preset);
  String _search = '';
  int? _sortCol; // null = the server's order
  bool _sortAsc = false;

  ReportDef get def => widget.def;

  (String, String, String) get _key =>
      (def.endpoint, isoDate(_period.range.start), isoDate(_period.range.end));

  List<Map<String, dynamic>> _rows(Map<String, dynamic> d) {
    final q = _search.toLowerCase();
    final rows = ((d['rows'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((r) => q.isEmpty ||
            def.fields.any((f) => f.fmt == ReportFmt.text && '${r[f.key] ?? ''}'.toLowerCase().contains(q)))
        .toList();
    final c = _sortCol;
    if (c != null) {
      final f = def.fields[c];
      int cmp(Map a, Map b) {
        final x = a[f.key], y = b[f.key];
        // Blanks last whichever way round.
        if (x == null || y == null) return x == null ? (y == null ? 0 : 1) : -1;
        final r = f.fmt == ReportFmt.text
            ? '$x'.toLowerCase().compareTo('$y'.toLowerCase())
            : reportNum(x).compareTo(reportNum(y));
        return _sortAsc ? r : -r;
      }
      rows.sort(cmp);
    }
    return rows;
  }

  // Text sorts A→Z first, numbers biggest first; a second tap flips it.
  void _onSort(int i) => setState(() {
        if (_sortCol == i) {
          _sortAsc = !_sortAsc;
        } else {
          _sortCol = i;
          _sortAsc = def.fields[i].fmt == ReportFmt.text;
        }
      });

  List<String> _footer(List<Map<String, dynamic>> rows) => [
        for (var i = 0; i < def.fields.length; i++)
          i == 0
              ? 'Total (${rows.length})'
              : def.fields[i].total
                  ? _fmt(def.fields[i].fmt, rows.fold<double>(0, (s, r) => s + reportNum(r[def.fields[i].key])))
                  : '',
      ];

  List<List<Object?>> _sheet(List<Map<String, dynamic>> rows) => [
        [for (final f in def.fields) f.label],
        for (final r in rows)
          [
            for (final f in def.fields)
              f.fmt == ReportFmt.text || r[f.key] == null ? r[f.key] : reportNum(r[f.key])
          ],
      ];

  void _export(List<Map<String, dynamic>> rows) {
    final landscape = def.fields.length > 6;
    final sum = def.fields.fold<double>(0, (s, f) => s + f.width);
    final page = landscape ? 760.0 : 490.0;
    exportReport(context,
        name: def.title.replaceAll(RegExp(r'[^\w-]+'), '-'),
        xlsx: () => buildXlsx(
            sheetName: def.title.length > 31 ? def.title.substring(0, 31) : def.title,
            colWidths: [for (final f in def.fields) f.width / 5],
            rows: _sheet(rows)),
        pdf: () => CustomerExport.tablePdf(
              businessName: ref.read(businessNameProvider),
              title: def.title,
              subtitle: periodLabel(_period.range),
              rows: _sheet(rows),
              widths: [for (final f in def.fields) f.width / sum * page],
              landscape: landscape,
              leftAlignNumbers: true,
            ));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(_reportProvider(_key));
    final d = data.valueOrNull;
    return ReportShell(
      title: def.title,
      period: _period,
      onPeriod: (p) => setState(() => _period = p),
      onSearch: (v) => setState(() => _search = v),
      searchHint: def.searchHint,
      onRefresh: () => ref.invalidate(_reportProvider(_key)),
      onExport: d == null ? null : () => _export(_rows(d)),
      data: data,
      body: (d) {
        final rows = _rows(d);
        final summary = Map<String, dynamic>.from((d['summary'] as Map?) ?? const {});
        final series = ((d['series'] as List?) ?? const [])
            .map((e) => (label: '${(e as Map)['label']}', value: reportNum(e['value'])))
            .toList();
        return Column(children: [
          if (def.kpis.isNotEmpty) _Kpis(def.kpis, summary),
          if (def.chart != ReportChart.none && series.isNotEmpty)
            def.chart == ReportChart.pie ? _Pie(series) : _Bars(series),
          if (def.note != null) reportNote(def.note!),
          Expanded(
            child: ReportGrid(
              cols: [
                for (var i = 0; i < def.fields.length; i++)
                  ReportCol(def.fields[i].label, def.fields[i].width,
                      left: def.fields[i].fmt == ReportFmt.text),
              ],
              rows: [
                for (final r in rows) [for (final f in def.fields) _fmt(f.fmt, r[f.key])],
              ],
              footer: _footer(rows),
              onSort: _onSort,
              sortCol: _sortCol,
              sortAsc: _sortAsc,
            ),
          ),
        ]);
      },
    );
  }
}

class _Kpis extends StatelessWidget {
  final List<ReportKpi> kpis;
  final Map<String, dynamic> summary;
  const _Kpis(this.kpis, this.summary);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in kpis)
            Container(
              constraints: const BoxConstraints(minWidth: 110),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                const SizedBox(height: 2),
                Text(_fmt(k.fmt, summary[k.key]),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ]),
            ),
        ]),
      );
}

typedef _Point = ({String label, double value});

// Ranking bars, biggest first: horizontal so long item names stay readable.
class _Bars extends StatelessWidget {
  final List<_Point> series;
  const _Bars(this.series);

  @override
  Widget build(BuildContext context) {
    final top = series.take(8).toList();
    final max = top.fold<double>(0, (m, p) => p.value > m ? p.value : m);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(children: [
        for (final p in top)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              SizedBox(
                width: 110,
                child: Text(p.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12)),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: 14,
                      width: max > 0 ? box.maxWidth * (p.value / max).clamp(0, 1) : 0,
                      decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 86,
                child: Text(reportMoney(p.value),
                    textAlign: TextAlign.right, style: const TextStyle(fontSize: 12)),
              ),
            ]),
          ),
      ]),
    );
  }
}

// Share of the whole: a donut with a legend beside it. Slices past the 7th are
// lumped into "Other" so the colours stay telling apart.
class _Pie extends StatelessWidget {
  final List<_Point> series;
  const _Pie(this.series);

  static const _colors = [
    Color(0xFF4F46E5), Color(0xFF0D9488), Color(0xFFEA580C), Color(0xFFDB2777),
    Color(0xFF16A34A), Color(0xFFCA8A04), Color(0xFF0891B2), Color(0xFF94A3B8),
  ];

  @override
  Widget build(BuildContext context) {
    final sorted = [...series]..sort((a, b) => b.value.compareTo(a.value));
    final pts = sorted.length <= 8
        ? sorted
        : [
            ...sorted.take(7),
            (label: 'Other', value: sorted.skip(7).fold<double>(0, (s, p) => s + p.value)),
          ];
    final total = pts.fold<double>(0, (s, p) => s + p.value);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: SizedBox(
        height: 140,
        child: Row(children: [
          SizedBox(
            width: 140,
            child: PieChart(PieChartData(
              sectionsSpace: 1,
              centerSpaceRadius: 32,
              sections: [
                for (var i = 0; i < pts.length; i++)
                  PieChartSectionData(
                      value: pts[i].value, color: _colors[i], radius: 34, showTitle: false),
              ],
            )),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ListView(children: [
              for (var i = 0; i < pts.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Container(width: 10, height: 10, color: _colors[i]),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(pts[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12))),
                    Text(
                        '${reportMoney(pts[i].value)}  '
                        '${total > 0 ? (pts[i].value / total * 100).toStringAsFixed(0) : 0}%',
                        style: const TextStyle(fontSize: 12)),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
