import 'dart:typed_data';

import 'package:Vittam/services/raster_lab.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compact raster: blank rows become a feed, bands stop at the last ink', () {
    // 4 bytes per row: ink at the left, two blank rows, ink in byte 2.
    final bits = Uint8List.fromList([
      0x80, 0, 0, 0,
      0, 0, 0, 0,
      0, 0, 0, 0,
      0, 0, 0x01, 0,
      0x40, 0, 0, 0,
    ]);
    expect(RasterLab.compactGsv0(bits, 4, 5), [
      0x1D, 0x76, 0x30, 0, 1, 0, 1, 0, 0x80, // 1 byte wide, 1 row
      0x1B, 0x4A, 2, // feed the 2 blank rows
      0x1D, 0x76, 0x30, 0, 3, 0, 2, 0, 0, 0, 0x01, 0x40, 0, 0, // 3 wide, 2 rows
    ]);
  });

  test('compact raster: long blank runs and tall ink split at the limits', () {
    final blank = RasterLab.compactGsv0(Uint8List(600), 1, 600);
    expect(blank, [0x1B, 0x4A, 255, 0x1B, 0x4A, 255, 0x1B, 0x4A, 90]);

    final ink = RasterLab.compactGsv0(
        Uint8List.fromList(List.filled(5, 0xFF)), 1, 5,
        bandHeight: 3);
    expect(ink, [
      0x1D, 0x76, 0x30, 0, 1, 0, 3, 0, 0xFF, 0xFF, 0xFF,
      0x1D, 0x76, 0x30, 0, 1, 0, 2, 0, 0xFF, 0xFF,
    ]);
  });
}
