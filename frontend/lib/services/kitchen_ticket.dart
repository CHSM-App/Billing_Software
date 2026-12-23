import 'package:flutter/material.dart' show TextAlign;
import 'package:intl/intl.dart';

import 'raster_lab.dart';

/// Builds the content of a KOT (Kitchen Order Ticket) — the slip that tells the
/// cooks what to make.
///
/// Emits the same structured [ReceiptRow] model that `printBill` uses, NOT
/// space-padded monospace lines. That matters: a proportional font (and every
/// Devanagari dish name is one) overflows a monospace column and the paragraph
/// silently re-wraps mid-word, which is what makes such a slip unreadable.
/// [ReceiptRow.cols] gives each cell a real fraction of the paper and wraps
/// inside it, and the renderer shrinks the whole table if it still will not fit.
///
/// DESIGN, and why it is not a receipt:
///   • No money. A cook prices nothing, and a ticket carrying totals invites
///     being handed to a customer as a bill.
///   • The kind (new / add-on / cancel) is a bold boxed heading on top, and the
///     destination (table) is the largest text — the ticket's whole job.
///   • Laid out like a bill: "Label: value" lines for the order details, one
///     ruled Item | Qty table for the dishes, a Total Items line under it.
///   • Dish names are big and bold; everything administrative is small.
class KitchenTicket {
  /// Type scale, in the same units as [ReceiptRow.size] (receipts use 24).
  /// A ticket is read at arm's length across a hot pass, so the two things that
  /// matter — where it goes and what to cook — are set well above body size.
  static const double _destinationSize = 40;
  static const double _bannerSize = 34;
  static const double _dishSize = 30;
  static const double _headerSize = 26;
  static const double _bodySize = 22;
  static const double _adminSize = 20;

