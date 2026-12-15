// Temporary: writes the speed-test receipt as raw ESC/POS files so they can be
// sent to a printer from the PC. Delete after the printer tests.
import 'dart:io';
import 'dart:typed_data';

import 'package:Vittam/services/raster_lab.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> load(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

void main() {
  testWidgets('dump payloads', (t) async {
    final out = Platform.environment['OUT']!;
    await t.runAsync(() async {
      await load('monospace', r'C:\Windows\Fonts\consola.ttf');
      await load('NotoSansDevanagari', 'assets/fonts/NotoSansDevanagari-Regular.ttf');
      const cols = 46;
      String c(String s) => s.padLeft((cols + s.length) ~/ 2).padRight(cols);
      String row(String l, String r) => l + ' ' * (cols - l.length - r.length) + r;
      final lines = [
        c('PC PRINT TEST'),
        '-' * cols,
        for (var i = 1; i <= 20; i++)
          row('${i.toString().padLeft(2, '0')} Test item number $i', '${i * 10}.00'),
        '-' * cols,
        row('TOTAL', '18300.00'),
        '-' * cols,
        c('If you can read this line,'),
        c('the whole receipt arrived.'),
        c('*** END ***'),
      ];
      const cut = [0x0A, 0x0A, 0x0A, 0x1D, 0x56, 0x42, 0x00];
      Future<void> dump(String name, {bool compact = false, int band = 256, String? tag}) async {
        final l = [c('[$name]'), ...lines];
        final b = await RasterLab.linesToReceiptRaster(l, compact: compact, bandHeight: band, fontSize: 21);
        File('$out/$name.bin').writeAsBytesSync([...b, ...cut]);
        // ignore: avoid_print
        print('$name ${b.length + cut.length} bytes');
      }
      await dump('normal');
      await dump('compact', compact: true);
      await dump('band512', band: 512);
      await dump('band1024', band: 1024);
      final text = [for (final x in [c('[text]'), ...lines]) ...[...x.codeUnits, 0x0A], ...cut];
      File('$out/text.bin').writeAsBytesSync(text);
      // ignore: avoid_print
      print('text ${text.length} bytes');
    });
  });
}
