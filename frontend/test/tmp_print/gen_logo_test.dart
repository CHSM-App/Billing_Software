// Temporary: a bill-like receipt with the logo, as raw ESC/POS files.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:Vittam/services/raster_lab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> load(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

void main() {
  testWidgets('dump logo payloads', (t) async {
    final out = Platform.environment['OUT']!;
    await t.runAsync(() async {
      await load('monospace', r'C:\Windows\Fonts\consola.ttf');
      await load('NotoSansDevanagari', 'assets/fonts/NotoSansDevanagari-Regular.ttf');
      final codec = await ui.instantiateImageCodec(
          File('assets/logo.png').readAsBytesSync(), targetWidth: 600);
      final logo = (await codec.getNextFrame()).image;
      const cut = [0x0A, 0x0A, 0x0A, 0x1D, 0x56, 0x42, 0x00];
      for (final compact in [false, true]) {
        final name = compact ? 'final_compact' : 'final_full';
        final rows = [
          ReceiptRow.center('[$name]', size: 20),
          ReceiptRow.image(logo),
          ReceiptRow.center('VENGURLA TEST SHOP', size: 30, bold: true),
          ReceiptRow.center('Main Road, Vengurla', size: 22),
          ReceiptRow.rule(bold: true),
          for (var i = 1; i <= 8; i++)
            ReceiptRow.cols([
              ReceiptCell('Item $i', widthFraction: 0.6),
              ReceiptCell('1', align: TextAlign.right, widthFraction: 0.15),
              ReceiptCell('${i * 10}.00', align: TextAlign.right, widthFraction: 0.25),
            ]),
          ReceiptRow.rule(bold: true),
          ReceiptRow.center('TOTAL 360.00', size: 28, bold: true),
          ReceiptRow.center('*** END ***', size: 22),
        ];
        final b = await RasterLab.rowsToReceiptRaster(rows, compact: compact);
        if (!compact) File('$out/final_preview.png').writeAsBytesSync(await RasterLab.receiptPreviewPng(rows));
        File('$out/$name.bin').writeAsBytesSync([...b, ...cut]);
        // ignore: avoid_print
        print('$name ${b.length + cut.length} bytes');
      }
    });
  });
}
