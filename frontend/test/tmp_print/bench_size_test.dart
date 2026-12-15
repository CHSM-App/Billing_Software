import 'dart:io';
import 'dart:ui' as ui;

import 'package:Vittam/services/printer_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('bench sizes', (t) async {
    await t.runAsync(() async {
      final l = FontLoader('monospace')
        ..addFont(Future.value(ByteData.sublistView(File(r'C:\Windows\Fonts\consola.ttf').readAsBytesSync())));
      await l.load();
      final codec = await ui.instantiateImageCodec(File('assets/logo.png').readAsBytesSync(), targetWidth: 600);
      final logo = (await codec.getNextFrame()).image;
      for (final c in [false, true]) {
        final b = await PrinterService.instance.buildBenchPayload(raster: true, compact: c, logo: logo);
        // ignore: avoid_print
        print('compact=$c ${b.length} bytes');
      }
      final txt = await PrinterService.instance.buildBenchPayload(raster: false);
      // ignore: avoid_print
      print('text ${txt.length} bytes');
    });
  });
}
