import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../providers.dart';
import '../services/printer_service.dart';
import '../services/receipt_output.dart';
import '../services/receipt_labels.dart';
import '../storage.dart';
import '../theme/app_theme.dart';
import '../utils/text_formatters.dart' show isIndianMobile;
import '../widgets/app_widgets.dart';
import '../widgets/shell_app_bar.dart';
import '../widgets/whatsapp_mark.dart';
import 'bill_returns.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

/// Maps a raw bill status value from the API to a localized display label.
String _billStatusLabel(AppLocalizations l10n, String status) {
  return switch (status) {
    'finalized' => l10n.historyStatusFinalized,
    'voided' => l10n.historyStatusVoided,
    'draft' => l10n.historyStatusDraft,
    _ => status,
  };
}

/// The badge: a held order voided before it was settled was never a bill, so
/// it says so instead of "Voided".
String _billBadgeLabel(AppLocalizations l10n, Bill bill) => bill.isCancelledOrder
    ? l10n.historyStatusOrderCancelled
    : _billStatusLabel(l10n, bill.status);

/// What the bill is called: its number, or — for a held order that never got
/// one — its Order no.
String _billTitle(AppLocalizations l10n, Bill bill) => bill.hasBillNumber
    ? bill.billNumber
    : bill.orderNo != null
        ? l10n.openOrdersOrderNo('${bill.orderNo}')
        : l10n.historyCancelledOrder;

