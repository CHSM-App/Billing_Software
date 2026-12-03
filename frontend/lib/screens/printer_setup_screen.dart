import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../l10n/l10n_ext.dart';
import '../services/printer_service.dart';
import '../api.dart' show saveBusinessPrefs;
import '../storage.dart';
import '../theme/app_theme.dart';
import 'kitchen_print_settings_screen.dart' show KitchenPrintSettingsBody;

IconData printerIcon(ConnectionType? t) => switch (t) {
      ConnectionType.usb => Icons.usb_outlined,
      ConnectionType.network => Icons.wifi_outlined,
      _ => Icons.bluetooth_outlined,
    };

/// "Bluetooth" / "192.168.1.23" — the second line under a printer's name.
String printerDetail(BuildContext context, Printer p) {
  final l10n = context.l10n;
  return switch (p.connectionType) {
    ConnectionType.network => p.address ?? l10n.printersWifi,
    ConnectionType.usb => l10n.printersUsb,
    _ => l10n.printersBluetooth,
  };
}

/// The one printer entry in Settings. Restaurants get Billing | Kitchen tabs so
/// a one-device owner/cashier sets up both printers in one place.
class PrinterSetupScreen extends StatelessWidget {
  const PrinterSetupScreen({super.key, this.showKitchen = false});

  final bool showKitchen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!showKitchen) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(l10n.printersTitle)),
        body: const _BillingPrinterBody(),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(l10n.printersTitle),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(64),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.space16, 0,
                  AppSpacing.space16, AppSpacing.space12),
              child: _SegmentedTabs(tabs: [
                (Icons.receipt_long_outlined, l10n.navBilling),
                (Icons.soup_kitchen_outlined, l10n.navKitchen),
              ]),
            ),
          ),
        ),
        body: const TabBarView(children: [
          _BillingPrinterBody(),
          KitchenPrintSettingsBody(),
        ]),
      ),
    );
  }
}

