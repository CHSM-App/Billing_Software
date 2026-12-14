import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart' as api;
import '../services/file_export.dart';
import '../services/xlsx_writer.dart';
import '../theme/app_theme.dart';
import '../widgets/gst_period_selector.dart';
import '../widgets/shell_app_bar.dart';

// =============================================================================
// GST reports pack: pick a month → Generate → preview each report in a tab →
// download it as .xlsx (GST Offline Tool headers), or everything at once as a
// zip laid out <Business>/F.Y.2026-27/Dec 26/ with the combined workbook and
// the GSTR-1 JSON. The rules live on the server (backend/src/gstReports.js).
// =============================================================================

final _money = NumberFormat('#,##0.00');

double _n(Object? v) => v == null ? 0 : double.tryParse(v.toString()) ?? 0;

/// A report table: its sheet/file name, headers, the row keys behind them,
/// and which keys are money (written as numbers, shown with 2 decimals).
class _Table {
  const _Table(this.name, this.headers, this.keys, {this.money = const {}});
  final String name;
  final List<String> headers;
  final List<String> keys;
  final Set<String> money;

  List<List<Object?>> sheetRows(List rows) => [
        headers,
        for (final r in rows.cast<Map>())
          [
            for (final k in keys)
              money.contains(k) ? _n(r[k]) : r[k],
          ],
      ];

  List<List<String>> screenRows(List rows) => [
        for (final r in rows.cast<Map>())
          [
            for (final k in keys)
              money.contains(k) ? _money.format(_n(r[k])) : '${r[k] ?? ''}',
          ],
      ];
}

const _tax = {'taxable_value', 'cess', 'igst', 'cgst', 'sgst'};

const _b2b = _Table('b2b', [
  'GSTIN/UIN of Recipient', 'Receiver Name', 'Invoice Number', 'Invoice date',
  'Invoice Value', 'Place Of Supply', 'Reverse Charge', 'Applicable % of Tax Rate',
  'Invoice Type', 'E-Commerce GSTIN', 'Rate', 'Taxable Value', 'Cess Amount',
], [
  'gstin', 'receiver_name', 'invoice_number', 'invoice_date', 'invoice_value', 'pos',
  'reverse_charge', 'applicable_pct', 'invoice_type', 'ecom_gstin', 'rate',
  'taxable_value', 'cess',
], money: {'invoice_value', ..._tax});

const _b2cs = _Table('b2cs', [
  'Type', 'Place Of Supply', 'Applicable % of Tax Rate', 'Rate', 'Taxable Value',
  'Cess Amount', 'E-Commerce GSTIN',
], [
  'type', 'pos', 'applicable_pct', 'rate', 'taxable_value', 'cess', 'ecom_gstin',
], money: _tax);

const _cdnr = _Table('cdnr', [
  'GSTIN/UIN of Recipient', 'Receiver Name', 'Note Number', 'Note Date', 'Note Type',
  'Place Of Supply', 'Reverse Charge', 'Note Supply Type', 'Note Value',
  'Applicable % of Tax Rate', 'Rate', 'Taxable Value', 'Cess Amount',
], [
  'gstin', 'receiver_name', 'note_number', 'note_date', 'note_type', 'pos',
  'reverse_charge', 'note_supply_type', 'note_value', 'applicable_pct', 'rate',
  'taxable_value', 'cess',
], money: {'note_value', ..._tax});

const _exemp = _Table('exemp', [
  'Description', 'Nil Rated Supplies', 'Exempted(other than nil rated/non GST supply)',
  'Non-GST Supplies',
], ['description', 'nil', 'exempted', 'non_gst'], money: {'nil', 'exempted', 'non_gst'});

const _hsnHeaders = [
  'HSN', 'Description', 'UQC', 'Total Quantity', 'Total Value', 'Rate',
  'Taxable Value', 'Integrated Tax Amount', 'Central Tax Amount',
  'State/UT Tax Amount', 'Cess Amount',
];
const _hsnKeys = [
  'hsn', 'description', 'uqc', 'quantity', 'total_value', 'rate', 'taxable_value',
  'igst', 'cgst', 'sgst', 'cess',
];
const _hsnB2b = _Table('hsn(b2b)', _hsnHeaders, _hsnKeys, money: {'total_value', ..._tax});
const _hsnB2c = _Table('hsn(b2c)', _hsnHeaders, _hsnKeys, money: {'total_value', ..._tax});

