import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twv/features/admin/activity/activity_detail.dart';

/// M77 (Probid 30 Nov): an Activity row opens its detail: sets of a workout, a change old → new with who made it.
void main() {
  Widget host(Widget w) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: w))));

  testWidgets('workout detail lists the exercise, its sets and the BPM target', (t) async {
    await t.pumpWidget(host(const ActivityDetailBody({
      'stats': [{'label': 'Sets', 'value': '6 of 6'}],
      'sections': [
        {'title': 'Treadmill', 'sub': 'Target 120–140 bpm · got 132 bpm', 'rows': [{'label': 'Set 1', 'value': '12:00 · 132 bpm', 'sub': ''}]},
      ],
    })));
    expect(find.text('Treadmill'), findsOneWidget);
    expect(find.text('Target 120–140 bpm · got 132 bpm'), findsOneWidget);
    expect(find.text('12:00 · 132 bpm'), findsOneWidget);
    expect(find.text('6 of 6'), findsOneWidget);
  });

  testWidgets('a change shows old, new and who', (t) async {
    await t.pumpWidget(host(const ActivityDetailBody({
      'who': 'Vimal',
      'source': 'Admin · Web',
      'change': {'from': 'On', 'to': 'Off'},
      'stats': [],
      'sections': [],
    })));
    expect(find.text('On'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('By Vimal · Admin · Web'), findsOneWidget);
  });
}
