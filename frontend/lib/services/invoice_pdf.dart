import 'dart:typed_data';
import 'package:flutter/painting.dart' show FontWeight;
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/models.dart';
import '../utils/amount_words.dart';
import 'devanagari_raster.dart';
import 'bill_settings.dart';
import 'gst_split.dart';

/// Devanagari text pre-shaped into images, so a synchronous widget build can
/// place it. Keyed by size + weight + string, because the image is rendered at
/// the exact size it will occupy.
///
/// WHY: the pdf package registers a Devanagari fallback font, so the GLYPHS are
/// available — but it does no OpenType shaping. Its only substitution logic is a
/// hardcoded Arabic table (`font/arabic.dart`); no GSUB or GPOS table is parsed
/// anywhere. Devanagari is therefore drawn codepoint-by-codepoint in logical
/// order: matras stay after their consonant instead of being reordered, halants
/// remain visible, and conjuncts (क्ष, त्र, ज्ञ) never form. Letting Flutter
/// (HarfBuzz) shape the text into pixels is the same answer
/// [DevanagariRaster] gives for thermal printers, which cannot shape either.
///
/// Only strings that actually contain Devanagari take this detour — English and
/// numbers stay real, selectable text.
class ShapedText {
  /// Oversampling factor. The image is drawn back at 1/[_ppl] of its pixel size,
  /// so it lands at exactly the requested point size but stays sharp when the
  /// PDF is zoomed or printed.
  static const double _ppl = 4;

  final _images = <String, pw.MemoryImage>{};

  static String _key(String text, double fontSize, bool bold) =>
      '$fontSize|$bold|$text';

  /// Shape [text] if it needs it. Safe to call repeatedly with the same string.
  Future<void> add(String? text,
      {double fontSize = 9, bool bold = false, double maxWidth = 400}) async {
    if (text == null) return;
    final s = text.trim();
    if (s.isEmpty || !DevanagariRaster.containsDevanagari(s)) return;
    final k = _key(s, fontSize, bold);
    if (_images.containsKey(k)) return;
    _images[k] = pw.MemoryImage(await DevanagariRaster.textToPng(
      s,
      fontSize: fontSize,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      maxWidth: maxWidth,
      pixelsPerLogical: _ppl,
    ));
  }

  /// The widget for [text]: an image when it was shaped, otherwise ordinary
  /// text. Sized from the image's own pixel dimensions rather than a fixed
  /// height, so a wrapped multi-line address keeps its proportions.
  pw.Widget widget(String text,
      {double fontSize = 9,
      bool bold = false,
      pw.TextStyle? style,
      pw.TextAlign? align}) {
    final img = _images[_key(text.trim(), fontSize, bold)];
    if (img == null) return pw.Text(text, style: style, textAlign: align);
    return pw.Image(img,
        width: (img.width ?? 1) / _ppl, height: (img.height ?? 1) / _ppl);
  }
}

/// Builds an A4/A5 GST tax-invoice PDF for a finalized bill, modeled on a
/// standard printed tax invoice: bordered header box, Bill-To, an items grid
/// with a derived per-line GST column, an amount-in-words + totals summary, and
/// an HSN-wise CGST/SGST table. The page format (A4 vs A5) is passed by the
/// caller; the same template is used for both.
///
/// GST columns/table render ONLY when [gstEnabled] and the bill carries tax
/// (`taxAmount > 0`); otherwise a plain invoice prints (matching the thermal
/// receipt behaviour). Per-line GST is derived as `lineTotal − qty*unitPrice`,
/// then scaled by `discountedNet / subtotal` because bill_items store the
/// pre-discount tax while the bill's tax_amount is charged on the discounted
/// net. The Amount column is the NET line value, so it ties to the Sub Total.
class InvoicePdf {
  // Cache the loaded Devanagari font so we don't re-read the asset per invoice.
  static pw.Font? _devanagari;

  static Future<pw.Font> _loadDevanagari() async {
    _devanagari ??= pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoSansDevanagari-Regular.ttf'));
    return _devanagari!;
  }

  static Future<Uint8List> build({
    required Bill bill,
    required PdfPageFormat pageFormat,
    required String businessName,
    String? address,
    String? phone,
    String? gstin,
    String? fssai,
    String? defaultSacCode,
    required bool gstEnabled,
    String? footerNote,
  }) =>
      buildMany(
        bills: [bill],
        pageFormat: pageFormat,
        businessName: businessName,
        address: address,
        phone: phone,
        gstin: gstin,
        fssai: fssai,
        defaultSacCode: defaultSacCode,
        gstEnabled: gstEnabled,
        footerNote: footerNote,
      );

