import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../l10n/l10n_ext.dart';
import '../theme/app_theme.dart';

/// One held order's KOTs — what went to the kitchen, whether it printed —
/// with Reprint. Any role: a waiter whose slip went missing needs it most.
Future<void> showKotSheet(BuildContext context, String billId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _KotSheet(billId: billId),
    );

class _KotSheet extends StatefulWidget {
  final String billId;
  const _KotSheet({required this.billId});

  @override
  State<_KotSheet> createState() => _KotSheetState();
}

class _KotSheetState extends State<_KotSheet> {
  late Future<List<Map<String, dynamic>>> _kots = getBillKots(widget.billId);

  Future<void> _reprint(String id) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      await reprintKot(id);
      messenger.showSnackBar(SnackBar(content: Text(l10n.kotReprintQueued)));
      setState(() => _kots = getBillKots(widget.billId));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(sanitizeUiErrorMessage(e)),
          backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.kotListTitle,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _kots,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()));
                }
                if (snap.hasError) {
                  return Text(sanitizeUiErrorMessage(snap.error),
                      style: const TextStyle(color: AppColors.error));
                }
                final kots = snap.data!;
                if (kots.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(l10n.kotNoneYet,
                        style: const TextStyle(color: AppColors.textSecondary)),
                  );
                }
                return ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.6),
                  child: ListView(
                    shrinkWrap: true,
                    // Newest first: the round just sent is the one asked about.
                    children: [for (final k in kots.reversed) _tile(k)],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> k) {
    final l10n = context.l10n;
    final kind = switch ('${k['kind']}') {
      'addon' => l10n.kotKindAddon,
      'cancel' => l10n.kotKindCancel,
      _ => l10n.kotKindNew,
    };
    final at = DateTime.tryParse('${k['created_at']}')?.toLocal();
    final dishes = [
      for (final it in (k['items'] as List? ?? const []))
        '${_qty(it['quantity'])} x ${it['item_name']}',
    ].join(', ');
    final printed = k['printed_at'] != null;
    final failed = !printed && k['failed_at'] != null;
    final (icon, color, status) = printed
        ? (Icons.check_circle, AppColors.success, l10n.kotStatusPrinted)
        : failed
            ? (Icons.error_outline, AppColors.error, l10n.kotStatusFailed)
            : (Icons.hourglass_top, AppColors.warning, l10n.kotStatusWaiting);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(
          'KOT #${k['kot_no']} · $kind'
          '${at != null ? ' · ${DateFormat('hh:mm a').format(at)}' : ''}',
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('$dishes\n$status',
          style: const TextStyle(color: AppColors.textSecondary)),
      isThreeLine: true,
      // Waiting already: it will print without being asked again.
      trailing: printed || failed
          ? TextButton(
              onPressed: () => _reprint('${k['id']}'),
              child: Text(l10n.kotReprint))
          : null,
    );
  }

  static String _qty(Object? v) {
    final q = double.tryParse('$v') ?? 0;
    return q == q.roundToDouble() ? q.toInt().toString() : '$q';
  }
}
