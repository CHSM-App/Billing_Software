import 'dart:io';

import 'package:Vittam/widgets/tab_selectable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('first card focused on arrival; Tab cycles cards only',
      (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          TextButton(onPressed: () {}, child: const Text('outside')),
          for (var i = 0; i < 3; i++)
            TabSelectable(
              onSelect: () => picked.add(i),
              child: Row(children: [
                Text('card $i'),
                TextButton(onPressed: () {}, child: const Text('inner')),
              ]),
            ),
        ]),
      ),
    ));
    await tester.pump();

    Future<void> press(LogicalKeyboardKey k, {bool shift = false}) async {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(k);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump(const Duration(milliseconds: 200));
    }

    await press(LogicalKeyboardKey.enter); // nothing pressed yet: card 0
    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.enter); // card 2
    await press(LogicalKeyboardKey.tab); // wraps past 'outside' to card 0
    await press(LogicalKeyboardKey.tab, shift: true); // back to card 2
    await press(LogicalKeyboardKey.enter);
    expect(picked, [0, 2, 2]);
  }, skip: !Platform.isWindows);
}