const _docs = _Table('docs', [
  'Nature of Document', 'Sr. No. From', 'Sr. No. To', 'Total Number', 'Cancelled',
], ['nature', 'from', 'to', 'total', 'cancelled']);

const _recon = _Table('Reconciliation', ['Check', 'Value', 'Should equal', 'Difference', 'Result'],
    ['check', 'left', 'right', 'difference', 'result'],
    money: {'left', 'right', 'difference'});

const _issues = _Table('Issues', ['Type', 'Bill / series', 'Message'], ['type', 'ref', 'message']);

const _voucherHeaders = [
  'Vch Date', 'Vch No', 'Party Name', 'Short Add', 'Total Taxable Value',
  'Integrated Tax', 'Central Tax', 'State/UT Tax', 'Cess',
];
const _voucherKeys = [
  'date', 'number', 'party', 'short_add', 'taxable_value', 'igst', 'cgst', 'sgst', 'cess',
];

class GstPackScreen extends StatefulWidget {
  const GstPackScreen({super.key});

  @override
  State<GstPackScreen> createState() => _GstPackScreenState();
}

class _GstPackScreenState extends State<GstPackScreen> {
  // Last month by default: that's the one being filed.
  GstPeriod _period = GstPeriod.current().shifted(-1);
  Map<String, dynamic>? _pack;
  bool _loading = false;
  String? _error;