/// Pill-style segmented control driving the enclosing DefaultTabController.
class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({required this.tabs});
  final List<(IconData, String)> tabs;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
      ),
      child: TabBar(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [
            BoxShadow(
                color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        labelColor: AppColors.textPrimary,
        unselectedLabelColor: AppColors.textSecondary,
        labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        splashBorderRadius: BorderRadius.circular(10),
        tabs: [
          for (final (icon, label) in tabs)
            Tab(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18),
                const SizedBox(width: AppSpacing.space8),
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _BillingPrinterBody extends StatefulWidget {
  const _BillingPrinterBody();

  @override
  State<_BillingPrinterBody> createState() => _BillingPrinterBodyState();
}

class _BillingPrinterBodyState extends State<_BillingPrinterBody> {
  Printer? _printer;
  Printer? _kitchenPrinter;
  bool _testing = false;
  String _paperSize = PaperSizes.mm80;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await PrinterService.instance.getActivePrinter();
    final k = await PrinterService.instance.getKitchenPrinter();
    final size = await getPaperSize();
    if (!mounted) return;
    setState(() {
      _printer = p;
      _kitchenPrinter = k;
      _paperSize = size;
    });
  }

  Future<void> _selectPaperSize(String size) async {
    setState(() => _paperSize = size);
    await savePaperSize(size);
    unawaited(saveBusinessPrefs({'paper_size': size}));
    // Bump the printer revision so paperSizeProvider (and the billing screen's
    // Print/Save button) reflect the change immediately.
    PrinterService.instance.activePrinterRevision.value++;
  }

  Future<void> _connect() async {
    final l10n = context.l10n;
    final result = await showConnectPrinterSheet(
      context,
      current: _printer,
      other: _kitchenPrinter,
      otherRole: l10n.navKitchen,
    );
    if (!mounted || result == null) return;
    if (result.remove) {
      await PrinterService.instance.clearActivePrinter();
      if (!mounted) return;
      setState(() => _printer = null);
      _snack(l10n.printerSetupCleared);
      return;
    }
    final p = result.printer!;
    await PrinterService.instance.setActivePrinter(p);
    if (!mounted) return;
    setState(() => _printer = p);
    _snack(l10n.printerSetupSelectedSnack(
        p.name ?? l10n.printerSetupUnknownPrinter));
  }

  Future<void> _testPrint() async {
    final l10n = context.l10n;
    setState(() => _testing = true);
    try {
      await PrinterService.instance
          .testPrint(paperDots: PaperSizes.thermalDots(_paperSize));
      _snack(l10n.printerSetupTestSent);
    } on PrinterException catch (e) {
      _snack(e.message, isError: true);
    } catch (e) {
      _snack(l10n.printerSetupPrintFailed('$e'), isError: true);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tabs = DefaultTabController.maybeOf(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.space16),
      children: [
        PrinterSectionLabel(l10n.printersBillPrinter),
        PrinterCard(
          printer: _printer,
          emptyHint: l10n.printersNoPrinterHint,
          testing: _testing,
          onTest: _testPrint,
          onChange: _connect,
        ),
        PrinterSectionLabel(l10n.printerSetupPaperSize),
        SizeTileGrid(
          value: _paperSize,
          onChanged: _selectPaperSize,
          rows: [
            [
              (PaperSizes.mm58, '58 mm', l10n.printersInch('2')),
              (PaperSizes.mm80, '80 mm', l10n.printersInch('3')),
              (PaperSizes.mm112, '112 mm', l10n.printersInch('4')),
            ],
            [
              (PaperSizes.a5, 'A5', l10n.printersPdfInvoice),
              (PaperSizes.a4, 'A4', l10n.printersPdfInvoice),
            ],
          ],
        ),
        // The second printer of a restaurant is the kitchen one.
        if (tabs != null) ...[
          const SizedBox(height: AppSpacing.space24),
          _AddAnotherCard(onTap: () => tabs.animateTo(1)),
        ],
        const SizedBox(height: AppSpacing.space16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
          child: Text(l10n.printersHelp,
              style: const TextStyle(
                  fontSize: 13, height: 1.4, color: AppColors.textSecondary)),
        ),
        const SizedBox(height: AppSpacing.space24),
      ],
    );
  }
}

class _AddAnotherCard extends StatelessWidget {
  const _AddAnotherCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PrinterPanel(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space16),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primaryMid, width: 1),
            ),
            child: const Icon(Icons.add, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.space16),
          Expanded(
            child: Text(context.l10n.printersAddAnother,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary)),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textDisabled),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pieces shared by the Billing and Kitchen tabs.
// ---------------------------------------------------------------------------

/// White rounded panel with a hairline border — the card style of this screen.
class PrinterPanel extends StatelessWidget {
  const PrinterPanel({super.key, required this.child, this.onTap, this.selected = false});
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: selected ? AppColors.primaryLight : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: child),
    );
  }
}

class PrinterSectionLabel extends StatelessWidget {
  const PrinterSectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.space4, AppSpacing.space16, 0, AppSpacing.space12),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary)),
      );
}

/// Square tinted tile holding a printer/connection icon.
class _IconTile extends StatelessWidget {
  const _IconTile(this.icon, {this.muted = false});
  final IconData icon;
  final bool muted;

  @override
  Widget build(BuildContext context) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: muted ? AppColors.surfaceVariant : AppColors.primaryLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon,
            color: muted ? AppColors.textSecondary : AppColors.primary),
      );
}

/// The chosen printer with a Test print | Change footer. With no printer it
/// shows [emptyHint] and a single Connect action.
class PrinterCard extends StatelessWidget {
  const PrinterCard({
    super.key,
    required this.printer,
    required this.emptyHint,
    required this.testing,
    required this.onTest,
    required this.onChange,
    this.canTestWithout = false,
  });