StatusType _billStatusType(String status) => switch (status) {
      'finalized' => StatusType.success,
      'voided' => StatusType.error,
      _ => StatusType.warning,
    };

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _dateFmt = DateFormat('dd MMM yyyy');
  final _timeFmt = DateFormat('hh:mm a');
  final _orderedFmt = DateFormat('dd MMM, hh:mm a');

  // Seeded from the filter: it outlives this screen, so a revisit keeps the
  // query the list is still filtered by.
  late final _searchCtrl =
      TextEditingController(text: ref.read(billFilterProvider).search ?? '');
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Filters the loaded list in place — no refetch, so no debounce needed.
  void _onSearchChanged(String v) =>
      ref.read(billFilterProvider.notifier).setSearch(v);

  Future<void> _pickDateRange() async {
    final filter = ref.read(billFilterProvider);
    final firstDate = DateTime(2020);
    final lastDate = DateTime.now();
    // Clamp the current filter range into [firstDate, lastDate] so the picker
    // never receives an out-of-bounds initialDateRange (which makes it fail
    // silently — this was why "Custom" did nothing after choosing "All").
    DateTime clampD(DateTime d) =>
        d.isBefore(firstDate) ? firstDate : (d.isAfter(lastDate) ? lastDate : d);
    final initStart = clampD(filter.from);
    final initEnd = clampD(filter.to).isBefore(initStart)
        ? initStart
        : clampD(filter.to);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: DateTimeRange(start: initStart, end: initEnd),
    );
    if (picked != null) {
      ref
          .read(billFilterProvider.notifier)
          .setDateRange(picked.start, picked.end);
    }
  }

  void _showBillDetail(Bill bill) {
    final userRole = ref.read(userRoleProvider);
    final businessName = ref.read(businessNameProvider);
    showDialog(
      context: context,
      builder: (_) => BillDetailDialog(
        bill: bill,
        userRole: userRole,
        businessName: businessName,
        onChanged: () => ref.invalidate(billsProvider),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filter = ref.watch(billFilterProvider);
    final billsAsync = ref.watch(billsProvider);

    return Scaffold(
      body: Column(
        children: [
          ShellAppBar(title: Text(l10n.historyBillHistoryTitle)),
          Expanded(child: _buildBody(l10n, billsAsync, filter)),
        ],
      ),
    );
  }

  SliverToBoxAdapter _presetChipsSliver(
          AppLocalizations l10n, BillFilterState filter) =>
      SliverToBoxAdapter(
        child: SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.space16, AppSpacing.space12, AppSpacing.space16, 0),
            children: [
              _presetChip(l10n.historyFilterToday, BillDatePreset.today, filter),
              _presetChip(
                  l10n.historyFilterYesterday, BillDatePreset.yesterday, filter),
              _presetChip(
                  l10n.historyFilterThisMonth, BillDatePreset.thisMonth, filter),
              _presetChip(
                  l10n.historyFilterLastMonth, BillDatePreset.lastMonth, filter),
              _presetChip(l10n.historyFilterAll, BillDatePreset.all, filter),
              _presetChip(
                  l10n.historyFilterCustom, BillDatePreset.custom, filter,
                  onCustom: _pickDateRange),
            ],
          ),
        ),
      );

  Widget _presetChip(
      String label, BillDatePreset preset, BillFilterState filter,
      {Future<void> Function()? onCustom}) {
    final selected = filter.preset == preset;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.space8),
      child: ChoiceChip(
        label: Text(
          label,
          style: AppFont.style(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surface,
        side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border),
        onSelected: (_) {
          if (onCustom != null) {
            onCustom();
          } else {
            ref.read(billFilterProvider.notifier).setPreset(preset);
          }
        },
      ),
    );
  }

  SliverToBoxAdapter _filterRowSliver(
          AppLocalizations l10n, BillFilterState filter) =>
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.space16, AppSpacing.space8,
              AppSpacing.space16, AppSpacing.space8),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: l10n.historySearchBillOrPhone,
                      isDense: true,
                      prefixIcon: const Icon(Icons.search_outlined,
                          size: 18, color: AppColors.textSecondary),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.space16, vertical: 0),
                    ),
                    onChanged: _onSearchChanged,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.space8),
              OutlinedButton.icon(
                onPressed: _pickDateRange,
                icon: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  filter.from == filter.to ||
                          filter.from.isAtSameMomentAs(filter.to)
                      ? _dateFmt.format(filter.from)
                      : '${_dateFmt.format(filter.from)} – ${_dateFmt.format(filter.to)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFont.style(fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.space12, vertical: 0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildBody(AppLocalizations l10n, AsyncValue<List<Bill>> billsAsync,
      BillFilterState filter) {
    // skipLoadingOnReload: a refetch (search, date chip) keeps the list and the
    // search field mounted instead of swapping them for a spinner, which closed
    // the keyboard on every keystroke.
    final body = billsAsync.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(billsProvider);
          await ref.read(billsProvider.future);
        },
        child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
          _presetChipsSliver(l10n, filter),
          _filterRowSliver(l10n, filter),
          SliverFillRemaining(
            child: AppErrorWidget(
              error: e,
              onRetry: () => ref.invalidate(billsProvider),
            ),
          ),
        ]),
      ),
      data: (all) {
        final bills =
            all.where((b) => billMatchesSearch(b, filter.search)).toList();
        if (bills.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(billsProvider);
              await ref.read(billsProvider.future);
            },
            child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
              _presetChipsSliver(l10n, filter),
          _filterRowSliver(l10n, filter),
              SliverFillRemaining(
                child: EmptyState(
                  icon: Icons.receipt_long_outlined,
                  message: l10n.historyNoBillsForPeriod,
                ),
              ),
            ]),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(billsProvider);
            await ref.read(billsProvider.future);
          },
          child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
            _presetChipsSliver(l10n, filter),
          _filterRowSliver(l10n, filter),
            _billsSliver(l10n, bills),
          ]),
        );
      },
    );
    // Always the Stack: wrapping [body] only while refetching changed its
    // parent, which rebuilt the search field and closed the keyboard.
    return Stack(children: [
      body,
      if (billsAsync.isLoading && billsAsync.hasValue)
        const Positioned(
            top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 2)),
    ]);
  }

  /// Responsive bill list: single column on phones, a grid (2–3 columns) on
  /// wider screens so large displays don't waste horizontal space.
  Widget _billsSliver(AppLocalizations l10n, List<Bill> bills) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.space16, 0, AppSpacing.space16, AppSpacing.space32),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.crossAxisExtent;
          // Aim for ~360px per card; cap at 3 columns.
          final columns = width >= 1100
              ? 3
              : width >= 720
                  ? 2
                  : 1;
          if (columns == 1) {
            return SliverList.separated(
              itemCount: bills.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.space8),
              itemBuilder: (_, i) => _buildBillCard(l10n, bills[i]),
            );
          }
          return SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: AppSpacing.space8,
              crossAxisSpacing: AppSpacing.space8,
              mainAxisExtent: 84,
            ),
            delegate: SliverChildBuilderDelegate(
              (_, i) => _buildBillCard(l10n, bills[i]),
              childCount: bills.length,
            ),
          );
        },
      ),
    );
  }

  Widget _buildBillCard(AppLocalizations l10n, Bill bill) {
    return AppCard(
      onTap: () => _showBillDetail(bill),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.space16, vertical: AppSpacing.space8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(_billTitle(l10n, bill),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                    const SizedBox(width: AppSpacing.space8),
                    StatusBadge(
                      label: _billBadgeLabel(l10n, bill),
                      status: _billStatusType(bill.status),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.historyBillMeta(
                    // A held bill is listed under the day it was settled; its
                    // order time rides along (in the meta line — the card's
                    // height is fixed).
                    bill.wasHeld
                        ? '${_timeFmt.format(bill.billDate.toLocal())}  ·  '
                            '${l10n.historyOrderedAt(_orderedFmt.format(bill.createdAt.toLocal()))}'
                        : _timeFmt.format(bill.billDate.toLocal()),
                    paymentModeLabel(l10n, bill.paymentMode),
                    l10n.historyItemCount(bill.items.length),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                // Customer and biller share one line — the card's height is
                // fixed, so "Billed by" must not add a row of its own.
                if (bill.customerName != null || bill.billedByName != null)
                  Text(
                      [
                        if (bill.customerName != null) bill.customerName!,
                        if (bill.billedByName != null)
                          l10n.historyBilledBy(bill.billedByName!),
                      ].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₹${bill.grandTotal.toStringAsFixed(2)}',
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (bill.discountAmount > 0)
                Text(
                  '₹${bill.total.toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        decoration: TextDecoration.lineThrough,
                      ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bill detail dialog
// ---------------------------------------------------------------------------
class BillDetailDialog extends StatelessWidget {
  final Bill bill;
  final String userRole;
  final String businessName;
  /// Reloads the history list — after a void, or after a typed phone was saved.
  final VoidCallback onChanged;

  const BillDetailDialog({
    required this.bill,
    required this.userRole,
    required this.businessName,
    required this.onChanged,
  });

  /// Asks why — a preset or a typed reason — and voids. The reason is saved
  /// on the bill and shown on it here.
  Future<void> _void(BuildContext context) async {
    final l10n = context.l10n;
    final presets = [
      l10n.voidReasonCustomerCancelled,
      l10n.voidReasonWrongItems,
      l10n.voidReasonWrongPrice,
      l10n.voidReasonWrongPayment,
      l10n.voidReasonDuplicate,
    ];
    final typed = TextEditingController();
    String? picked;
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final value = typed.text.trim().isNotEmpty ? typed.text.trim() : picked;
          return AlertDialog(
            title: Text(l10n.historyVoidBill),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.historyVoidConfirmBody(_billTitle(l10n, bill))),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final p in presets)
                      // Colours set here, as on the cancel-KOT dialog: the
                      // theme's chip label is white in a dialog.
                      ChoiceChip(
                        label: Text(p),
                        selected: picked == p,
                        onSelected: (_) => setLocal(() {
                          picked = p;
                          typed.clear();
                        }),
                        showCheckmark: false,
                        selectedColor: AppColors.primary.withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                            color: picked == p
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            fontWeight: picked == p
                                ? FontWeight.w700
                                : FontWeight.normal),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: typed,
                    maxLength: 200,
                    decoration:
                        InputDecoration(hintText: l10n.historyVoidReasonHint),
                    onChanged: (_) => setLocal(() => picked = null),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.commonCancel)),
              TextButton(
                onPressed: value == null ? null : () => Navigator.pop(ctx, value),
                child: Text(l10n.historyVoid,
                    style: TextStyle(
                        color: value == null
                            ? AppColors.textSecondary
                            : AppColors.error)),
              ),
            ],
          );
        },
      ),
    );
    // Not disposed: showDialog returns as the dialog STARTS closing, and its
    // exit animation still builds this field — disposing here threw "used
    // after being disposed". It holds nothing native; GC takes it.
    if (reason == null || !context.mounted) return;
    try {
      await voidBill(bill.id, reason: reason);
      if (!context.mounted) return;
      Navigator.pop(context);
      onChanged();
    } on ApiException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sanitizeUiErrorMessage(e)), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _returnItems(BuildContext context) async {
    final number = await showReturnItemsSheet(context, bill);
    if (number == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final saved = context.l10n.returnSaved(number);
    Navigator.pop(context);
    onChanged();
    messenger.showSnackBar(SnackBar(content: Text(saved)));
  }

  /// Re-sends the receipt over WhatsApp. A bill settled without a phone asks
  /// for one first; the backend stores it on the bill.
  Future<void> _whatsApp(BuildContext context) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void snack(String msg, {bool error = false}) => messenger.showSnackBar(
        SnackBar(
            content: Text(msg),
            backgroundColor: error ? AppColors.error : null));

    String? typedPhone;
    if (bill.customerPhone?.trim().isNotEmpty != true) {
      typedPhone = await showDialog<String>(
          context: context, builder: (_) => const _PhonePromptDialog());
      if (typedPhone == null || !context.mounted) return;
    }
    Navigator.pop(context);

    try {
      final data = await whatsAppBill(bill.id, phone: typedPhone);
      if (typedPhone != null) onChanged(); // bill now carries the phone
      // Paid API mode: the backend already sent it.
      if (data['mode'] == 'api') {
        snack(l10n.billingWhatsappSent);
        return;
      }
      final phone = (data['phone'] ?? '').toString();
      final text = Uri.encodeComponent((data['message'] ?? '').toString());
      for (final uri in [
        Uri.parse('whatsapp://send?phone=$phone&text=$text'),
        Uri.parse('https://wa.me/$phone?text=$text'),
      ]) {
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            return;
          }
        } catch (_) {
          // try the next candidate
        }
      }
      snack(l10n.billingWhatsappFailed, error: true);
    } on ApiException catch (e) {
      snack(l10n.billingWhatsappFailedWithError(sanitizeUiErrorMessage(e)),
          error: true);
    } catch (_) {
      snack(l10n.billingWhatsappFailed, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Row(
        children: [
          Expanded(
            child: Text(_billTitle(l10n, bill),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          StatusBadge(
            label: _billBadgeLabel(l10n, bill),
            status: _billStatusType(bill.status),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                DateFormat('dd MMM yyyy, hh:mm a')
                    .format(bill.billDate.toLocal()),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              if (bill.wasHeld)
                Text(
                  l10n.historyOrderedAt(DateFormat('dd MMM yyyy, hh:mm a')
                      .format(bill.createdAt.toLocal())),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              if (bill.billedByName != null)
                Text(
                  l10n.historyBilledBy(bill.billedByName!),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              if (bill.status == 'voided' && bill.voidReason != null)
                Text(
                  l10n.historyVoidReason(bill.voidReason!),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.error),
                ),
              if (bill.customerName != null) ...[
                const SizedBox(height: AppSpacing.space4),
                Text(bill.customerName!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium),
              ],
              if (bill.customerPhone != null)
                Text(bill.customerPhone!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary)),
              // Extra fields captured at billing (e.g. "Vehicle No: MH07…").
              for (final e in bill.warrantyExtraData)
                if (e.value.isNotEmpty)
                  Text('${e.label}: ${e.value}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpacing.space16),
              ...bill.items.map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    // Name wraps in its own column; "× 12 pkt" stays one
                    // unit so the unit never drops onto a line by itself.
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.receiptName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space8),
                        Text(
                          '× ${receiptQty(item, formatQty(item.quantity))}',
                          softWrap: false,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                        const SizedBox(width: AppSpacing.space12),
                        Text(
                          '₹${item.lineTotal.toStringAsFixed(2)}',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )),
              const Divider(height: AppSpacing.space24),
              // Total Amount already includes tax and any additional charges,
              // so break those out above it whenever either is present.
              if (bill.taxAmount > 0 || bill.additionalCharges.isNotEmpty) ...[
                _row(context, l10n.billingSubtotal,
                    '₹${bill.subtotal.toStringAsFixed(2)}'),
                if (bill.taxAmount > 0)
                  _row(context, l10n.billingTax,
                      '₹${bill.taxAmount.toStringAsFixed(2)}'),
                for (final c in bill.additionalCharges)
                  _row(context, c.name, '+ ₹${c.amount.toStringAsFixed(2)}'),
                const SizedBox(height: AppSpacing.space4),
              ],
              _row(context, l10n.billingTotalAmount,
                  '₹${bill.total.toStringAsFixed(2)}',
                  bold: bill.discountAmount == 0 && bill.roundOff == 0),
              if (bill.discountAmount > 0) ...[
                const SizedBox(height: 4),
                _row(context, l10n.billingDiscount,
                    '− ₹${bill.discountAmount.toStringAsFixed(2)}',
                    valueColor: const Color(0xFF16A34A)),
              ],
              if (bill.roundOff != 0) ...[
                const SizedBox(height: 4),
                _row(context, l10n.billingRoundOff,
                    '${bill.roundOff < 0 ? '− ' : '+ '}₹${bill.roundOff.abs().toStringAsFixed(2)}'),
              ],
              if (bill.discountAmount > 0 || bill.roundOff != 0) ...[
                const Divider(height: AppSpacing.space12),
                _row(context, l10n.billingNetPayable,
                    '₹${bill.grandTotal.toStringAsFixed(2)}',
                    bold: true),
              ],
              // Old credit bills paid off with this one, then the total
              // handed over.
              if (bill.collected.isNotEmpty) ...[
                for (final c in bill.collected)
                  _row(
                      context,
                      '${l10n.billingPreviousDue} · ${l10n.billingPrevDueBill(c.displayNumber)}',
                      '+ ₹${c.amount.toStringAsFixed(2)}'),
                _row(context, l10n.billingTotalPaid,
                    '₹${bill.totalPaid.toStringAsFixed(2)}',
                    bold: true),
              ],
              const SizedBox(height: AppSpacing.space4),
              // One tender: "Payment  Cash". Several (a split, or old dues
              // collected): one line per part — joined into a single value
              // they ran off the side of a phone-width dialog.
              if (bill.tendered.length == 1 && bill.collected.isEmpty)
                _row(context, l10n.historyPayment,
                    paymentModeLabel(l10n, bill.tendered.first.mode))
              else ...[
                _row(context, l10n.historyPayment, ''),
                for (final p in bill.tendered)
                  _row(context, '   ${paymentModeLabel(l10n, p.mode)}',
                      '₹${p.amount.toStringAsFixed(2)}'),
              ],
              // A credit bill: each payment made on it since — "Paid in Bill
              // 0012 · Cash" — and what it still owes.
              for (final p in bill.creditPayments)
                _row(
                    context,
                    '${p.paidInBillNumber != null ? l10n.billingPaidInBill(stripBillPrefix(p.paidInBillNumber!)) : l10n.billingPaidOnCredit}'
                    ' · ${paymentModeLabel(l10n, p.mode)} · ${DateFormat('dd MMM yyyy').format(p.createdAt.toLocal())}',
                    '− ₹${p.amount.toStringAsFixed(2)}'),
              if (bill.isUnpaidCredit &&
                  (bill.creditAmount != null || bill.creditPayments.isNotEmpty))
                _row(context, l10n.billingBalanceDue,
                    '₹${bill.amountDue.toStringAsFixed(2)}',
                    bold: true),
              // Credit notes against this bill (sales returns).
              if (bill.status == 'finalized')
                BillReturnsSection(
                    bill: bill,
                    userRole: userRole,
                    businessName: businessName,
                    onChanged: onChanged),
            ],
          ),
        ),
      ),
      // A Wrap, not plain actions: four buttons don't fit a phone-width
      // dialog, and AlertDialog would stack them one per line.
      actions: [
        Wrap(alignment: WrapAlignment.end, children: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonClose)),
        // A draft is an unsettled order — nothing to reprint yet.
        if (bill.status != 'draft')
        TextButton(
          onPressed: () async {
            // Read before the pop — the dialog's context is gone after it.
            final gstOn = ProviderScope.containerOf(context, listen: false)
                .read(gstEnabledProvider);
            Navigator.pop(context);
            final labels = ReceiptLabels.from(
                l10n, Localizations.localeOf(context).languageCode);
            // Address, phone + FSSAI print whenever available. GSTIN prints only
            // when the bill carries tax; otherwise it stays null and the receipt
            // is a plain (non-GST) receipt as before.
            final profile = await getGstProfile();
            final addr = profile['business_address'] ?? '';
            final ph = profile['business_phone'] ?? '';
            final fss = profile['fssai_number'] ?? '';
            final sac = profile['default_sac_code'] ?? '';
            final String? address = addr.isNotEmpty ? addr : null;
            final String? phone = ph.isNotEmpty ? ph : null;
            final String? fssai = fss.isNotEmpty ? fss : null;
            // A taxed bill reprints as a GST bill only while GST Invoices is
            // on — turned off, it's a plain receipt (no GSTIN, no CGST/SGST).
            final billHasGst = gstOn && bill.taxAmount > 0;
            String? gstin;
            if (billHasGst) {
              final g = profile['gst_number'] ?? '';
              gstin = g.isNotEmpty ? g : null;
            }
            try {
              await ReceiptOutput.emit([bill],
                  businessName: businessName,
                  businessAddress: address,
                  businessPhone: phone,
                  businessGstin: gstin,
                  businessFssai: fssai,
                  defaultSacCode: sac.isNotEmpty ? sac : null,
                  gstEnabled: billHasGst,
                  labels: labels);
            } on PrinterException catch (e) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(e.message == 'No printer configured'
                    ? l10n.historyNoPrinterConfigured
                    : l10n.billingPrintFailed(e.message)),
                backgroundColor: AppColors.error,
              ));
            }
          },
          child: Text(l10n.historyReprint),
        ),
        // Only a settled bill goes to the customer: a draft can still change
        // and a voided bill is no longer owed.
        if (bill.status == 'finalized')
          TextButton.icon(
            onPressed: () => _whatsApp(context),
            icon: const WhatsAppMark(size: 18),
            label: Text(l10n.billingWhatsapp),
          ),
        if (bill.status == 'finalized' &&
            (userRole == 'owner' || userRole == 'cashier'))
          TextButton(
            onPressed: () => _returnItems(context),
            child: Text(l10n.returnItemsAction),
          ),
        if (userRole == 'owner' && bill.status != 'voided')
          TextButton(
            onPressed: () => _void(context),
            child: Text(l10n.historyVoid,
                style: const TextStyle(color: AppColors.error)),
          ),
        ]),
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value,
      {bool bold = false, Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.textSecondary))),
          Text(value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    color: valueColor ?? (bold ? AppColors.textPrimary : null),
                  )),
        ],
      ),
    );
  }
}

/// Asks for the customer's 10-digit phone before a WhatsApp send. Pops the
/// number, or null on cancel.
class _PhonePromptDialog extends StatefulWidget {
  const _PhonePromptDialog();

  @override
  State<_PhonePromptDialog> createState() => _PhonePromptDialogState();
}

class _PhonePromptDialogState extends State<_PhonePromptDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final phone = _controller.text.trim();
    if (!isIndianMobile(phone)) {
      setState(() => _error = context.l10n.billingPhoneInvalid);
      return;
    }
    Navigator.pop(context, phone);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.billingWhatsappNeedsPhone),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.phone,
        maxLength: 10,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: l10n.billingCustomerPhoneLabel,
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonCancel)),
        TextButton.icon(
          onPressed: _submit,
          icon: const WhatsAppMark(size: 18),
          label: Text(l10n.billingWhatsapp),
        ),
      ],
    );
  }
}
