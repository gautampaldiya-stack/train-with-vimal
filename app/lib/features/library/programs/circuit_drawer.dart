import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/rest_picker.dart';
import '../../trainer/client_profile/cp_plans_edit.dart' show parseKg, showExercisePicker;
import '../../trainer/client_profile/cp_plans_model.dart' show exName, loadText, planRowOf;
import '../../trainer/client_profile/cp_plans_parts.dart' show numTag;
import '../../trainer/me/me_common.dart' show meField;
import '../exercises/ex_common.dart' show ExCover;
import '../lib_common.dart';

/// One exercise of the circuit being edited: the plan row and its two boxes.
class _Row {
  _Row(this.e)
      : reps = TextEditingController(text: '${e['reps'] ?? ''}'),
        kg = TextEditingController(text: loadText(e).replaceAll(' kg', ''));
  final Map e;
  final TextEditingController reps, kg;
  void dispose() {
    reps.dispose();
    kg.dispose();
  }
}

class _Draft extends ChangeNotifier {
  _Draft(Map c, List<Map> members)
      : name = TextEditingController(text: '${c['name'] ?? ''}'),
        rounds = (c['rounds'] as num?)?.toInt() ?? 3,
        restEx = (c['rest_exercises'] as num?)?.toInt() ?? 0,
        restRounds = (c['rest_rounds'] as num?)?.toInt() ?? 60,
        rows = [for (final m in members) _Row(Map.of(m))];
  final TextEditingController name;
  int rounds, restEx, restRounds;
  final List<_Row> rows;
  String? error;
  void touch() => notifyListeners();
  @override
  void dispose() {
    name.dispose();
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }
}

