import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twv/core/widgets/button.dart';

/// Probid 30 Nov: the form builder's Preview did nothing. A button with a tooltip must still act on a tap.
void main() {
  testWidgets('a button with a tooltip acts on a tap', (t) async {
    var n = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: AppButton('Preview', tooltip: 'Preview', onPressed: () => n++)))));
    await t.tap(find.text('Preview'));
    await t.pump(const Duration(seconds: 4));
    expect(n, 1);
  });
}