  final Printer? printer;
  final String emptyHint;
  final bool testing;
  final VoidCallback onTest;
  final VoidCallback onChange;
  /// Kitchen tickets fall back to the bill printer, so test works unset.
  final bool canTestWithout;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = printer;
    final canTest = p != null || canTestWithout;
    return PrinterPanel(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.space16),
          child: Row(children: [
            _IconTile(p == null ? Icons.print_disabled_outlined : printerIcon(p.connectionType),
                muted: p == null),
            const SizedBox(width: AppSpacing.space16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  p == null
                      ? l10n.printersNoPrinter
                      : (p.name ?? l10n.printerSetupUnknownPrinter),
                  style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                if (p == null)
                  Text(emptyHint,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary))
                else
                  Row(children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                          color: AppColors.success, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(printerDetail(context, p),
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.textSecondary),
                          overflow: TextOverflow.ellipsis),
                    ),
                  ]),
              ]),
            ),
          ]),
        ),
        const Divider(height: 1, color: AppColors.border),
        IntrinsicHeight(
          child: Row(children: [
            if (canTest) ...[
              Expanded(
                child: _FooterButton(
                  icon: Icons.print_outlined,
                  label: l10n.printerSetupTestPrint,
                  color: AppColors.primary,
                  busy: testing,
                  onTap: testing ? null : onTest,
                ),
              ),
              const VerticalDivider(width: 1, color: AppColors.border),
            ],
            Expanded(
              child: p == null
                  ? _FooterButton(
                      icon: Icons.add,
                      label: l10n.printersConnect,
                      color: AppColors.primary,
                      onTap: onChange,
                    )
                  : _FooterButton(
                      icon: Icons.swap_horiz,
                      label: l10n.printersChange,
                      color: AppColors.textSecondary,
                      onTap: onChange,
                    ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _FooterButton extends StatelessWidget {
  const _FooterButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.busy = false,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            busy
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: color))
                : Icon(icon, size: 20, color: color),
            const SizedBox(width: AppSpacing.space8),
            Flexible(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600, color: color)),
            ),
          ]),
        ),
      );
}

/// Grid of size tiles (big label + small caption), one Row per entry of
/// [rows], tiles in a row sharing the width equally.
class SizeTileGrid extends StatelessWidget {
  const SizeTileGrid({
    super.key,
    required this.value,
    required this.rows,
    required this.onChanged,
  });

  final String value;
  final List<List<(String, String, String)>> rows;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) const SizedBox(height: AppSpacing.space12),
        Row(children: [
          for (final (j, (key, title, caption)) in row.indexed) ...[
            if (j > 0) const SizedBox(width: AppSpacing.space12),
            Expanded(
              child: PrinterPanel(
                selected: key == value,
                onTap: () => onChanged(key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.space16),
                  child: Column(children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: key == value
                                ? AppColors.primary
                                : AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.textSecondary)),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ],
    ]);
  }
}

/// What the connect sheet decided: a printer to use, or remove the current one.
class ConnectPrinterResult {
  const ConnectPrinterResult.use(Printer this.printer) : remove = false;
  const ConnectPrinterResult.remove()
      : printer = null,
        remove = true;
  final Printer? printer;
  final bool remove;
}

/// Bottom sheet: Bluetooth / Wi-Fi / USB, then the printers found nearby.
/// [other] is the printer the other tab uses, labelled "in use for [otherRole]"
/// so the same machine isn't picked twice by accident.
Future<ConnectPrinterResult?> showConnectPrinterSheet(
  BuildContext context, {
  required Printer? current,
  Printer? other,
  String? otherRole,
}) {
  return showModalBottomSheet<ConnectPrinterResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _ConnectPrinterSheet(
        current: current, other: other, otherRole: otherRole),
  );
}

class _ConnectPrinterSheet extends StatefulWidget {
  const _ConnectPrinterSheet(
      {required this.current, required this.other, required this.otherRole});
  final Printer? current;
  final Printer? other;
  final String? otherRole;

  @override
  State<_ConnectPrinterSheet> createState() => _ConnectPrinterSheetState();
}

