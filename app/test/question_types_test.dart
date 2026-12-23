import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twv/core/widgets/tooltip.dart';
import 'package:twv/features/admin/forms/options_editor.dart';
import 'package:twv/features/client/checkins/checkins_model.dart';
import 'package:twv/features/client/checkins/checkins_parts.dart';

/// M76 (Probid 30 Nov): option cards with icon / subtitle / hint, an exclusive None, Yes / No follow-ups on No,
/// the goal-weight line, and the builder's options editor with its answer warning.
void main() {
  Widget host(Widget w) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: w))));

  testWidgets('multiple choice: the hint shows once picked and None goes alone', (t) async {
    Object? v;
    final q = CkQ({
      'id': 1, 'text': 'Injuries?', 'type': 'multiple', 'options': ['Knee', 'Back', 'No injuries'],
      'settings': {'opts': [{'icon': 'run', 'hint': 'Tell your coach which knee'}, {'sub': 'Lower back too'}, {'none': true}]},
    });
    await t.pumpWidget(host(StatefulBuilder(builder: (_, set) => CkChoice(q: q, value: v, onChanged: (x) => set(() => v = x)))));
    expect(find.text('Lower back too'), findsOneWidget);
    expect(find.text('Tell your coach which knee'), findsNothing);
    await t.tap(find.text('Knee'));
    await t.pump();
    expect(find.text('Tell your coach which knee'), findsOneWidget);
    await t.tap(find.text('Back'));
    await t.pump();
    expect(v, ['Knee', 'Back']);
    await t.tap(find.text('No injuries'));
    await t.pump();
    expect(v, ['No injuries']);
    await t.tap(find.text('Back'));
    await t.pump();
    expect(v, ['Back']);
    expect(t.takeException(), isNull);
  });

  test('a follow-up can hang on No, and a goal weight shows what is left', () {
    final yn = CkQ({'id': 1, 'text': 'Cleared?', 'type': 'yes_no', 'settings': {'uid': 'doc'}});
    final why = CkQ({'id': 2, 'text': 'Why not?', 'type': 'short', 'settings': {'show_if': {'uid': 'doc', 'is': 'no'}}});
    expect(shownQs([yn, why], (q) => q.id == 1 ? true : null).length, 1);
    expect(shownQs([yn, why], (q) => q.id == 1 ? false : null).length, 2);
    final w = CkQ({'id': 3, 'text': 'Weight', 'type': 'number', 'metric': 'weight', 'settings': {'uid': 'w'}});
    final g = CkQ({'id': 4, 'text': 'Goal weight', 'type': 'number', 'settings': {'unit': 'lb', 'compare': {'uid': 'w', 'rule': 'less'}}});
    // asked in the client's own unit (kg here, D-105), so the coach's lb goal is shown and typed in kg
    expect(compareLine(g, [w, g], (q) => q.id == 3 ? 80 : 75), '5 kg to lose');
    // a goal number without a unit takes the unit of the weight it is compared with (22 Dec type test)
    final g2 = CkQ({'id': 5, 'text': 'Goal weight', 'type': 'number', 'settings': {'compare': {'uid': 'w', 'rule': 'less'}}});
    expect(compareLine(g2, [w, g2], (q) => q.id == 3 ? 70 : 62), '8 kg to lose');
    // the coach's unit in the question text follows the client's unit (PC test 23 Dec)
    expect(CkQ({'id': 6, 'text': 'Goal weight (lb)', 'type': 'number', 'settings': {'unit': 'lb'}}).text, 'Goal weight (kg)');
  });

  testWidgets('options editor: cards, add, and a warning before removing an answered option', (t) async {
    final rows = [OptDraft('Veg', {'sub': 'No meat'}), OptDraft('Non-veg', null)];
    await t.pumpWidget(host(OptionsEditor(rows: rows, type: 'single', uses: const {'Veg': 3})));
    expect(find.text('No meat'), findsOneWidget);
    await t.tap(find.text('Add option'));
    await t.pump();
    expect(rows.length, 3);
    final remove = find.byWidgetPredicate((w) => w is AppTooltip && w.message == 'Remove').first;
    await t.ensureVisible(remove);
    await t.tap(remove);
    await t.pump();
    expect(rows.length, 3); // asks first
    expect(find.textContaining('3 answers picked "Veg"'), findsOneWidget);
    await t.tap(find.text('Remove anyway'));
    await t.pump();
    expect(rows.map((r) => r.orig), ['Non-veg', '']);
    expect(t.takeException(), isNull);
  });

  testWidgets('date and phone answers', (t) async {
    Object? ph;
    final q = CkQ({'id': 1, 'text': 'Phone', 'type': 'phone', 'settings': {'cc': '+91'}});
    await t.pumpWidget(host(Column(children: [
      CkPhone(q: q, value: null, onChanged: (x) => ph = x),
      CkDate(q: CkQ({'id': 2, 'text': 'Born', 'type': 'date', 'settings': {'min_age': 14}}), value: '1995-05-04', onPick: (_) {}),
    ])));
    await t.enterText(find.byType(TextField), '98765 43210');
    await t.pump();
    expect(ph, '+91 9876543210');
    expect(find.text('4 May 1995'), findsOneWidget);
  });
}
