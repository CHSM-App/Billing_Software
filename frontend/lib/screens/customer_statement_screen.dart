import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart' as api;
import '../providers.dart';
import '../services/statement_export.dart';
import '../widgets/report_page.dart';

final _statementProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, (String, DateTimeRange)>((ref, k) =>
        api.getCustomerStatement(k.$1,
            from: isoDate(k.$2.start), to: isoDate(k.$2.end)));

/// The customer (party) statement: every bill, credit payment and return for
/// one phone in a period, with opening, running and closing balance. Opened
/// from the Credit tab's customer page and from the Customers screen.
class CustomerStatementScreen extends ConsumerStatefulWidget {
  final String phone;
  final String? name;
  const CustomerStatementScreen({super.key, required this.phone, this.name});

  @override
  ConsumerState<CustomerStatementScreen> createState() =>
      _CustomerStatementScreenState();
}

class _CustomerStatementScreenState
    extends ConsumerState<CustomerStatementScreen> {
  ReportPeriod _period = periodFor(ReportPreset.thisMonth);
  String _search = '';

  static const _cols = [
    ReportCol('Date', 62, left: true),
    ReportCol('Particulars', 170, left: true),
    ReportCol('Debit', 66),
    ReportCol('Credit', 66),
    ReportCol('Balance', 70),
  ];

  String get _who {
    final n = widget.name?.trim() ?? '';
    return n.isEmpty ? widget.phone : '$n (${widget.phone})';
  }

  @override
  Widget build(BuildContext context) {
    final key = (widget.phone, _period.range);
    final data = ref.watch(_statementProvider(key));
    final d = data.valueOrNull;
    return ReportShell(
      title: 'Statement',
      period: _period,
      onPeriod: (p) => setState(() => _period = p),
      onSearch: (v) => setState(() => _search = v),
      searchHint: 'Search bill or payment',
      onRefresh: () => ref.invalidate(_statementProvider(key)),
      onExport: d == null
          ? null
          : () => exportReport(context,
              name: 'Statement-${widget.phone}',
              xlsx: () => StatementExport.xlsx(d),
              pdf: () => StatementExport.pdf(d,
                  businessName: ref.read(businessNameProvider),
                  customer: _who,
                  period: periodLabel(_period.range))),
      data: data,
      body: (d) {
        final q = _search.toLowerCase();
        final lines = StatementExport.lines(d)
            .where((r) => StatementExport.particulars(r).toLowerCase().contains(q))
            .toList();
        return Column(children: [
          reportNote(_who),
          reportNote('Debit = billed, Credit = paid or returned. '
              'Balance is what the customer owes.'),
          Expanded(
            child: ReportGrid(
              cols: _cols,
              rows: [
                ['', 'Opening balance', '', '', reportMoney(d['opening'])],
                for (final r in lines)
                  [
                    StatementExport.date(r),
                    StatementExport.particulars(r),
                    reportNum(r['debit']) == 0 ? '' : reportMoney(r['debit']),
                    reportNum(r['credit']) == 0 ? '' : reportMoney(r['credit']),
                    reportMoney(r['balance']),
                  ],
              ],
              footer: [
                '',
                'Closing balance',
                reportMoney(d['total_debit']),
                reportMoney(d['total_credit']),
                reportMoney(d['closing']),
              ],
            ),
          ),
        ]);
      },
    );
  }
}