  /// Builds one PDF document with a page per bill (each a full invoice). Used
  /// when several bills print together (e.g. a settled bill + its previous
  /// dues) so it's a single print dialog / document.
  static Future<Uint8List> buildMany({
    required List<Bill> bills,
    required PdfPageFormat pageFormat,
    required String businessName,
    String? address,
    String? phone,
    String? gstin,
    String? fssai,
    String? defaultSacCode,
    required bool gstEnabled,
    String? footerNote,
    Uint8List? logo,
    BillSettings settings = const BillSettings(),
  }) async {
    final devanagari = await _loadDevanagari();

    // Shape every Devanagari string up front — the widget tree below is built
    // synchronously, so nothing can be rendered on demand inside it. Sizes and
    // weights here must match the styles the widgets use, since each image is
    // drawn at the size it was shaped for.
    final shaped = ShapedText();
    await shaped.add(businessName, fontSize: 15, bold: true, maxWidth: 260);
    await shaped.add(address?.replaceAll('\r\n', '\n'), maxWidth: 260);
    await shaped.add(footerNote, maxWidth: 300);
    await shaped.add('For: $businessName', bold: true, maxWidth: 200);
    await shaped.add(settings.noteText, maxWidth: 300);
    for (final l in settings.bankLines) {
      await shaped.add(l, maxWidth: 300);
    }
    for (final b in bills) {
      await shaped.add(b.customerName, fontSize: 11, bold: true, maxWidth: 260);
      await shaped.add(
          b.customerAddress == null
              ? null
              : 'Address: ${b.customerAddress!.replaceAll('\r\n', '\n')}',
          maxWidth: 260);
      await shaped.add(b.billedByName, fontSize: 11, bold: true, maxWidth: 200);
      for (final i in b.items) {
        await shaped.add(i.receiptName, maxWidth: 220);
      }
    }

    final doc = pw.Document();
    final theme = pw.ThemeData.withFont(
      base: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
      // Register the oblique faces so `fontStyle: italic` actually slants (the
      // brand line in the footer); without these the pdf package silently
      // renders italic text upright.
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
      fontFallback: [devanagari],
    );

    for (final bill in bills) {
      final showGst = gstEnabled && bill.taxAmount > 0;
      // Final payable = total - discount + round_off, less any tax that must be
      // ignored because GST is off. Without the correction an older bill whose
      // stored tax_amount predates the toggle would print a grand total higher
      // than the net payable the cashier was shown.
      final grandTotal =
          bill.grandTotal - (gstEnabled ? 0.0 : bill.taxAmount);
      final dateStr = DateFormat('dd-MM-yyyy').format(bill.billDate.toLocal());

      // Use "Rs." rather than the ₹ glyph: the base PDF font (Helvetica) has no
      // Unicode ₹, and it matches the thermal receipt's currency style.
      String money(num v) => 'Rs.${v.toStringAsFixed(2)}';
      // bill_items store the PRE-discount line tax (line_total = qty×price + tax,
      // computed before the bill-level discount), while bill.taxAmount is the
      // discounted figure. Tax is charged on the discounted net, so each line's
      // tax is scaled by discountedNet/subtotal — without this the per-line GST
      // column and its Total would exceed the CGST/SGST in the summary box.
      final discountRatio = bill.subtotal > 0
          ? (bill.subtotal - bill.discountAmount) / bill.subtotal
          : 1.0;
      double lineTaxOf(BillItem i) =>
          (i.lineTotal - (i.quantity * i.unitPrice)) * discountRatio;
      // Billing Setup can hide the HSN column + table: no codes, no column.
      String codeOf(BillItem i) => !settings.showTaxSummary
          ? ''
          : (i.hsnCode?.isNotEmpty ?? false)
              ? i.hsnCode!
              : (defaultSacCode ?? '');
      // One split for the HSN table AND the CGST/SGST totals, so they agree to
      // the paisa and add back to bill.taxAmount (see gstSplit).
      final gst = _hsnSplit(bill, codeOf, lineTaxOf);

      doc.addPage(
        pw.MultiPage(
          pageFormat: pageFormat,
          theme: theme,
          // Reserve a slim band at the very bottom for the brand line; the rest
          // keeps the 24pt content margin. The band must fit the footer's own
          // height (font + line) or the pdf package clips it and it stops
          // aligning to the corner.
          margin: pw.EdgeInsets.fromLTRB(24, 24, 24, 4 * PdfPageFormat.mm),
          // "Powered by Vengurlatech" pinned to the bottom-right corner, italic.
          footer: (context) => pw.Align(
            alignment: pw.Alignment.bottomRight,
            child: pw.Text('Powered by Vengurlatech',
                style: pw.TextStyle(
                    fontSize: 7,
                    color: PdfColors.grey600,
                    fontStyle: pw.FontStyle.italic)),
          ),
          build: (context) => [
            pw.Center(
              // "Tax Invoice" is a GST term: it means the document carries a
              // tax breakdown a buyer can claim input credit against. With GST
              // off there are no GST columns and no CGST/SGST box, so calling
              // it that would misrepresent a plain sale bill.
              child: pw.Text(
                  bill.status == 'quotation'
                      ? 'Quotation'
                      : (showGst ? 'Tax Invoice' : 'Invoice'),
                  style: pw.TextStyle(
                      fontSize: 16, fontWeight: pw.FontWeight.bold)),
            ),
            pw.SizedBox(height: 8),
            _headerBox(businessName, address, phone, gstin, fssai,
                bill.displayNumber, dateStr, shaped,
                numberLabel: bill.status == 'quotation'
                    ? 'Quotation No.'
                    : 'Invoice No.',
                billedBy: settings.showCashier ? bill.billedByName : null,
                logo: logo,
                payQr: settings.upiLink(bill, businessName, grandTotal)),
            _billToBox(bill, shaped,
                showCustomer: settings.showCustomer,
                warrantyDetails: settings.showWarrantyDetails
                    ? [
                        for (final e in bill.warrantyExtraData)
                          '${e.label}: ${e.value}',
                      ]
                    : const []),
            // Plain figures in the item grid; "Rs." stays on the totals.
            _itemsTable(bill, showGst, codeOf, lineTaxOf,
                (v) => v.toStringAsFixed(2), shaped,
                (i) => settings.line(i, formatQty(i.quantity))),
            pw.SizedBox(height: 10),
            _summary(bill, grandTotal, showGst, gst, money),
            if (showGst && settings.showTaxSummary) ...[
              pw.SizedBox(height: 10),
              _hsnTable(gst, money),
            ],
            pw.SizedBox(height: 24),
            _footer(businessName, footerNote, shaped,
                showTerms: settings.showTerms,
                bank: settings.bankLines,
                shopNote: settings.noteText),
          ],
        ),
      );
    }

    return doc.save();
  }