  /// Renders [order] — one KOT from `GET /api/kitchen/kots`: its number, kind
  /// (new / addon / cancel), the order it belongs to, and only the dishes
  /// this round sent (negative on a cancel).
  ///
  /// Layout, top to bottom — what the cook needs first comes first:
  ///   1. what kind of slip: a bold boxed heading (NEW ORDER / + ADD-ON /
  ///      CANCEL), readable from across the pass;
  ///   2. where it goes: TABLE 5 (or the customer, or PARCEL), the biggest text;
  ///   3. which order: Label: value lines — KOT No, Order, Time, Type, By;
  ///   4. an Item | Qty table — a plain count on a new order, "+2" on an
  ///      add-on, "-1" on a cancel, so every line repeats the slip's kind;
  ///   5. total items and the note (first slip only) or, on a cancel, the
  ///      reason and a DO NOT PREPARE bar.
  static List<ReceiptRow> build(
    Map<String, dynamic> order, {
    bool reprint = false,
  }) {
    final rows = <ReceiptRow>[];
    final lines = items(order);
    final kind = '${order['kind'] ?? ''}';
    final cancel = kind == 'cancel';
    final addon = kind == 'addon';

    // A QR order is normally one diner ordering several dishes, and repeating
    // their name under every line made the slip mostly name. When the whole
    // order is theirs, say it once in the header instead.
    final diners = lines.map(_diner).toSet();
    final sharedDiner =
        diners.length == 1 && diners.first.isNotEmpty ? diners.first : null;

    // 1. The kind, as a banner. An add-on names its round, so the cook knows
    // the table already has food on the go and this is only the extra.
    final round = _num(order['round']).toInt();
    rows.add(ReceiptRow.banner(
      cancel
          ? 'CANCEL'
          : addon
              ? (round > 1 ? '+ ADD-ON  (ROUND $round)' : '+ ADD-ON')
              : 'NEW ORDER',
      size: _bannerSize,
    ));
    if (reprint || order['reprinted_at'] != null) {
      rows.add(ReceiptRow.center('(REPRINT)', size: _adminSize, bold: true));
    }

    // 2. Where the food goes — the biggest text, where a bill puts the shop's
    // name. A table order says the table; a counter or parcel order has none,
    // so it falls back to the customer's name and then to a plain PARCEL —
    // never leaving the cook without a hand-off label.
    final table = '${order['table_number'] ?? ''}'.trim();
    final customer = '${order['customer_name'] ?? ''}'.trim();
    rows.add(ReceiptRow.center(
      table.isNotEmpty
          ? 'TABLE $table'
          : customer.isNotEmpty
              ? customer.toUpperCase()
              : 'PARCEL',
      size: _destinationSize,
      bold: true,
    ));
    rows.add(ReceiptRow.rule());

    // 3. Which order — "Label: value" lines down the left, as a bill prints its
    // Bill#/Date/Cashier. No bill number: the cook never uses it, and a held
    // order's is only a DRAFT- placeholder. The Order no. is how the counter
    // calls a parcel; "Earlier KOT" ties an add-on or cancel to the slip
    // already on the rail.
    ReceiptRow line(String t) => ReceiptRow.cols(
        [ReceiptCell(t, widthFraction: 1.0)], size: _bodySize);
    final type = '${order['order_type'] ?? ''}';
    final by = '${order['sent_by'] ?? ''}'.trim();
    final placed = _parseTime(order['created_at']);
    if (order['kot_no'] != null) rows.add(line('KOT No: ${order['kot_no']}'));
    if (order['order_no'] != null) rows.add(line('Order: ${order['order_no']}'));
    if (placed != null) {
      rows.add(line('Time: ${DateFormat('dd MMM, h:mm a').format(placed)}'));
    }
    final typeLabel = switch (type) {
      'dine_in' => 'Dine-in',
      'parcel' => 'Parcel',
      'online' => 'Online',
      _ => '',
    };
    if (typeLabel.isNotEmpty) rows.add(line('Type: $typeLabel'));
    // No staff name on a dine-in order = the diner ordered from the QR.
    if (by.isNotEmpty) {
      rows.add(line('By: $by'));
    } else if (type == 'dine_in') {
      rows.add(line('By: QR order'));
    }
    if (sharedDiner != null) rows.add(line('Guest: $sharedDiner'));
    if ((addon || cancel) && order['prev_kot_no'] != null) {
      rows.add(line('Earlier KOT: ${order['prev_kot_no']}'));
    }
    rows.add(ReceiptRow.rule());

    // 4. The dishes — the one ruled table, Item | Qty, headings centred and a
    // hairline between items, exactly as a bill draws its item table. The
    // count repeats the slip's kind: plain on a new order, "+2" on an add-on,
    // "-1" on a cancel.
    rows.add(ReceiptRow.cols([
      const ReceiptCell('Item', align: TextAlign.center, widthFraction: 0.8),
      const ReceiptCell('Qty', align: TextAlign.center, widthFraction: 0.2),
    ], size: _bodySize, bold: true, verticalRules: true));
    rows.add(ReceiptRow.rule());
    // Diner names only when the order is split between diners, and only when
    // it changes: a run of dishes from one person needs the name once.
    String? attributed = sharedDiner;
    for (var i = 0; i < lines.length; i++) {
      final it = lines[i];
      final name = '${it['item_name'] ?? ''}'.trim();
      final count = _trimZeros(_num(it['quantity']).abs());
      rows.add(ReceiptRow.cols([
        ReceiptCell(name, align: TextAlign.left, widthFraction: 0.8),
        ReceiptCell(cancel ? '-$count' : addon ? '+$count' : count,
            align: TextAlign.center, widthFraction: 0.2),
      ], size: _dishSize, bold: true, verticalRules: true));

      // Who ordered it, when a diner self-ordered from their phone. Small, in
      // the item column, so it cannot read as another dish.
      final diner = _diner(it);
      if (diner.isNotEmpty && diner != attributed) {
        attributed = diner;
        rows.add(ReceiptRow.cols([
          ReceiptCell('   - $diner', align: TextAlign.left, widthFraction: 0.8),
          const ReceiptCell('', widthFraction: 0.2),
        ], size: _adminSize, verticalRules: true));
      }
      // Between items only — the rule that closes the table follows the last.
      if (i < lines.length - 1) rows.add(ReceiptRow.rule(light: true));
    }
    rows.add(ReceiptRow.rule());

    // 5a. A cancel: why, and the one instruction that matters.
    if (cancel) {
      final reason = '${order['reason'] ?? ''}'.trim();
      if (reason.isNotEmpty) {
        rows.add(ReceiptRow.cols([
          ReceiptCell('Reason: $reason',
              align: TextAlign.left, widthFraction: 1),
        ], size: _headerSize, bold: true));
      }
      // A second boxed heading: a cancel is the one slip boxed top and bottom, so
      // it cannot be taken for an order even when only half of it is seen.
      rows.add(ReceiptRow.banner('DO NOT PREPARE', size: _headerSize));
      return rows;
    }

    // 5b. How many plates in all, label left and count right like a bill's
    // totals — the cook's check that nothing was missed.
    final total = lines.fold<double>(0, (s, it) => s + _num(it['quantity']));
    rows.add(ReceiptRow.cols([
      const ReceiptCell('Total Items:', widthFraction: 0.6),
      ReceiptCell(_trimZeros(total), align: TextAlign.right, widthFraction: 0.4),
    ], size: _headerSize, bold: true));

    // The customer's instruction for the whole order, under its own heading
    // as a bill prints its Note. On the first slip only: an add-on repeating
    // it would read as a new instruction.
    final note = '${order['notes'] ?? ''}'.trim();
    if (note.isNotEmpty && !addon) {
      rows.add(ReceiptRow.rule());
      rows.add(ReceiptRow.center('Note', size: _bodySize, bold: true));
      rows.add(ReceiptRow.center(note, size: _dishSize, bold: true));
    }
    return rows;
  }

  /// The order's line items, tolerant of a missing or malformed `items` key —
  /// a ticket that throws is a ticket that never prints.
  static List<Map<String, dynamic>> items(Map<String, dynamic> order) =>
      (order['items'] as List? ?? const [])
          .whereType<Map>()
          .cast<Map<String, dynamic>>()
          .toList();

  static String _diner(Map<String, dynamic> it) =>
      '${it['diner_name'] ?? ''}'.trim();

  static double _num(Object? v) =>
      v == null ? 0 : double.tryParse(v.toString()) ?? 0;

  /// "2" not "2.0", but "1.5" survives — some kitchens sell by weight.
  static String _trimZeros(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  static DateTime? _parseTime(Object? v) =>
      v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
}
