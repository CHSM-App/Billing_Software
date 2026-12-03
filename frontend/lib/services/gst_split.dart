import '../models/models.dart';

/// One group (a tax rate, or HSN + rate) of a [GstSplit], in paise.
class GstSplitGroup<T> {
  GstSplitGroup(this.data, this.taxable, this.taxPaise);
  final T data;
  final double taxable;
  int taxPaise;
  double get tax => taxPaise / 100;
  double get cgst => ((taxPaise + 1) >> 1) / 100; // takes the odd paisa
  double get sgst => (taxPaise >> 1) / 100;
}

class GstSplit<T> {
  GstSplit(this.groups, this.cgst, this.sgst);
  final List<GstSplitGroup<T>> groups;
  final double cgst;
  final double sgst;
}

/// Split a bill's tax into per-group CGST/SGST (for a GST summary table) and
/// the CGST/SGST totals that go with it — the same rule as the backend's
/// gstSplit (backend/src/vendorBillMath.js), so the WhatsApp link, the PDF and
/// the thermal receipt print the same paise.
///
/// Each group's tax is rounded to paise; the paise that rounding gains or
/// loses go to the largest group so the groups add back to [totalTax]; each
/// group is halved with the odd paisa to CGST. The totals are the SUM of the
/// group halves — halving the total separately could differ by a paisa from
/// the table (120 incl. 5% printed SGST 2.86 in the summary, 2.85 in the
/// totals). With no groups, or groups that don't reconcile (data drift, not
/// rounding), the totals fall back to halving [totalTax].
///
/// [groups]: (data, taxable, unrounded tax) per group.
GstSplit<T> gstSplit<T>(List<(T, double, double)> groups, double totalTax) {
  final totalPaise = (totalTax * 100).round();
  final out = [
    for (final (d, taxable, tax) in groups)
      GstSplitGroup(d, taxable, (tax * 100).round()),
  ];
  final diff = totalPaise - out.fold<int>(0, (s, g) => s + g.taxPaise);
  if (out.isNotEmpty && diff != 0 && diff.abs() <= out.length) {
    out.reduce((a, b) => b.taxPaise.abs() > a.taxPaise.abs() ? b : a).taxPaise +=
        diff;
  }
  var cgst = 0, sgst = 0;
  for (final g in out) {
    cgst += (g.taxPaise + 1) >> 1;
    sgst += g.taxPaise >> 1;
  }
  if (cgst + sgst != totalPaise) {
    cgst = (totalPaise + 1) >> 1;
    sgst = totalPaise >> 1;
  }
  return GstSplit(out, cgst / 100, sgst / 100);
}

/// [gstSplit] of a saved bill grouped by tax rate — the card receipt's grouping
/// (backend routes/receipt.js). Line tax is backed out of line_total and scaled
/// by the bill-level discount, as there.
GstSplit<double> gstSplitByRate(Bill bill) {
  final ratio = bill.subtotal > 0
      ? (bill.subtotal - bill.discountAmount) / bill.subtotal
      : 1.0;
  final byRate = <double, (double, double)>{};
  for (final i in bill.items) {
    final rate = i.taxRate ?? 0;
    if (rate <= 0) continue;
    final taxable = i.quantity * i.unitPrice;
    final (t, x) = byRate[rate] ?? (0.0, 0.0);
    byRate[rate] = (t + taxable * ratio, x + (i.lineTotal - taxable) * ratio);
  }
  final rates = byRate.keys.toList()..sort();
  return gstSplit(
      [for (final r in rates) (r, byRate[r]!.$1, byRate[r]!.$2)], bill.taxAmount);
}
