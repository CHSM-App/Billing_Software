import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../providers.dart';
import '../providers/credit_provider.dart';
import '../services/printer_service.dart';
import '../services/receipt_output.dart';
import '../services/receipt_labels.dart';
import '../storage.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/shell_app_bar.dart';
import 'customer_statement_screen.dart';

/// Shows one credit customer's unpaid bills. The cashier/owner selects one or
/// more, then settles them (marks paid with a payment mode) and prints or
/// WhatsApps ONE Payment Receipt listing every bill paid.
class CreditCustomerBillsScreen extends ConsumerStatefulWidget {
  final CreditCustomer customer;

  const CreditCustomerBillsScreen({super.key, required this.customer});

  @override
  ConsumerState<CreditCustomerBillsScreen> createState() =>
      _CreditCustomerBillsScreenState();
}

class _CreditCustomerBillsScreenState
    extends ConsumerState<CreditCustomerBillsScreen> {
  final _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

  List<Bill> _bills = [];
  final Set<String> _selected = {};
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await getCreditCustomerBills(widget.customer.customerPhone);
      final bills = data.map((j) => Bill.fromJson(j)).toList();
      if (!mounted) return;
      setState(() {
        _bills = bills;
        // Drop selections for bills no longer present.
        _selected.retainWhere((id) => bills.any((b) => b.id == id));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  double get _selectedTotal =>
      _selectedBills.fold(0.0, (s, b) => s + b.amountDue);

  void _toggle(String id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == _bills.length) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(_bills.map((b) => b.id));
      }
    });
  }

  /// The ticked bills — or every bill when none is ticked, so the cashier can
  /// just enter the amount and let it clear the oldest first.
  List<Bill> get _selectedBills => _selected.isEmpty
      ? _bills
      : _bills.where((b) => _selected.contains(b.id)).toList();

  // ── Settlement sheet ────────────────────────────────────────────────────────

  /// Opens the settlement sheet — the credit equivalent of the billing-page
  /// checkout. It lists the merged (read-only) items and total, lets the user
  /// pick the payment mode, then settle with an optional Print / WhatsApp.
  Future<void> _openSettlementSheet() async {
    if (_bills.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _SettlementSheet(
        bills: _selectedBills,
        onConfirm: (mode, action, payments) =>
            _confirmSettlement(mode, action, payments),
      ),
    );
  }

  /// Pays [payments] (per bill: its whole due or part of it, and when) in
  /// [mode], then performs [action] (print / whatsapp). Closes the sheet and
  /// this screen on success.
  Future<void> _confirmSettlement(String mode, _SettleAction action,
      List<CreditPaymentInput> payments) async {
    final l10n = context.l10n;

    setState(() => _busy = true);
    try {
      final res = await settleCreditBills(payments, mode);
      if (!mounted) return;
      // The one Payment Receipt for this payment: every bill paid, what was
      // paid on each now and what each still owes.
      final raw = res['settlement'];
      final settlement = raw is Map<String, dynamic>
          ? CreditSettlement.fromJson(raw)
          : null;

      // Fulfil the chosen delivery, best-effort — settlement already succeeded.
      if (settlement != null) {
        if (action == _SettleAction.print) {
          await _printSettlement(settlement);
        } else if (action == _SettleAction.whatsapp) {
          await _sendWhatsAppSettlement(settlement);
        }
      }
      if (!mounted) return;

      _showSnack(l10n.creditSettledSuccess);
      ref.read(creditCustomersProvider.notifier).refreshSilently();
      Navigator.pop(context); // close the sheet
      if (mounted) Navigator.pop(context); // leave this customer
    } on ApiException catch (e) {
      if (mounted) _showSnack(e.message, isError: true);
    } catch (_) {
      if (mounted) _showSnack(l10n.creditSettleFailed, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── Print (one Payment Receipt) ─────────────────────────────────────────────

  /// Prints ONE Payment Receipt for the whole payment, however many bills it
  /// paid: each bill's number, date, amount, what was paid on it now and any
  /// balance it still owes, then the total received.
  Future<void> _printSettlement(CreditSettlement settlement) async {
    final l10n = context.l10n;
    // PDF sizes (A5/A4) open the OS print dialog and need no thermal printer;
    // only require a paired printer for the thermal sizes.
    final pdfSelected = await ReceiptOutput.isPdfSelected();
    if (!pdfSelected) {
      final printer = await PrinterService.instance.getActivePrinter();
      if (printer == null) {
        if (mounted) _showSnack(l10n.historyNoPrinterConfigured, isError: true);
        return;
      }
    }
    final businessName = ref.read(businessNameProvider);
    final labels = ReceiptLabels.from(l10n, ref.read(localeProvider).code);
    // Address, phone + FSSAI print whenever available; GSTIN only when GST is
    // enabled (else gstin stays null → non-GST receipt is as before).
    final profile = await getGstProfile();
    final addr = profile['business_address'] ?? '';
    final ph = profile['business_phone'] ?? '';
    final fss = profile['fssai_number'] ?? '';
    final gstEnabled = ref.read(gstEnabledProvider);
    final String? address = addr.isNotEmpty ? addr : null;
    final String? phone = ph.isNotEmpty ? ph : null;
    final String? fssai = fss.isNotEmpty ? fss : null;
    String? gstin;
    if (gstEnabled) {
      final g = profile['gst_number'] ?? '';
      gstin = g.isNotEmpty ? g : null;
    }
    try {
      await ReceiptOutput.emitSettlement(settlement,
          businessName: businessName,
          businessAddress: address,
          businessPhone: phone,
          businessGstin: gstin,
          businessFssai: fssai,
          labels: labels);
      if (mounted) _showSnack(l10n.billingPrintSuccess);
    } on PrinterException catch (e) {
      if (e.message == 'No printer configured') return;
      if (mounted) _showSnack(l10n.billingPrintFailed(e.message), isError: true);
    } catch (e) {
      if (mounted) _showSnack(l10n.billingPrintFailed('$e'), isError: true);
    }
  }

  // ── WhatsApp ────────────────────────────────────────────────────────────────

  /// ONE message for the whole payment (every bill + total received), linking
  /// to its Payment Receipt. The backend decides API vs deeplink per its
  /// whatsapp_mode: 'api' sends server-side; 'deeplink' returns phone +
  /// message and we open the cashier's WhatsApp with it.
  Future<void> _sendWhatsAppSettlement(CreditSettlement settlement) async {
    final l10n = context.l10n;
    try {
      final data = await whatsAppSettlement(settlement.id);
      if (data['mode'] == 'api') return; // sent server-side; nothing to open
      final phone = (data['phone'] ?? '').toString();
      final message = (data['message'] ?? '').toString();
      if (phone.isEmpty) return;
      final text = Uri.encodeComponent(message);
      // Try whatsapp:// first (most reliable when installed), then wa.me.
      for (final uri in [
        Uri.parse('whatsapp://send?phone=$phone&text=$text'),
        Uri.parse('https://wa.me/$phone?text=$text'),
      ]) {
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            break;
          }
        } catch (_) {
          // try next candidate
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        _showSnack(l10n.billingWhatsappFailedWithError(e.message),
            isError: true);
      }
    } catch (_) {
      if (mounted) _showSnack(l10n.billingWhatsappFailed, isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = (widget.customer.customerName != null &&
            widget.customer.customerName!.trim().isNotEmpty)
        ? widget.customer.customerName!.trim()
        : widget.customer.customerPhone;
    final allSelected =
        _bills.isNotEmpty && _selected.length == _bills.length;

    return Scaffold(
      body: Column(children: [
        ShellAppBar(
          title: Text(name),
          actions: [
            IconButton(
              icon: const Icon(Icons.receipt_long_outlined),
              tooltip: l10n.customerStatement,
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => CustomerStatementScreen(
                          phone: widget.customer.customerPhone,
                          name: widget.customer.customerName))),
            ),
            if (_bills.isNotEmpty)
              TextButton(
                onPressed: _toggleAll,
                child: Text(allSelected ? l10n.commonClear : l10n.creditSelectAll),
              ),
          ],
        ),
        Expanded(child: _buildBody(l10n)),
        if (_bills.isNotEmpty) _buildActionBar(l10n),
      ]),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return AppErrorWidget(error: _error!, onRetry: _load);
    }
    if (_bills.isEmpty) {
      return Center(
        child: Text(l10n.creditEmpty,
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.space12),
      itemCount: _bills.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.space8),
      itemBuilder: (context, i) {
        final bill = _bills[i];
        final selected = _selected.contains(bill.id);
        final itemCount = bill.items.fold<double>(0, (s, it) => s + it.quantity);
        return Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
            side: BorderSide(
                color: selected ? AppColors.primary : AppColors.border,
                width: selected ? 1.5 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.medium),
            onTap: () => _toggle(bill.id),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.space12),
              child: Row(
                children: [
                  Checkbox(
                    value: selected,
                    onChanged: (_) => _toggle(bill.id),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(bill.billNumber,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                          '${_dateFmt.format(bill.billDate.toLocal())} · ${l10n.openOrdersItemCount(itemCount.toInt())}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '₹${bill.amountDue.toStringAsFixed(2)}',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionBar(AppLocalizations l10n) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.space12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.creditSelectedTotal(_selectedTotal.toStringAsFixed(2)),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: AppSpacing.space8),
              // Single action: open the settlement sheet (payment mode +
              // Print / WhatsApp), mirroring the billing-page checkout.
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      (_busy || _bills.isEmpty) ? null : _openSettlementSheet,
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline),
                  label: Text(l10n.creditMarkPaid),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.space12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which delivery to perform after settling. Both settle the bills; they only
/// differ in how the receipt is delivered.
enum _SettleAction { print, whatsapp }

/// The settlement sheet — the credit equivalent of the billing checkout.
/// Shows the merged items (read-only), the total and a payment-mode selector,
/// then settles via Print / WhatsApp / plain Confirm. Items are NOT editable.
/// Splits [amount] over [bills] oldest first: each bill takes what it owes
/// until the money runs out, so the last one reached may be paid in part.
/// Returns bill id → share (0 for bills the money does not reach).
@visibleForTesting
Map<String, double> allocateOldestFirst(List<Bill> bills, double amount) {
  final sorted = [...bills]..sort((a, b) => a.billDate.compareTo(b.billDate));
  var left = amount;
  final out = <String, double>{};
  for (final b in sorted) {
    final share = left <= 0.004 ? 0.0 : (left < b.amountDue ? left : b.amountDue);
    out[b.id] = double.parse(share.toStringAsFixed(2));
    left = double.parse((left - share).toStringAsFixed(2));
  }
  return out;
}

class _SettlementSheet extends StatefulWidget {
  final List<Bill> bills;
  /// [payments] — per bill reached: what is paid on it now, and when.
  final Future<void> Function(String mode, _SettleAction action,
      List<CreditPaymentInput> payments) onConfirm;

  const _SettlementSheet({required this.bills, required this.onConfirm});

  @override
  State<_SettlementSheet> createState() => _SettlementSheetState();
}

class _SettlementSheetState extends State<_SettlementSheet> {
  String _mode = 'cash';
  bool _busy = false;
  final _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');
  // Oldest first — the order the amount clears them in.
  late final List<Bill> _bills = [...widget.bills]
    ..sort((a, b) => a.billDate.compareTo(b.billDate));
  late final double _totalDue =
      double.parse(_bills.fold(0.0, (s, b) => s + b.amountDue).toStringAsFixed(2));
  // The one amount the customer handed over; everything owed by default.
  late final TextEditingController _amount =
      TextEditingController(text: _totalDue.toStringAsFixed(2))
        ..addListener(() => setState(() {}));
  // When each bill was paid: now unless the cashier back-dates it (never
  // before the bill's own date).
  final Map<String, DateTime> _paidAt = {};

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// The amount as typed (never below 0). Not lowered to what is owed — more
  /// than that is refused instead ([_tooMuch]).
  double get _entered {
    final v = double.tryParse(_amount.text.trim()) ?? 0.0;
    return double.parse((v < 0 ? 0 : v).toStringAsFixed(2));
  }

  bool get _tooMuch => _entered > _totalDue + 0.004;

  Map<String, double> get _shares => allocateOldestFirst(_bills, _entered);

  DateTime _paidAtFor(Bill bill) => _paidAt[bill.id] ?? DateTime.now();

  /// Date, then time, picker for when [bill] was paid: from the bill's date
  /// up to now. A time that lands before the bill is pulled up to it.
  Future<void> _pickPaidAt(Bill bill) async {
    final billDate = bill.billDate.toLocal();
    final now = DateTime.now();
    final current = _paidAtFor(bill);
    final day = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(billDate.year, billDate.month, billDate.day),
      lastDate: now,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (time == null || !mounted) return;
    var picked = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (picked.isBefore(billDate)) picked = billDate;
    if (picked.isAfter(now)) picked = now;
    setState(() => _paidAt[bill.id] = picked);
  }

  Future<void> _run(_SettleAction action) async {
    if (_tooMuch) return;
    final shares = _shares;
    final payments = <CreditPaymentInput>[
      for (final b in _bills)
        if (shares[b.id]! > 0.004)
          (billId: b.id, amount: shares[b.id]!, paidAt: _paidAtFor(b)),
    ];
    if (payments.isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.onConfirm(_mode, action, payments);
    } finally {
      // The parent closes this sheet on success; if it's still mounted the
      // settlement failed, so re-enable the buttons.
      if (mounted) setState(() => _busy = false);
    }
  }

  /// One bill in the read-only summary: bill number + date heading, then its
  /// items listed below.
  Widget _buildBillGroup(Bill bill, double share) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final reached = share > 0.004;
    final left = bill.amountDue - share;
    final status = !reached
        ? l10n.creditNotPaid
        : left > 0.004
            ? l10n.creditPartialLeft('₹${left.toStringAsFixed(2)}')
            : l10n.creditPaidFull;
    return Opacity(
      opacity: reached ? 1 : 0.5,
      child: Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.space12, vertical: AppSpacing.space8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Heading: bill number + date, and its share of the amount.
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bill.billNumber,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                        '${_dateFmt.format(bill.billDate.toLocal())} · '
                        '${l10n.creditBillTotal('₹${bill.grandTotal.toStringAsFixed(2)}')} · '
                        '${l10n.billingPrevDueOwes('₹${bill.amountDue.toStringAsFixed(2)}')}',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('₹${share.toStringAsFixed(2)}',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  Text(status,
                      style: theme.textTheme.labelSmall?.copyWith(
                          color: !reached
                              ? AppColors.textSecondary
                              : left > 0.004
                                  ? AppColors.warning
                                  : AppColors.success)),
                ],
              ),
            ],
          ),
          // When this bill was paid — editable, never before the bill.
          if (reached)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _busy ? null : () => _pickPaidAt(bill),
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact),
                icon: const Icon(Icons.event_outlined, size: 16),
                label: Text(l10n.creditPaidOn(
                    _dateFmt.format(_paidAtFor(bill)))),
              ),
            ),
          const SizedBox(height: AppSpacing.space4),
          // Paid on it so far — "Paid in Bill 0012 · Cash  ₹300".
          for (final p in bill.creditPayments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                        '${p.paidInBillNumber != null ? l10n.billingPaidInBill(stripBillPrefix(p.paidInBillNumber!)) : l10n.billingPaidOnCredit} · '
                        '${paymentModeLabel(l10n, p.mode)} · '
                        '${DateFormat('dd MMM').format(p.createdAt.toLocal())}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.success)),
                  ),
                  Text('− ₹${p.amount.toStringAsFixed(2)}',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.success)),
                ],
              ),
            ),
          // Items
          ...bill.items.map((it) {
            final qty = receiptQty(
                it,
                it.quantity.toStringAsFixed(
                    it.quantity == it.quantity.roundToDouble() ? 0 : 2));
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${it.itemName}  ×$qty',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.textSecondary)),
                  ),
                  Text('₹${it.lineTotal.toStringAsFixed(2)}',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            );
          }),
        ],
      ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shares = _shares;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.space16,
          right: AppSpacing.space16,
          top: AppSpacing.space12,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.space16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Grab handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.space12),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(l10n.creditMarkPaid,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.space12),

            // Read-only bills, grouped by bill. Each bill shows its number +
            // date as a heading, with its items listed below. Scrolls if long.
            Flexible(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(AppRadius.small),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.space4),
                  itemCount: _bills.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, thickness: 1),
                  itemBuilder: (_, i) =>
                      _buildBillGroup(_bills[i], shares[_bills[i].id]!),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.space12),

            // The one amount the customer paid — cleared oldest bill first.
            TextField(
              controller: _amount,
              enabled: !_busy,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              decoration: InputDecoration(
                labelText: l10n.creditAmountReceived,
                prefixText: '₹ ',
                errorText: _tooMuch
                    ? l10n.creditAmountMax('₹${_totalDue.toStringAsFixed(2)}')
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.space12),

            // Total
            Row(
              children: [
                Text(l10n.billingNetPayable,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('₹${_entered.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary)),
              ],
            ),
            const SizedBox(height: AppSpacing.space12),

            // Payment mode selector (how the credit is being paid now).
            DropdownButtonFormField<String>(
              value: _mode,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.creditChoosePaymentMode,
                prefixIcon: const Icon(Icons.payments_outlined,
                    size: 18, color: AppColors.textSecondary),
              ),
              items: [
                DropdownMenuItem(value: 'cash', child: Text(l10n.paymentCash)),
                DropdownMenuItem(value: 'upi', child: Text(l10n.paymentUpi)),
                DropdownMenuItem(value: 'card', child: Text(l10n.paymentCard)),
                DropdownMenuItem(value: 'other', child: Text(l10n.paymentOther)),
              ],
              onChanged:
                  _busy ? null : (v) => setState(() => _mode = v ?? 'cash'),
            ),
            const SizedBox(height: AppSpacing.space16),

            // Deliver: WhatsApp / Print — each settles then delivers.
            // Print and WhatsApp — each marks the bills paid AND delivers the
            // receipt. There's no separate "mark paid": choosing either settles.
            if (_busy)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.space12),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _tooMuch ? null : () => _run(_SettleAction.whatsapp),
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: Text(l10n.creditSendWhatsapp),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.space12),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _tooMuch ? null : () => _run(_SettleAction.print),
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: Text(l10n.creditPrint),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.space12),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