class _ConnectPrinterSheetState extends State<_ConnectPrinterSheet> {
  List<Printer>? _found; // null = not scanned yet
  bool _scanning = false;

  Future<void> _scan() async {
    final l10n = context.l10n;
    // bluetoothConnect/bluetoothScan are Android-only — on iOS they report
    // permanentlyDenied without prompting, so iOS asks for Permission.bluetooth.
    final statuses = await (defaultTargetPlatform == TargetPlatform.iOS
            ? [Permission.bluetooth]
            : [
                Permission.bluetoothConnect,
                Permission.bluetoothScan,
                Permission.location,
              ])
        .request();
    if (statuses.values.any((s) => s.isDenied || s.isPermanentlyDenied)) {
      _snack(l10n.printerSetupPermissionDenied);
      return;
    }
    setState(() => _scanning = true);
    try {
      final found = await PrinterService.instance.listPrinters();
      if (mounted) setState(() => _found = found);
    } catch (e) {
      _snack(l10n.printerSetupLoadFailed('$e'));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  // Wi-Fi / LAN: shown inline (like the scan results) instead of a dialog.
  // Network printers can't be scanned for, so addresses added before on this
  // device are offered as rows, and the fields take a new one.
  bool _showNetwork = false;
  List<String> _recent = const [];
  final _ip = TextEditingController();
  final _port = TextEditingController(text: '9100');
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _ip.dispose();
    _port.dispose();
    super.dispose();
  }

  Future<void> _openNetwork() async {
    final recent = await getRecentNetworkPrinters();
    if (!mounted) return;
    setState(() {
      _showNetwork = true;
      _recent = recent;
      _found = null; // one section at a time
    });
  }

  Printer _networkPrinter(String address) => Printer(
      name: context.l10n.printerSetupNetworkTitle,
      address: address,
      connectionType: ConnectionType.network);

  void _addNetwork() {
    if (!_formKey.currentState!.validate()) return;
    final address = '${_ip.text.trim()}:${_port.text.trim()}';
    rememberNetworkPrinter(address);
    Navigator.pop(context, ConnectPrinterResult.use(_networkPrinter(address)));
  }

  Future<void> _scanSection() async {
    setState(() => _showNetwork = false);
    await _scan();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.error));
  }

  bool _same(Printer? a, Printer b) =>
      a != null && a.address != null && a.address == b.address;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final found = _found;
    return SafeArea(
      child: SingleChildScrollView(
        // Lift above the keyboard while typing an IP.
        padding: EdgeInsets.fromLTRB(AppSpacing.space16, 0, AppSpacing.space16,
            AppSpacing.space16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.printersConnect,
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          Text(l10n.printersConnectSubtitle,
              style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.space16),
          _optionRow(Icons.bluetooth, l10n.printersBluetooth,
              l10n.printersBluetoothHint, _scanning ? null : _scanSection),
          const SizedBox(height: AppSpacing.space12),
          _optionRow(Icons.wifi, l10n.printersWifi, l10n.printersWifiHint,
              _openNetwork, selected: _showNetwork),
          const SizedBox(height: AppSpacing.space12),
          _optionRow(Icons.usb, l10n.printersUsb, l10n.printersUsbHint,
              _scanning ? null : _scanSection),
          if (_showNetwork) ..._networkSection(),
          if (!_showNetwork && (_scanning || found != null)) ...[
            const SizedBox(height: AppSpacing.space16),
            Row(children: [
              Expanded(child: PrinterSectionLabel(l10n.printersFoundNearby)),
              TextButton(
                onPressed: _scanning ? null : _scan,
                child: Text(_scanning
                    ? l10n.printerSetupScanning
                    : l10n.printersRefresh),
              ),
            ]),
            if (_scanning)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.space16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (found!.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
                child: Text(l10n.printersNoneFound,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.textSecondary)),
              )
            else
              for (final p in found) ...[
                _foundRow(p),
                const SizedBox(height: AppSpacing.space8),
              ],
          ],
          if (widget.current != null) ...[
            const SizedBox(height: AppSpacing.space8),
            TextButton.icon(
              onPressed: () =>
                  Navigator.pop(context, const ConnectPrinterResult.remove()),
              icon: const Icon(Icons.link_off, size: 18),
              label: Text(l10n.printersRemove),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
            ),
          ],
        ]),
      ),
    );
  }

  List<Widget> _networkSection() {
    final l10n = context.l10n;
    return [
      if (_recent.isNotEmpty) ...[
        PrinterSectionLabel(l10n.printersRecent),
        for (final address in _recent) ...[
          _foundRow(_networkPrinter(address)),
          const SizedBox(height: AppSpacing.space8),
        ],
      ],
      PrinterSectionLabel(l10n.printersAddByIp),
      Form(
        key: _formKey,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _field(
              label: l10n.printerSetupNetworkIp,
              controller: _ip,
              hint: l10n.printerSetupNetworkIpHint,
              keyboard: TextInputType.url,
              validator: (v) =>
                  (v == null || v.trim().isEmpty || v.contains(' '))
                      ? l10n.printerSetupNetworkInvalid
                      : null,
            ),
          ),
          const SizedBox(width: AppSpacing.space12),
          SizedBox(
            width: 96,
            child: _field(
              label: l10n.printerSetupNetworkPort,
              controller: _port,
              keyboard: TextInputType.number,
              validator: (v) {
                final p = int.tryParse(v ?? '');
                return (p == null || p < 1 || p > 65535) ? '1–65535' : null;
              },
            ),
          ),
        ]),
      ),
      const SizedBox(height: AppSpacing.space16),
      SizedBox(
        height: 52,
        child: FilledButton.icon(
          onPressed: _addNetwork,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.add),
          label: Text(l10n.printersAddPrinter,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ),
    ];
  }

  /// Small caption above a plain bordered field — no floating label, which
  /// collided with the field below in the old dialog.
  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    required TextInputType keyboard,
    required FormFieldValidator<String> validator,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary)),
      const SizedBox(height: 6),
      TextFormField(
        controller: controller,
        keyboardType: keyboard,
        validator: validator,
        style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: AppColors.textDisabled),
          filled: true,
          fillColor: AppColors.surface,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.space12, vertical: 14),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
              borderSide:
                  const BorderSide(color: AppColors.primary, width: 1.5)),
          errorBorder: border.copyWith(
              borderSide: const BorderSide(color: AppColors.error)),
          focusedErrorBorder: border.copyWith(
              borderSide:
                  const BorderSide(color: AppColors.error, width: 1.5)),
        ),
      ),
    ]);
  }

  Widget _optionRow(
      IconData icon, String title, String subtitle, VoidCallback? onTap,
      {bool selected = false}) {
    return PrinterPanel(
      onTap: onTap,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space16),
        child: Row(children: [
          _IconTile(icon),
          const SizedBox(width: AppSpacing.space16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textSecondary)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textDisabled),
        ]),
      ),
    );
  }

  Widget _foundRow(Printer p) {
    final l10n = context.l10n;
    final isCurrent = _same(widget.current, p);
    final usedByOther = widget.otherRole != null && _same(widget.other, p);
    final detail = [
      printerDetail(context, p),
      if (usedByOther) l10n.printersInUseFor(widget.otherRole!),
    ].join(' · ');
    return PrinterPanel(
      selected: isCurrent,
      onTap: () => Navigator.pop(context, ConnectPrinterResult.use(p)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space16),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isCurrent ? AppColors.surface : AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.print_outlined, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.space16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name ?? l10n.printerSetupUnknownPrinter,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 2),
              Text(detail,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textSecondary)),
            ]),
          ),
          isCurrent
              ? const Icon(Icons.check_circle, color: AppColors.primary)
              : Text(l10n.printersUse,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary)),
        ]),
      ),
    );
  }
}
