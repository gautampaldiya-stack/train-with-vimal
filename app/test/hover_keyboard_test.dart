import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twv/core/widgets/hover.dart';

/// Keyboard on web (Probid 2 Dec): Tab reaches a tappable Hover, Enter / Space tap it, a disabled one is skipped.
void main() {
  testWidgets('Tab focuses a Hover, Enter and Space tap it, disabled is skipped', (t) async {
    var a = 0, b = 0;
    Widget box(String s) => SizedBox(width: 80, height: 40, child: Text(s));
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          Hover(onTap: () => a++, builder: (_, h, _) => box(h ? 'A lit' : 'A')),
          Hover(onTap: () => b++, enabled: false, builder: (_, h, _) => box('off')),
          Hover(onTap: () => b++, builder: (_, h, _) => box(h ? 'B lit' : 'B')),
        ]),
      ),
    ));
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    expect(find.text('A lit'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pump();
    expect(a, 2);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    expect(find.text('B lit'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(b, 1);
  });
}