/// Add / Edit circuit (tracker P, Probid 1 Dec): a name, the rounds, the rest between exercises (default none) and
/// between rounds, and the exercises in order, each with its reps or time and an optional weight. Returns the plan
/// rows of the circuit (each carrying the same `circuit` and sets = rounds), or null when closed.
/// [circuitKey] is the circuit's key (C1, C2 …); [have] the exercise ids already on the day (greyed in the picker).
Future<List<Map>?> showCircuitDrawer(BuildContext context,
    {required String sub, required String circuitKey, Map? circuit, List<Map> members = const [], Set<String> have = const {}, String who = 'the client'}) {
  final d = _Draft(circuit ?? const {}, members);
  final editing = members.isNotEmpty;

  Future<void> add(BuildContext ctx) async {
    final picked = await showExercisePicker(ctx,
        title: 'Add to the circuit', sub: sub, single: false, need: 1, have: {...have, for (final r in d.rows) '${r.e['exercise']}'});
    if (picked == null || picked.isEmpty) return;
    for (final x in picked) {
      final row = planRowOf(x);
      row['reps'] = '${x['default_reps'] ?? '10'}';
      d.rows.add(_Row(row));
    }
    d.error = null;
    d.touch();
  }

  void save(BuildContext ctx) {
    if (d.rows.length < 2) {
      d.error = 'Add at least 2 exercises. A circuit is a few exercises done one after another.';
      d.touch();
      return;
    }
    if (d.rows.any((r) => r.reps.text.trim().isEmpty)) {
      d.error = 'Enter reps or a time for every exercise, e.g. 12 or 45 s.';
      d.touch();
      return;
    }
    final c = <String, dynamic>{
      'key': circuitKey,
      'name': d.name.text.trim().isEmpty ? 'Circuit' : d.name.text.trim(),
      'rounds': d.rounds,
      'rest_exercises': d.restEx,
      'rest_rounds': d.restRounds,
    };
    Navigator.of(ctx).pop([
      for (final r in d.rows)
        {
          ...r.e,
          'reps': r.reps.text.trim(),
          'target_weight_kg': parseKg(r.kg.text),
          'sets': d.rounds,
          'superset_group': '',
          'circuit': c,
        },
    ]);
  }

  return showAppDrawer<List<Map>>(
    context,
    title: editing ? 'Edit circuit' : 'Add circuit',
    sub: sub,
    icon: AppIcons.repeat,
    builder: (ctx) => ListenableBuilder(
      listenable: d,
      builder: (ctx, _) {
        final phone = ctx.isPhone;
        Widget pair(Widget a, Widget b) => phone
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [a, b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Expanded(child: a), Expanded(child: b)]);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          const SizedBox(height: 2),
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
            const Padding(padding: EdgeInsets.only(top: 1), child: AppIcon(AppIcons.info, size: 15, color: AppColors.muted)),
            Expanded(
              child: Text('${_cap(who)} does every exercise once, one after another. That is one round. Then rests and starts the next round.',
                  style: AppText.cap),
            ),
          ]),
          pair(
            meField('Circuit name', AppTextField(controller: d.name, placeholder: 'e.g. Finisher')),
            meField('Rounds', LibStepper(value: d.rounds, unit: '', min: 1, max: 12, onChanged: (v) {
              d.rounds = v;
              d.touch();
            })),
          ),
          pair(
            meField('Rest between exercises', RestField(title: 'Rest between exercises', value: d.restEx, maxMinutes: 5, onChanged: (v) {
              d.restEx = (v ?? 0).clamp(0, 300);
              d.touch();
            }), hint: 'Off = straight to the next exercise'),
            meField('Rest between rounds', RestField(title: 'Rest between rounds', value: d.restRounds, maxMinutes: 10, onChanged: (v) {
              d.restRounds = (v ?? 0).clamp(0, 600);
              d.touch();
            })),
          ),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
            child: Row(children: [
              Expanded(child: Text('Exercises${d.rows.isEmpty ? '' : ' (${d.rows.length})'}', style: AppText.s(14, W.w7))),
              AppButton('Add exercises', icon: AppIcons.plus, size: BtnSize.sm, onPressed: () => add(ctx)),
            ]),
          ),
          if (d.rows.isEmpty)
            Text('No exercises yet. Add the exercises in the order they are done.', style: AppText.s(13, W.w5, color: AppColors.muted))
          else
            for (final (i, r) in d.rows.indexed) _rowOf(ctx, d, i, r, phone: phone),
          if (d.error != null) Text(d.error!, style: AppText.s(13, W.w6, color: AppColors.badText)),
          const SizedBox(height: 4),
        ]);
      },
    ),
    footer: (ctx) => [
      if (!ctx.isPhone)
        Expanded(
          child: ListenableBuilder(
            listenable: d,
            builder: (_, _) => Text('${d.rows.length} exercises · ${d.rounds} ${d.rounds == 1 ? 'round' : 'rounds'}', style: AppText.cap),
          ),
        ),
      if (!ctx.isPhone) AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop()),
      AppButton.primary(editing ? 'Save circuit' : 'Add circuit', icon: AppIcons.check, expand: ctx.isPhone, onPressed: () => save(ctx)),
    ],
  ).whenComplete(() => disposeLater([d]));
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// One exercise of the circuit: number, picture, name, Reps or time, Weight, ↑ ↓ and remove.
Widget _rowOf(BuildContext ctx, _Draft d, int i, _Row r, {required bool phone}) {
  final x = (r.e['exercise_detail'] as Map?) ?? const {};
  void move(int by) {
    final j = i + by;
    if (j < 0 || j >= d.rows.length) return;
    final t = d.rows[i];
    d.rows[i] = d.rows[j];
    d.rows[j] = t;
    d.touch();
  }

  final reps = AppTextField(controller: r.reps, placeholder: '12 or 45 s', height: 36, onChanged: (_) {
    if (d.error != null) {
      d.error = null;
      d.touch();
    }
  });
  final kg = AppTextField(controller: r.kg, placeholder: 'Body weight', height: 36, keyboard: const TextInputType.numberWithOptions(decimal: true));
  final acts = Row(mainAxisSize: MainAxisSize.min, children: [
    AppIconButton(AppIcons.chevronUp, tooltip: 'Move up', ghost: true, small: true, onPressed: i == 0 ? null : () => move(-1)),
    AppIconButton(AppIcons.chevronDown, tooltip: 'Move down', ghost: true, small: true, onPressed: i == d.rows.length - 1 ? null : () => move(1)),
    AppIconButton(AppIcons.close, tooltip: 'Remove', ghost: true, small: true, onPressed: () {
      d.rows.removeAt(i).dispose();
      d.touch();
    }),
  ]);
  Widget label(String t) => Text(t, style: AppText.s(11, W.w6, color: AppColors.muted));
  return Container(
    key: ObjectKey(r),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: AppRadius.all(AppRadius.item)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
      Row(spacing: 10, children: [
        numTag(('${i + 1}', true), ci: true),
        SizedBox(width: 40, height: 40, child: ExCover(x, radius: 8, iconSize: 16, inset: 3, badge: false, mini: true)),
        Expanded(child: Text(exName(r.e), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w7))),
        acts,
      ]),
      Row(spacing: 10, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [label('Reps or time'), reps])),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [label('Weight (kg, optional)'), kg])),
      ]),
    ]),
  );
}
