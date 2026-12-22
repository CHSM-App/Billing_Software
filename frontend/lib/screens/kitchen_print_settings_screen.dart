import 'dart:async' show unawaited;

import 'package:flutter/material.dart';

import '../l10n/l10n_ext.dart';
import '../services/keep_awake.dart';
import '../services/kot_printer.dart';
import '../services/printer_service.dart';
import '../api.dart' show saveBusinessPrefs;
import '../storage.dart';
import 'printer_setup_screen.dart'
    show
        PrinterCard,
        PrinterPanel,
        PrinterSectionLabel,
        SizeTileGrid,
        showConnectPrinterSheet;
import '../theme/app_theme.dart';

/// Kitchen printing setup: which printer tickets go to, the auto-print switch,
/// and the roll width.
///
/// Separate from the bill printer on purpose — a restaurant normally has a
/// second machine at the pass, and the two need independent settings. A shop
/// with only one printer can leave the printer here unset and tickets fall back
/// to the bill printer (see PrinterService.printKitchenTicket).
///
/// Standalone screen for the kitchen login's app-bar icon; owners/cashiers get
/// [KitchenPrintSettingsBody] as the Kitchen tab of PrinterSetupScreen.
class KitchenPrintSettingsScreen extends StatelessWidget {
  const KitchenPrintSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(context.l10n.printersKitchenPrinter)),
        body: const KitchenPrintSettingsBody(),
      );
}

class KitchenPrintSettingsBody extends StatefulWidget {
  const KitchenPrintSettingsBody({super.key});

  @override
  State<KitchenPrintSettingsBody> createState() =>
      _KitchenPrintSettingsBodyState();
}