  String get _mmyyyy => DateFormat('MMyyyy').format(_period.from);

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await api.getGstPack(_period.slug);
      if (mounted) setState(() => _pack = p);
    } catch (e) {
      if (mounted) setState(() => _error = api.sanitizeUiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> get _g1 => Map<String, dynamic>.from(_pack!['gstr1'] as Map);
  List _list(Object? v) => (v as List?) ?? const [];

  // --- Sheets ----------------------------------------------------------------

  List<List<Object?>> _b2csSummaryRows() {
    final s = Map<String, dynamic>.from(_g1['b2cs_summary'] as Map);
    return [
      ['b2cs summary', 'Amount'],
      ['Total taxable value', _n(s['taxable_value'])],
      ['Total tax', _n(s['total_tax'])],
      ['Integrated Tax', _n(s['igst'])],
      ['Central Tax', _n(s['cgst'])],
      ['State/UT Tax', _n(s['sgst'])],
    ];
  }

  List<List<Object?>> _gstr3bRows() {
    final b = Map<String, dynamic>.from(_pack!['business'] as Map);
    final g = Map<String, dynamic>.from(_pack!['gstr3b'] as Map);
    final rows = <List<Object?>>[
      ['GSTR-3B Detailed Report'],
      ['Business', b['name']],
      ['GSTIN', b['gstin']],
      ['Period', _period.label],
      [],
    ];
    for (final s in _list(g['sections']).cast<Map>()) {
      final t = Map<String, dynamic>.from(s['totals'] as Map);
      rows
        ..add(['${s['key']}  ${s['title']}'])
        ..add([if (s['note'] != null) s['note']])
        ..add(_voucherHeaders);
      for (final r in _list(s['rows']).cast<Map>()) {
        rows.add([
          for (final k in _voucherKeys) _tax.contains(k) ? _n(r[k]) : r[k],
        ]);
      }
      rows
        ..add(['Totals', '', '', '', for (final k in _voucherKeys.skip(4)) _n(t[k])])
        ..add([]);
    }
    rows
      ..add(['Summary'])
      ..add(['Head', 'Tax payable (3.1)', 'Net ITC (4C)', 'Net liability']);
    for (final h in _list(g['summary']).cast<Map>()) {
      rows.add([h['head'], _n(h['payable']), _n(h['net_itc']), _n(h['net_liability'])]);
    }
    return rows;
  }

  List<XlsxSheet> _allSheets() => [
        XlsxSheet('b2b', _b2b.sheetRows(_list(_g1['b2b']))),
        XlsxSheet('b2cs', _b2cs.sheetRows(_list(_g1['b2cs']))),
        XlsxSheet('b2cs summary', _b2csSummaryRows()),
        XlsxSheet('cdnr', _cdnr.sheetRows(_list(_g1['cdnr']))),
        XlsxSheet('exemp', _exemp.sheetRows(_list(_g1['exemp']))),
        XlsxSheet('hsn(b2b)', _hsnB2b.sheetRows(_list(_g1['hsn_b2b']))),
        XlsxSheet('hsn(b2c)', _hsnB2c.sheetRows(_list(_g1['hsn_b2c']))),
        XlsxSheet('docs', _docs.sheetRows(_list(_g1['docs']))),
        XlsxSheet('gstr3b_detailed', _gstr3bRows()),
        XlsxSheet('Reconciliation', _recon.sheetRows(_list(_pack!['reconciliation']))),
        XlsxSheet('Issues', _issues.sheetRows(_list(_pack!['issues']))),
      ];

  /// Each report's own file: name → bytes. One sheet each (b2cs carries its
  /// summary on a second sheet, outside the upload format).
  Map<String, Uint8List> _files() {
    final s = {for (final x in _allSheets()) x.name: x};
    Uint8List one(String n) => buildXlsxBook([s[n]!]);
    return {
      'b2b_$_mmyyyy.xlsx': one('b2b'),
      'b2cs_$_mmyyyy.xlsx': buildXlsxBook([s['b2cs']!, s['b2cs summary']!]),
      'cdnr_$_mmyyyy.xlsx': one('cdnr'),
      'exemp_$_mmyyyy.xlsx': one('exemp'),
      'hsn_b2b_$_mmyyyy.xlsx': one('hsn(b2b)'),
      'hsn_b2c_$_mmyyyy.xlsx': one('hsn(b2c)'),
      'docs_$_mmyyyy.xlsx': one('docs'),
      'gstr3b_detailed_$_mmyyyy.xlsx': one('gstr3b_detailed'),
    };
  }

  // --- Downloads ---------------------------------------------------------------

  Future<void> _save(Uint8List bytes, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await saveFile(bytes, name)) {
        messenger.showSnackBar(SnackBar(content: Text('Saved $name')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('Could not save: ${api.sanitizeUiErrorMessage(e)}')));
    }
  }

  /// Everything in one zip, laid out `Business/F.Y.2026-27/Dec 26/`.
  Future<void> _downloadAll() async {
    final b = Map<String, dynamic>.from(_pack!['business'] as Map);
    final client = '${b['name'] ?? 'Business'}'
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
        .trim();
    final m = _period.from;
    final fyStart = m.month >= 4 ? m.year : m.year - 1;
    final fy = 'F.Y.$fyStart-${(fyStart + 1) % 100}';
    final dir = '$client/$fy/${DateFormat('MMM yy').format(m)}';

    final archive = Archive();
    _files().forEach((name, bytes) => archive.add(ArchiveFile('$dir/$name', bytes.length, bytes)));
    final book = buildXlsxBook(_allSheets());
    archive.add(ArchiveFile('$dir/GST_$_mmyyyy.xlsx', book.length, book));
    final json = utf8.encode(const JsonEncoder.withIndent('  ').convert(_pack!['portal_json']));
    archive.add(ArchiveFile('$dir/GSTR1_$_mmyyyy.json', json.length, json));
    await _save(ZipEncoder().encodeBytes(archive), 'GST_${client}_$_mmyyyy.zip');
  }

  // --- UI ----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final pack = _pack;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [
        ShellAppBar(
          title: const Text('GST reports pack'),
          actions: [
            if (pack != null)
              TextButton.icon(
                onPressed: _downloadAll,
                icon: const Icon(Icons.download_outlined),
                label: const Text('Download all'),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous month',
              onPressed: () => setState(() {
                _period = _period.shifted(-1);
                _pack = null;
              }),
            ),
            Expanded(
              child: Text(_period.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Next month',
              onPressed: _period.isPast
                  ? () => setState(() {
                        _period = _period.shifted(1);
                        _pack = null;
                      })
                  : null,
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: _loading ? null : _generate,
              icon: _loading
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.play_arrow_outlined),
              label: const Text('Generate GST Reports'),
            ),
          ]),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_error!, style: const TextStyle(color: AppColors.error)),
          ),
        if (pack != null) Expanded(child: _tabs()),
      ]),
    );
  }

  Widget _tabs() {
    final g1 = _g1;
    final issues = _list(_pack!['issues']);
    final fails = _list(_pack!['reconciliation']).cast<Map>().where((c) => c['result'] == 'FAIL').length;
    final tabs = <(String, Widget)>[
      ('b2b', _tablePage(_b2b, g1['b2b'], 'b2b_$_mmyyyy.xlsx')),
      ('b2cs', _tablePage(_b2cs, g1['b2cs'], 'b2cs_$_mmyyyy.xlsx',
          extra: _summaryCard(Map<String, dynamic>.from(g1['b2cs_summary'] as Map)))),
      ('cdnr', _tablePage(_cdnr, g1['cdnr'], 'cdnr_$_mmyyyy.xlsx')),
      ('exemp', _tablePage(_exemp, g1['exemp'], 'exemp_$_mmyyyy.xlsx')),
      ('hsn(b2b)', _tablePage(_hsnB2b, g1['hsn_b2b'], 'hsn_b2b_$_mmyyyy.xlsx')),
      ('hsn(b2c)', _tablePage(_hsnB2c, g1['hsn_b2c'], 'hsn_b2c_$_mmyyyy.xlsx')),
      ('docs', _tablePage(_docs, g1['docs'], 'docs_$_mmyyyy.xlsx')),
      ('GSTR-3B', _gstr3bPage()),
      (fails == 0 ? 'Reconciliation ✓' : 'Reconciliation ($fails)',
          _tablePage(_recon, _pack!['reconciliation'], null)),
      ('Issues (${issues.length})', _tablePage(_issues, issues, null)),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(children: [
        TabBar(isScrollable: true, tabs: [for (final t in tabs) Tab(text: t.$1)]),
        Expanded(child: TabBarView(children: [for (final t in tabs) t.$2])),
      ]),
    );
  }

  Widget _tablePage(_Table t, Object? rows, String? file, {Widget? extra}) {
    final list = _list(rows);
    final hasTax = t.keys.contains('taxable_value');
    return ListView(padding: const EdgeInsets.all(16), children: [
      GstCard(
        title: '${t.name} — ${list.length} row${list.length == 1 ? '' : 's'}',
        trailing: file == null
            ? null
            : TextButton.icon(
                onPressed: () {
                  final f = _files()[file];
                  if (f != null) _save(f, file);
                },
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Download'),
              ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (hasTax && list.isNotEmpty)
            GstKv('Total taxable value',
                _money.format(list.cast<Map>().fold<double>(0, (s, r) => s + _n(r['taxable_value']))),
                bold: true),
          GstTable(headers: t.headers, rows: t.screenRows(list)),
        ]),
      ),
      if (extra != null) ...[const SizedBox(height: 16), extra],
    ]);
  }

  Widget _summaryCard(Map<String, dynamic> s) => GstCard(
        title: 'b2cs summary (not part of the upload)',
        child: Column(children: [
          GstKv('Total taxable value', _money.format(_n(s['taxable_value']))),
          GstKv('Total tax', _money.format(_n(s['total_tax'])), bold: true),
          GstKv('Integrated Tax', _money.format(_n(s['igst']))),
          GstKv('Central Tax', _money.format(_n(s['cgst']))),
          GstKv('State/UT Tax', _money.format(_n(s['sgst']))),
        ]),
      );

  Widget _gstr3bPage() {
    final g = Map<String, dynamic>.from(_pack!['gstr3b'] as Map);
    return ListView(padding: const EdgeInsets.all(16), children: [
      GstCard(
        title: 'Net liability',
        trailing: TextButton.icon(
          onPressed: () {
            final name = 'gstr3b_detailed_$_mmyyyy.xlsx';
            _save(_files()[name]!, name);
          },
          icon: const Icon(Icons.download_outlined, size: 18),
          label: const Text('Download'),
        ),
        child: GstTable(
          headers: const ['Head', 'Tax payable (3.1)', 'Net ITC (4C)', 'Net liability'],
          rows: [
            for (final h in _list(g['summary']).cast<Map>())
              [
                '${h['head']}',
                _money.format(_n(h['payable'])),
                _money.format(_n(h['net_itc'])),
                _money.format(_n(h['net_liability'])),
              ],
          ],
        ),
      ),
      for (final s in _list(g['sections']).cast<Map>()) ...[
        const SizedBox(height: 16),
        GstCard(
          title: '${s['key']}  ${s['title']}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (s['note'] != null)
              Text('${s['note']}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            GstTable(headers: _voucherHeaders, rows: [
              for (final r in _list(s['rows']).cast<Map>())
                [
                  for (final k in _voucherKeys)
                    _tax.contains(k) ? _money.format(_n(r[k])) : '${r[k] ?? ''}',
                ],
              if (_list(s['rows']).isNotEmpty)
                [
                  'Totals', '', '', '',
                  for (final k in _voucherKeys.skip(4))
                    _money.format(_n((s['totals'] as Map)[k])),
                ],
            ]),
          ]),
        ),
      ],
    ]);
  }
}
