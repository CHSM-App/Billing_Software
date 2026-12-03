import 'package:Vittam/services/gst_split.dart';
import 'package:flutter_test/flutter_test.dart';

/// Same cases as backend tests/unit/gstSplit.test.js — the two must agree.
void main() {
  test('120 incl. 5%: summary and totals both 2.86 / 2.85', () {
    final s = gstSplit([('5', 114.2857, 5.714285)], 5.71);
    expect(s.groups.single.cgst, 2.86);
    expect(s.groups.single.sgst, 2.85);
    expect((s.cgst, s.sgst), (2.86, 2.85));
  });

  test('rounding paise land on the largest group', () {
    final s = gstSplit([('a', 0, 0.005), ('b', 0, 0.0049)], 0.01);
    expect(s.groups.fold<int>(0, (t, g) => t + g.taxPaise), 1);
    expect(((s.cgst + s.sgst) * 100).round(), 1);
  });

  test('totals are the sum of the group halves', () {
    final s = gstSplit([('a', 0, 0.01), ('b', 0, 0.01)], 0.02);
    expect((s.cgst, s.sgst), (0.02, 0.0));
  });

  test('no groups / drifted data fall back to halving the stored tax', () {
    expect((gstSplit<String>([], 5.71).cgst, gstSplit<String>([], 5.71).sgst),
        (2.86, 2.85));
    final d = gstSplit([('a', 0, 1.0)], 5.71);
    expect((d.cgst, d.sgst), (2.86, 2.85));
  });
}