class _KitchenPrintSettingsBodyState extends State<KitchenPrintSettingsBody> {
  bool _autoPrint = false;
  bool _keepAwake = true;
  String _paperSize = PaperSizes.mm80;
  Printer? _kitchenPrinter;
  Printer? _billingPrinter;
  bool _testing = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auto = await getKotPrinterDevice();
    final awake = await getKotKeepAwake();
    final size = await getKitchenPaperSize();
    final kitchen = await PrinterService.instance.getKitchenPrinter();
    final billing = await PrinterService.instance.getActivePrinter();
    if (!mounted) return;
    setState(() {
      _autoPrint = auto;
      _keepAwake = awake;
      _paperSize = size;
      _kitchenPrinter = kitchen;
      _billingPrinter = billing;
      _loading = false;
    });
  }

  Future<void> _setAutoPrint(bool on) async {
    setState(() => _autoPrint = on);
    // This device only — never shop-wide: one switch synced to every phone
    // was how waiter phones ended up printing (or failing to print) KOTs.
    await saveKotPrinterDevice(on);
    await KotPrinter.instance.refresh();
    // Turning it on with nothing to print to is the one combination that would
    // silently do nothing, so say so at the moment of the decision.
    if (on && _kitchenPrinter == null && _billingPrinter == null) {
      _snack('Auto-print is on, but no printer is connected yet.',
          isError: true);
    }
  }

  Future<void> _setKeepAwake(bool on) async {
    setState(() => _keepAwake = on);
    await saveKotKeepAwake(on);
    await KotPrinter.instance.refresh();
  }

  Future<void> _setPaperSize(String size) async {
    setState(() => _paperSize = size);
    await saveKitchenPaperSize(size);
    unawaited(saveBusinessPrefs({'kitchen_paper_size': size}));
  }

  Future<void> _connect() async {
    final l10n = context.l10n;
    final result = await showConnectPrinterSheet(
      context,
      current: _kitchenPrinter,
      other: _billingPrinter,
      otherRole: l10n.navBilling,
    );
    if (!mounted || result == null) return;
    if (result.remove) {
      await PrinterService.instance.clearKitchenPrinter();
      if (!mounted) return;
      setState(() => _kitchenPrinter = null);
      _snack(l10n.printerSetupCleared);
      return;
    }
    final p = result.printer!;
    await PrinterService.instance.setKitchenPrinter(p);
    if (!mounted) return;
    setState(() => _kitchenPrinter = p);
    _snack(l10n.printerSetupSelectedSnack(
        p.name ?? l10n.printerSetupUnknownPrinter));
  }

  /// Prints a representative ticket so the layout, width and font size can be
  /// judged on the actual paper before a real order depends on it.
  Future<void> _testPrint() async {
    final l10n = context.l10n;
    setState(() => _testing = true);
    try {
      await PrinterService.instance.printKitchenTicket(
        {
          'kind': 'new',
          'order_type': 'dine_in',
          'table_number': '5',
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'items': [
            {'item_name': 'Cream of Mushroom Soup', 'quantity': 2},
            {'item_name': 'Paneer Butter Masala', 'quantity': 1},
            {'item_name': 'Butter Naan', 'quantity': 4, 'diner_name': 'Rahul'},
          ],
        },
        paperDots: PaperSizes.thermalDots(_paperSize),
        reprint: true,
      );
      _snack(l10n.printerSetupTestSent);
    } on PrinterException catch (e) {
      _snack(e.message, isError: true);
    } catch (e) {
      _snack(l10n.printerSetupPrintFailed('$e'), isError: true);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Widget _switchRow(String title, String hint, bool value,
          ValueChanged<bool> onChanged) =>
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(hint,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary)),
          ]),
        ),
        Switch(value: value, onChanged: onChanged),
      ]);

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final l10n = context.l10n;
    // No dedicated kitchen printer: say which printer will actually be used
    // rather than just "not set", so the fallback is never a surprise.
    final fallback = _billingPrinter;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.space16),
      children: [
        PrinterSectionLabel(l10n.printersKitchenPrinter),
        PrinterCard(
          printer: _kitchenPrinter,
          emptyHint: fallback == null
              ? l10n.printersNoPrinterHint
              : l10n.printersKitchenFallback(
                  fallback.name ?? l10n.printerSetupUnknownPrinter),
          testing: _testing,
          onTest: _testPrint,
          onChange: _connect,
          canTestWithout: fallback != null,
        ),

        // Web can't drive a thermal printer and iOS suspends a backgrounded
        // app, so neither can be the shop's KOT printer (KotPrinter.supported).
        if (KotPrinter.supported) ...[
        PrinterSectionLabel(l10n.printersAutoPrint),
        PrinterPanel(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.space16),
            child: Column(children: [
              _switchRow(l10n.printersAutoPrintTitle,
                  l10n.printersAutoPrintHint, _autoPrint, _setAutoPrint),
              if (_autoPrint && keepAwakeSupported) ...[
                const SizedBox(height: AppSpacing.space12),
                _switchRow(l10n.kotKeepAwake, l10n.kotKeepAwakeHint,
                    _keepAwake, _setKeepAwake),
              ],
              const SizedBox(height: AppSpacing.space12),
              Container(
                padding: const EdgeInsets.all(AppSpacing.space12),
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          size: 18, color: Color(0xFF92400E)),
                      const SizedBox(width: AppSpacing.space8),
                      Expanded(
                        child: Text(l10n.printersAutoPrintWarning,
                            style: const TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: Color(0xFF92400E))),
                      ),
                    ]),
              ),
            ]),
          ),
        ),
        ],

        // Thermal only — a KOT is a slip torn off at the pass, so the A5/A4
        // invoice sizes don't apply.
        PrinterSectionLabel(l10n.printersTicketWidth),
        SizeTileGrid(
          value: _paperSize,
          onChanged: _setPaperSize,
          rows: [
            [
              (PaperSizes.mm58, '58 mm', l10n.printersInch('2')),
              (PaperSizes.mm80, '80 mm', l10n.printersInch('3')),
              (PaperSizes.mm112, '112 mm', l10n.printersInch('4')),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.space24),
      ],
    );
  }
}