  /// One A4/A5 page for a Credit-tab payment: the shop header, who paid, a
  /// table of every bill it settled (number, date, bill amount, paid now,
  /// balance still owed), Total paid and a large TOTAL RECEIVED.
  static Future<Uint8List> buildSettlement({
    required CreditSettlement settlement,
    required PdfPageFormat pageFormat,
    required String businessName,
    String? address,
    String? phone,
    String? gstin,
    String? fssai,
    String? footerNote,
    Uint8List? logo,
  }) async {
    final devanagari = await _loadDevanagari();
    final shaped = ShapedText();
    await shaped.add(businessName, fontSize: 15, bold: true, maxWidth: 260);
    await shaped.add(address?.replaceAll('\r\n', '\n'), maxWidth: 260);
    await shaped.add(footerNote, maxWidth: 300);
    await shaped.add('For: $businessName', bold: true, maxWidth: 200);
    await shaped.add(settlement.customerName,
        fontSize: 11, bold: true, maxWidth: 260);

    final s = settlement;
    String money(num v) => 'Rs.${v.toStringAsFixed(2)}';
    final dateFmt = DateFormat('dd-MM-yyyy');
    const head = pw.TextStyle(fontSize: 9);
    final headBold = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
    pw.Widget cell(String t, {bool right = false, pw.TextStyle? style}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(t,
              textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
              style: style ?? const pw.TextStyle(fontSize: 10)),
        );

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: pageFormat,
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        italic: pw.Font.helveticaOblique(),
        boldItalic: pw.Font.helveticaBoldOblique(),
        fontFallback: [devanagari],
      ),
      margin: pw.EdgeInsets.fromLTRB(24, 24, 24, 4 * PdfPageFormat.mm),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.bottomRight,
        child: pw.Text('Powered by Vengurlatech',
            style: pw.TextStyle(
                fontSize: 7,
                color: PdfColors.grey600,
                fontStyle: pw.FontStyle.italic)),
      ),
      build: (context) => [
        pw.Center(
          child: pw.Text('Payment Receipt',
              style:
                  pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        ),
        pw.SizedBox(height: 8),
        _headerBox(businessName, address, phone, gstin, fssai,
            s.mode.toUpperCase(), dateFmt.format(s.createdAt.toLocal()), shaped,
            numberLabel: 'Payment', logo: logo),
        if ((s.customerName ?? '').isNotEmpty || (s.customerPhone ?? '').isNotEmpty)
          pw.Container(
            width: double.infinity,
            decoration: const pw.BoxDecoration(
                border: pw.Border(
                    left: pw.BorderSide(width: 0.8),
                    right: pw.BorderSide(width: 0.8),
                    bottom: pw.BorderSide(width: 0.8))),
            padding: const pw.EdgeInsets.all(8),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Received From', style: head),
                pw.SizedBox(height: 2),
                if ((s.customerName ?? '').isNotEmpty)
                  shaped.widget(s.customerName!,
                      fontSize: 11,
                      bold: true,
                      style: pw.TextStyle(
                          fontSize: 11, fontWeight: pw.FontWeight.bold)),
                if ((s.customerPhone ?? '').isNotEmpty)
                  pw.Text('Contact No.: ${s.customerPhone}', style: head),
              ],
            ),
          ),
        pw.SizedBox(height: 14),
        pw.Text('Settled Invoices',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.Table(
          border: pw.TableBorder.symmetric(
              inside: const pw.BorderSide(width: 0.4, color: PdfColors.grey400),
              outside: const pw.BorderSide(width: 0.8)),
          columnWidths: const {
            0: pw.FlexColumnWidth(2.2),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(2),
            4: pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                cell('Invoice', style: headBold),
                cell('Date', style: headBold),
                cell('Bill Amount', right: true, style: headBold),
                cell('Paid', right: true, style: headBold),
                cell('Balance', right: true, style: headBold),
              ],
            ),
            for (final l in s.lines)
              pw.TableRow(children: [
                cell(l.displayNumber),
                cell(dateFmt.format(l.billDate.toLocal())),
                cell(money(l.billTotal), right: true),
                cell(money(l.paid), right: true),
                cell(l.due > 0.004 ? money(l.due) : '-', right: true),
              ]),
          ],
        ),
        pw.SizedBox(height: 4),
        _totRow('Total paid', money(s.total), bold: true),
        pw.Divider(thickness: 0.6, color: PdfColors.grey400),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('TOTAL RECEIVED',
                  style: pw.TextStyle(
                      fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.Text(money(s.total),
                  style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.green700)),
            ],
          ),
        ),
        pw.SizedBox(height: 24),
        _footer(businessName, footerNote, shaped),
      ],
    ));
    return doc.save();
  }

  // --- Header box: [logo] business (left) | Invoice No/Date (right) -------
  // With a payment QR: [logo] business | QR on top, and Invoice No | Date |
  // Cashier in a row of their own underneath.
  static pw.Widget _headerBox(String name, String? address, String? phone,
      String? gstin, String? fssai, String billNumber, String dateStr,
      ShapedText shaped,
      {String numberLabel = 'Invoice No.',
      String? billedBy,
      Uint8List? logo,
      String? payQr}) {
    final left = <pw.Widget>[
      shaped.widget(name,
          fontSize: 15,
          bold: true,
          style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
    ];
    if (address != null && address.trim().isNotEmpty) {
      left.add(pw.SizedBox(height: 3));
      final addr = address.replaceAll('\r\n', '\n');
      left.add(shaped.widget(addr, style: const pw.TextStyle(fontSize: 9)));
    }
    // Sits under the address, as on the thermal receipt, so the shop's contact
    // details read as one block.
    if (phone != null && phone.trim().isNotEmpty) {
      left.add(pw.SizedBox(height: 3));
      left.add(pw.Text('Ph: ${phone.trim()}',
          style: const pw.TextStyle(fontSize: 9)));
    }
    if (gstin != null && gstin.isNotEmpty) {
      left.add(pw.SizedBox(height: 3));
      left.add(pw.Text('GSTIN: $gstin',
          style: const pw.TextStyle(fontSize: 9)));
    }
    if (fssai != null && fssai.isNotEmpty) {
      left.add(pw.Text('FSSAI: $fssai',
          style: const pw.TextStyle(fontSize: 9)));
    }

    final cashier = billedBy == null
        ? null
        : _kvCell('Cashier', billedBy,
            value: shaped.widget(billedBy,
                fontSize: 11,
                bold: true,
                style:
                    pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)));

    if (payQr != null) {
      // Flex widths throughout: the default intrinsic width can't hold the
      // Expanded business column.
      return pw.Table(
        border: pw.TableBorder.all(width: 0.8),
        columnWidths: const {0: pw.FlexColumnWidth()},
        children: [
          pw.TableRow(children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(8),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logo != null) ...[
                    pw.Image(pw.MemoryImage(logo), width: 60, height: 60),
                    pw.SizedBox(width: 8),
                  ],
                  pw.Expanded(
                    child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: left),
                  ),
                  pw.SizedBox(width: 8),
                  // Medium correction, not high: a sparser QR scans better
                  // from a phone held over the page.
                  pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(
                          errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium),
                      data: payQr,
                      width: 80,
                      height: 80),
                ],
              ),
            ),
          ]),
          // A nested Table, not a Row: same zero-height pitfall as below.
          pw.TableRow(children: [
            pw.Table(
              border: const pw.TableBorder(
                  verticalInside: pw.BorderSide(width: 0.8)),
              columnWidths: const {
                0: pw.FlexColumnWidth(),
                1: pw.FlexColumnWidth(),
                2: pw.FlexColumnWidth(),
              },
              children: [
                pw.TableRow(children: [
                  _kvCell(numberLabel, billNumber),
                  _kvCell('Date', dateStr),
                  if (cashier != null) cashier,
                ]),
              ],
            ),
          ]),
        ],
      );
    }

    // Use a Table for the header box. A Row with `crossAxisAlignment.stretch`
    // and a full-height divider Container collapses to zero height inside the
    // page's unbounded-height Column (a known pdf-package layout pitfall) and
    // silently drops all following content — a Table lays out reliably.
    return pw.Table(
      border: pw.TableBorder.all(width: 0.8),
      columnWidths: const {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(children: [
          pw.Padding(
            padding: const pw.EdgeInsets.all(8),
            // The shop logo sits at the left of the business box, its name
            // and details beside it.
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (logo != null) ...[
                  pw.Image(pw.MemoryImage(logo), width: 60, height: 60),
                  pw.SizedBox(width: 8),
                ],
                pw.Expanded(
                  child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: left),
                ),
              ],
            ),
          ),
          pw.Column(children: [
            pw.Container(
              width: double.infinity,
              decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(width: 0.8))),
              child: _kvCell(numberLabel, billNumber),
            ),
            pw.Container(
              width: double.infinity,
              decoration: billedBy == null
                  ? null
                  : const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(width: 0.8))),
              child: _kvCell('Date', dateStr),
            ),
            // Who settled it. Shaped, since a staff name may be in Marathi.
            if (cashier != null)
              pw.Container(width: double.infinity, child: cashier),
          ]),
        ]),
      ],
    );
  }

  /// [value] replaces the plain text of [v] — for a shaped (Devanagari) value.
  static pw.Widget _kvCell(String k, String v, {pw.Widget? value}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(8),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(k, style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 2),
            value ??
                pw.Text(v,
                    style: pw.TextStyle(
                        fontSize: 11, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

  // --- Bill To --------------------------------------------------------------
  static pw.Widget _billToBox(Bill bill, ShapedText shaped,
      {bool showCustomer = true,
      // Warranty details captured at billing time (migration 065) — a
      // tyre's vehicle KM reading, etc. — printed as plain lines alongside
      // the rest of the customer info, not a separate section. Already
      // empty when the owner's Billing Setup toggle is off.
      List<String> warrantyDetails = const []}) {
    bool has(String? v) => v != null && v.isNotEmpty;
    final cust = showCustomer &&
        (has(bill.customerName) || has(bill.customerPhone) ||
            has(bill.customerAddress) || has(bill.customerGstin));
    if (!cust && !has(bill.tableNumber) && warrantyDetails.isEmpty) {
      return pw.SizedBox(height: 8);
    }
    return pw.Container(
      width: double.infinity,
      decoration: pw.BoxDecoration(
          border: pw.Border(
              left: pw.BorderSide(width: 0.8),
              right: pw.BorderSide(width: 0.8),
              bottom: pw.BorderSide(width: 0.8))),
      padding: const pw.EdgeInsets.all(8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Bill To', style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 2),
          if (cust && has(bill.customerName))
            shaped.widget(bill.customerName!,
                fontSize: 11,
                bold: true,
                style: pw.TextStyle(
                    fontSize: 11, fontWeight: pw.FontWeight.bold)),
          if (cust && has(bill.customerAddress))
            shaped.widget(
                'Address: ${bill.customerAddress!.replaceAll('\r\n', '\n')}',
                style: const pw.TextStyle(fontSize: 9)),
          if (cust && has(bill.customerPhone))
            pw.Text('Contact No.: ${bill.customerPhone}',
                style: const pw.TextStyle(fontSize: 9)),
          if (cust && has(bill.customerGstin))
            pw.Text('GSTIN: ${bill.customerGstin}',
                style: const pw.TextStyle(fontSize: 9)),
          for (final l in warrantyDetails)
            pw.Text(l, style: const pw.TextStyle(fontSize: 9)),
          if (bill.tableNumber != null && bill.tableNumber!.isNotEmpty)
            pw.Text('Table: ${bill.tableNumber}',
                style: const pw.TextStyle(fontSize: 9)),
        ],
      ),
    );
  }

  // --- Items table ----------------------------------------------------------
  static pw.Widget _itemsTable(
      Bill bill,
      bool showGst,
      String Function(BillItem) codeOf,
      double Function(BillItem) lineTaxOf,
      String Function(num) money,
      ShapedText shaped,
      ({String qty, double price, bool packed}) Function(BillItem) lineOf) {
    final headStyle = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
    final cellStyle = const pw.TextStyle(fontSize: 9);
    final anyHsn = showGst && bill.items.any((i) => codeOf(i).isNotEmpty);

    // Two-line labels ("Taxable\nAmt") keep columns narrow; their lines align
    // with the cell, not just the block.
    pw.Widget cell(String t, {pw.TextStyle? style, pw.Alignment align = pw.Alignment.centerLeft}) =>
        pw.Container(
          alignment: align,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: pw.Text(t,
              style: style ?? cellStyle,
              textAlign: align == pw.Alignment.centerRight
                  ? pw.TextAlign.right
                  : align == pw.Alignment.center
                      ? pw.TextAlign.center
                      : pw.TextAlign.left),
        );

    // A GST bill shows each line's taxable value, its GST, and the line total
    // (taxable + GST). A bill-level discount lowers the taxable value — the
    // GST column ([lineTaxOf]) is already on the discounted net — so taxable
    // is scaled by the same ratio and every row foots: taxable + GST = total.
    final discountRatio = bill.subtotal > 0
        ? (bill.subtotal - bill.discountAmount) / bill.subtotal
        : 1.0;
    double taxableOf(BillItem i) => i.quantity * i.unitPrice * discountRatio;

    // Columns
    //   GST:     # | Item | [HSN] | Qty | Rate | Taxable | GST | Total
    //   non-GST: # | Item | Qty | Rate | Amount
    // Every column except Item sizes to its widest cell (header included), so
    // amounts never wrap mid-number and nothing is wider than it needs to be.
    // Item takes whatever is left — the most room on A4, less on A5. If a bill
    // is too wide for the page, the table shrinks the sized columns in
    // proportion rather than overflowing.
    const auto = pw.IntrinsicColumnWidth();
    final widths = <int, pw.TableColumnWidth>{1: const pw.FlexColumnWidth()};
    final columnCount = 2 + (anyHsn ? 1 : 0) + (showGst ? 5 : 3);
    for (var c = 0; c < columnCount; c++) {
      widths.putIfAbsent(c, () => auto);
    }

    pw.TableRow headerRow() {
      final cells = <pw.Widget>[
        cell('#', style: headStyle, align: pw.Alignment.center),
        cell('Item name', style: headStyle),
      ];
      if (anyHsn) cells.add(cell('HSN/\nSAC', style: headStyle, align: pw.Alignment.center));
      cells.add(cell('Qty', style: headStyle, align: pw.Alignment.centerRight));
      cells.add(cell('Rate', style: headStyle, align: pw.Alignment.centerRight));
      if (showGst) {
        cells.add(cell('Taxable\nAmt', style: headStyle, align: pw.Alignment.centerRight));
        cells.add(cell('GST', style: headStyle, align: pw.Alignment.centerRight));
      }
      cells.add(cell(showGst ? 'Total' : 'Amount',
          style: headStyle, align: pw.Alignment.centerRight));
      return pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey300),
          children: cells);
    }

    pw.TableRow itemRow(int idx, BillItem i) {
      final cells = <pw.Widget>[
        cell('${idx + 1}', align: pw.Alignment.center),
        // The one column that carries an owner-typed name, so the one that
        // needs shaping when the menu is in Marathi.
        pw.Container(
          alignment: pw.Alignment.centerLeft,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: shaped.widget(i.receiptName, style: cellStyle),
        ),
      ];
      if (anyHsn) cells.add(cell(codeOf(i), align: pw.Alignment.center));
      final line = lineOf(i);
      cells.add(cell(line.qty, align: pw.Alignment.centerRight));
      cells.add(cell(money(line.price), align: pw.Alignment.centerRight));
      if (showGst) {
        final rate = i.taxRate ?? 0;
        cells.add(cell(money(taxableOf(i)), align: pw.Alignment.centerRight));
        // Rate on its own line: the column sizes to the amount, not to
        // "4267.74 (18%)" on one line.
        cells.add(cell(
            '${money(lineTaxOf(i))}\n(${_trimRate(rate)}%)',
            align: pw.Alignment.centerRight));
        cells.add(cell(money(taxableOf(i) + lineTaxOf(i)),
            align: pw.Alignment.centerRight));
      } else {
        // Without GST, Amount is the NET line value (qty × unit price),
        // matching the thermal receipt and tying back to the Sub Total.
        cells.add(cell(money(i.quantity * i.unitPrice),
            align: pw.Alignment.centerRight));
      }
      return pw.TableRow(children: cells);
    }

    // Total row. GST bill: Σ taxable ties to the summary's Taxable Amount and
    // Σ total to taxable + GST. Non-GST: Σ net Amount ties to the Sub Total.
    final totalQty = bill.items.fold<double>(0, (s, i) => s + i.quantity);
    final anyPacked = bill.items.any((i) => lineOf(i).packed);
    final totalGst = bill.items.fold<double>(0, (s, i) => s + lineTaxOf(i));
    final totalTaxable = bill.items.fold<double>(0, (s, i) => s + taxableOf(i));
    final totalAmt = showGst
        ? totalTaxable + totalGst
        : bill.items.fold<double>(0, (s, i) => s + i.quantity * i.unitPrice);

    pw.TableRow totalRow() {
      final cells = <pw.Widget>[
        cell(''),
        cell('Total', style: headStyle),
      ];
      if (anyHsn) cells.add(cell(''));
      // Blank once a line prints in boxes: "1 box" and "3 pcs" don't add up.
      cells.add(cell(anyPacked ? '' : formatQty(totalQty),
          style: headStyle, align: pw.Alignment.centerRight));
      cells.add(cell(''));
      if (showGst) {
        cells.add(cell(money(totalTaxable), style: headStyle, align: pw.Alignment.centerRight));
        cells.add(cell(money(totalGst), style: headStyle, align: pw.Alignment.centerRight));
      }
      cells.add(cell(money(totalAmt), style: headStyle, align: pw.Alignment.centerRight));
      return pw.TableRow(children: cells);
    }

    return pw.Table(
      border: pw.TableBorder.all(width: 0.6),
      columnWidths: widths,
      children: [
        headerRow(),
        for (var idx = 0; idx < bill.items.length; idx++)
          itemRow(idx, bill.items[idx]),
        totalRow(),
      ],
    );
  }

  // --- Summary: amount-in-words + totals ------------------------------------
  static pw.Widget _summary(Bill bill, double grandTotal, bool showGst,
      GstSplit<_HsnAgg> gst, String Function(num) money) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          flex: 3,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                  bill.status == 'quotation'
                      ? 'Amount in Words'
                      : 'Invoice Amount in Words',
                  style: const pw.TextStyle(fontSize: 9)),
              pw.SizedBox(height: 2),
              pw.Text(amountToWords(grandTotal),
                  style: pw.TextStyle(
                      fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              // A quotation takes no money, so it has no payment mode; nor
              // does a draft printed to pay later (mode unknown until paid).
              if (bill.status != 'quotation' && bill.status != 'draft')
              pw.Text('Payment mode',
                  style: const pw.TextStyle(fontSize: 9)),
              // A split bill: "Cash Rs.300.00 + Credit Rs.200.00" (Rs., not
              // ₹ — the base PDF font has no ₹ glyph). With old dues collected
              // it is everything handed over, not just this bill's share.
              if (bill.status != 'quotation' && bill.status != 'draft')
              pw.Text(
                  bill.tendered.length > 1 || bill.collected.isNotEmpty
                      ? bill.tendered
                          .map((p) =>
                              '${_titleCase(p.mode)} Rs.${p.amount.toStringAsFixed(2)}')
                          .join(' + ')
                      : _titleCase(bill.paymentMode),
                  style: pw.TextStyle(
                      fontSize: 10, fontWeight: pw.FontWeight.bold)),
              // A credit bill's payments since: "Paid in Bill 0012 · Cash".
              for (final p in bill.creditPayments)
                pw.Text(
                    '${p.paidInBillNumber != null ? 'Paid in Bill ${stripBillPrefix(p.paidInBillNumber!)}' : 'Paid'}'
                    ' · ${_titleCase(p.mode)} · ${p.createdAt.toLocal().toString().substring(0, 10)}'
                    '  Rs.${p.amount.toStringAsFixed(2)}',
                    style: const pw.TextStyle(fontSize: 9)),
              if (bill.isUnpaidCredit &&
                  (bill.creditAmount != null ||
                      bill.creditPayments.isNotEmpty)) ...[
                pw.SizedBox(height: 6),
                pw.Text('Balance due',
                    style: const pw.TextStyle(fontSize: 9)),
                pw.Text('Rs.${bill.amountDue.toStringAsFixed(2)}',
                    style: pw.TextStyle(
                        fontSize: 10, fontWeight: pw.FontWeight.bold)),
              ],
            ],
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          flex: 2,
          child: pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.6)),
            child: pw.Column(
              children: [
                // Order: Sub Total, Discount, then CGST/SGST (each half the tax),
                // Round Off, Grand Total. Discount precedes tax because tax is on
                // the discounted net. GST off → no tax rows at all, even if the
                // bill still stores a tax_amount from when the toggle was on.
                // A GST bill heads with the Taxable Amount (the value GST is
                // charged on, = the table's Taxable Amt total). With a discount
                // that is the discounted net, so Sub Total and Discount stay
                // above it to show where it came from.
                if (!showGst || bill.discountAmount > 0)
                  _totRow('Sub Total', money(bill.subtotal)),
                if (bill.discountAmount > 0)
                  _totRow('Discount', '- ${money(bill.discountAmount)}'),
                if (showGst)
                  _totRow('Taxable Amount',
                      money(bill.subtotal - bill.discountAmount)),
                if (showGst) ...[
                  _totRow('CGST', money(gst.cgst)),
                  _totRow('SGST', money(gst.sgst)),
                ],
                // Additional charges — after tax (added on top of the taxed
                // amount; no GST on them).
                for (final c in bill.additionalCharges)
                  _totRow(c.name, '+ ${money(c.amount)}'),
                if (bill.roundOff != 0)
                  _totRow('Round Off',
                      '${bill.roundOff < 0 ? '- ' : '+ '}${money(bill.roundOff.abs())}'),
                pw.Container(height: 0.6, color: PdfColors.black),
                _totRow('Grand Total', money(grandTotal), bold: true),
                // Old credit bills paid off with this one, then the total
                // handed over.
                if (bill.collected.isNotEmpty) ...[
                  for (final c in bill.collected)
                    _totRow('Prev. due · Bill ${c.displayNumber}',
                        '+ ${money(c.amount)}'),
                  pw.Container(height: 0.6, color: PdfColors.black),
                  // "Total", not "Total Paid": part of it may have gone on
                  // credit again.
                  _totRow('Total',
                      money(grandTotal + bill.collectedTotal),
                      bold: true),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _totRow(String k, String v, {bool bold = false}) {
    final style = pw.TextStyle(
        fontSize: bold ? 11 : 10,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      // The label takes the remaining width with a fixed gap before the value:
      // on A5, "Taxable Amount" and a five-figure value otherwise touch.
      child: pw.Row(
        children: [
          pw.Expanded(child: pw.Text(k, style: style)),
          pw.SizedBox(width: 6),
          pw.Text(v, style: style),
        ],
      ),
    );
  }

  // --- HSN-wise CGST/SGST table --------------------------------------------
  /// HSN + rate groups of [bill], split by [gstSplit].
  static GstSplit<_HsnAgg> _hsnSplit(
      Bill bill,
      String Function(BillItem) codeOf,
      double Function(BillItem) lineTaxOf) {
    // Group by HSN code: taxable = Σ qty*unitPrice, tax = Σ lineTax, rate = taxRate.
    //
    // A bill-level discount reduces the taxable value and the tax charged on it.
    // We spread it proportionally across HSN groups (by their share of the net
    // subtotal) so this detailed breakdown reconciles to the bill's stored
    // taxable/tax and grand total. `netSubtotal` is the pre-discount taxable
    // base; `discountFactor` scales every group's taxable + tax down uniformly.
    final netSubtotal = bill.items
        .fold<double>(0, (s, i) => s + i.quantity * i.unitPrice);
    final discountFactor = netSubtotal > 0
        ? (netSubtotal - bill.discountAmount) / netSubtotal
        : 1.0;
    final groups = <String, _HsnAgg>{};
    for (final i in bill.items) {
      final code = codeOf(i);
      final taxable = i.quantity * i.unitPrice * discountFactor;
      // lineTaxOf is ALREADY on the discounted net (see build()); scaling it
      // by discountFactor again under-stated the tax on every discounted bill,
      // so this table disagreed with the CGST/SGST in the summary box.
      final tax = lineTaxOf(i);
      // One row per HSN code AND rate. Keyed on the code alone, items with no
      // HSN (or one code at two rates) merged into a single row showing the
      // first item's rate against everyone's tax.
      final rate = i.taxRate ?? 0;
      final g = groups.putIfAbsent(
          '$code|$rate', () => _HsnAgg(code: code, rate: rate));
      g.taxable += taxable;
      g.tax += tax;
    }
    return gstSplit(
        [for (final g in groups.values) (g, g.taxable, g.tax)], bill.taxAmount);
  }

  // --- HSN-wise CGST/SGST table --------------------------------------------
  static pw.Widget _hsnTable(
      GstSplit<_HsnAgg> gst, String Function(num) money) {

    final headStyle = pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold);
    final cellStyle = const pw.TextStyle(fontSize: 8.5);
    pw.Widget c(String t, {pw.TextStyle? style, pw.Alignment align = pw.Alignment.centerRight}) =>
        pw.Container(
            alignment: align,
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: pw.Text(t,
                style: style ?? cellStyle,
                textAlign: align == pw.Alignment.centerLeft
                    ? pw.TextAlign.left
                    : pw.TextAlign.right));

    // Columns size to their content (the table default) and share out any
    // spare width. Two-line headers keep that content narrow, so on A5 the
    // amounts stay on one line instead of wrapping under a wide header.
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
        children: [
          c('HSN/\nSAC', style: headStyle, align: pw.Alignment.centerLeft),
          c('Taxable\namount', style: headStyle),
          c('CGST\nRate', style: headStyle),
          c('CGST\nAmt', style: headStyle),
          c('SGST\nRate', style: headStyle),
          c('SGST\nAmt', style: headStyle),
          c('Total\nTax', style: headStyle),
        ],
      ),
    ];

    var totTaxable = 0.0;
    for (final s in gst.groups) {
      final g = s.data;
      totTaxable += s.taxable;
      final half = g.rate / 2;
      rows.add(pw.TableRow(children: [
        c(g.code, align: pw.Alignment.centerLeft),
        c(money(s.taxable)),
        c('${_trimRate(half)}%'),
        c(money(s.cgst)),
        c('${_trimRate(half)}%'),
        c(money(s.sgst)),
        c(money(s.tax)),
      ]));
    }

    rows.add(pw.TableRow(children: [
      c('Total', style: headStyle, align: pw.Alignment.centerLeft),
      c(money(totTaxable), style: headStyle),
      c(''),
      c(money(gst.cgst), style: headStyle),
      c(''),
      c(money(gst.sgst), style: headStyle),
      c(money(gst.cgst + gst.sgst), style: headStyle),
    ]));

    return pw.Table(border: pw.TableBorder.all(width: 0.6), children: rows);
  }

  // --- Footer ---------------------------------------------------------------
  static pw.Widget _footer(
      String businessName, String? note, ShapedText shaped,
      {bool showTerms = true,
      List<String> bank = const [],
      String shopNote = ''}) {
    final bold = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (shopNote.isNotEmpty) ...[
                pw.Text('Note', style: bold),
                shaped.widget(shopNote, style: const pw.TextStyle(fontSize: 9)),
                if (showTerms) pw.SizedBox(height: 6),
              ],
              if (showTerms) ...[
                pw.Text('Terms and conditions', style: bold),
                shaped.widget(
                    (note != null && note.trim().isNotEmpty)
                        ? note
                        : 'Thanks for doing business with us!',
                    style: const pw.TextStyle(fontSize: 9)),
              ],
              if (bank.isNotEmpty) ...[
                if (showTerms) pw.SizedBox(height: 6),
                pw.Text('Bank Details', style: bold),
                for (final l in bank)
                  shaped.widget(l, style: const pw.TextStyle(fontSize: 9)),
              ],
            ],
          ),
        ),
        shaped.widget('For: $businessName',
            bold: true,
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
      ],
    );
  }

  // --- helpers --------------------------------------------------------------
  /// Rate without trailing ".0" (e.g. 9, 2.5).
  static String _trimRate(num r) {
    if (r == r.roundToDouble()) return r.toInt().toString();
    return r.toString();
  }

  static String _titleCase(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _HsnAgg {
  final String code;
  final double rate;
  double taxable = 0;
  double tax = 0;
  _HsnAgg({required this.code, required this.rate});
}
