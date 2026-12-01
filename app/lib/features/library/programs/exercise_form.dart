import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/rest_picker.dart';
import '../../trainer/client_profile/cp_plans_model.dart' show circuitLine, circuitOf, inCircuit, loadText;
import 'builder_model.dart' show isCardio, restShort;
import '../../trainer/client_profile/cp_plans_edit.dart' show parseKg;
import '../../trainer/me/me_common.dart' show meField;
import '../lib_common.dart';
import 'set_rests.dart';

/// The errors the exercise form shows under Reps and the BPM range (set by [checkExerciseForm] on Update / Done).
class ExerciseFormErrors extends ChangeNotifier {
  String? reps, bpm;
  void set({String? reps, String? bpm}) {
    this.reps = reps;
    this.bpm = bpm;
    notifyListeners();
  }
}

/// One exercise's numbers, the same form wherever a coach sets them (Probid 1 Dec: "Edit exercise" in the client
/// profile has the same details as the program builder's "Edit sets and rest"): a live line on top, Sets and RPE
/// steppers, Reps, rest on wheels (after each set, after a warm-up, after a drop set, one set's own rest), the rest
/// lock, Tempo, Load, the heart-rate range for cardio and a note for the client.
/// It writes into [e] as you type (the caller keeps it a draft) and calls [onChanged].
class ExerciseSetsForm extends StatefulWidget {
  const ExerciseSetsForm({super.key, required this.e, required this.errors, this.who = 'the client', this.onChanged});
  final Map e;
  final ExerciseFormErrors errors;

  /// "the client" in the program builder, the first name in a client's plan.
  final String who;
  final VoidCallback? onChanged;
  @override
  State<ExerciseSetsForm> createState() => _ExerciseSetsFormState();
}

class _ExerciseSetsFormState extends State<ExerciseSetsForm> {
  Map get e => widget.e;
  late final reps = TextEditingController(text: '${e['reps'] ?? ''}');
  late final tempo = TextEditingController(text: '${e['tempo'] ?? ''}');
  late final load = TextEditingController(text: '${e['target_weight_kg'] ?? ''}'.isEmpty ? '' : loadText(e));
  late final note = TextEditingController(text: '${e['note'] ?? ''}');
  late final bpmLo = TextEditingController(text: '${e['bpm_min'] ?? ''}');
  late final bpmHi = TextEditingController(text: '${e['bpm_max'] ?? ''}');

  int get sets => (e['sets'] as num?)?.toInt() ?? 3;
  int get rest => (e['rest_seconds'] as num?)?.toInt() ?? 90;
  int get rpe => (e['rpe'] as num?)?.toInt() ?? 0;

  @override
  void initState() {
    super.initState();
    e['sets'] ??= 3;
    e['rest_seconds'] ??= 90;
  }

  @override
  void dispose() {
    for (final c in [reps, tempo, load, note, bpmLo, bpmHi]) {
      c.dispose();
    }
    super.dispose();
  }

  void _put(VoidCallback f) {
    setState(f);
    widget.onChanged?.call();
  }

  String get _line =>
      '$sets × ${reps.text.trim().isEmpty ? '–' : reps.text.trim()}${rpe > 0 ? ' · RPE $rpe' : ''}'
      '${tempo.text.trim().isEmpty ? '' : ' · Tempo ${tempo.text.trim()}'}'
      '${inCircuit(e) ? '' : ' · ${rest == 0 ? 'No rest' : 'Rest ${restShort(rest)}'}'}';

  @override
  Widget build(BuildContext context) {
    final phone = context.isPhone;
    final cardio = isCardio(e);
    Widget pair(Widget a, Widget b) => phone
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [a, b])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: a),
              Expanded(child: b),
            ],
          );
    final restWu = (e['rest_warmup_seconds'] as num?)?.toInt(), restDrop = (e['rest_drop_seconds'] as num?)?.toInt();
    final locked = e['rest_locked'] == true;
    // a circuit's exercise: its rounds and rests come from the circuit (Edit circuit), only reps, load, tempo,
    // RPE and the note are its own (tracker P)
    final ci = inCircuit(e);
    final c = circuitOf(e);
    return ListenableBuilder(
      listenable: widget.errors,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Text(_line, style: AppText.s(13, W.w6, color: AppColors.muted)),
          if (ci)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.ciRow,
                borderRadius: AppRadius.all(AppRadius.item),
                border: Border.all(color: AppColors.ciTagBg),
              ),
              child: Text(
                'In the circuit ${c['name'] ?? 'Circuit'}: ${circuitLine(c)}. Change rounds and rest with Edit circuit.',
                style: AppText.s(12.5, W.w6, color: AppColors.ciText),
              ),
            ),
          if (ci)
            pair(
              meField(
                'Reps',
                AppTextField(
                  controller: reps,
                  placeholder: '12 or 45 s',
                  onChanged: (v) {
                    widget.errors.set(bpm: widget.errors.bpm);
                    _put(() => e['reps'] = v.trim());
                  },
                ),
                hint: 'e.g. 12, 45 s',
                error: widget.errors.reps,
              ),
              meField('RPE (0 = not set)', LibStepper(value: rpe, unit: '', min: 0, max: 10, onChanged: (v) => _put(() => e['rpe'] = v == 0 ? null : v))),
            ),
          if (!ci) ...[
            pair(
              meField('Sets', LibStepper(value: sets, unit: '', min: 1, max: 12, onChanged: (v) => _put(() => e['sets'] = v))),
              meField(
                'Reps',
                AppTextField(
                  controller: reps,
                  placeholder: '8–10',
                  onChanged: (v) {
                    widget.errors.set(bpm: widget.errors.bpm);
                    _put(() => e['reps'] = v.trim());
                  },
                ),
                hint: 'e.g. 8–10, AMRAP, 45 s',
                error: widget.errors.reps,
              ),
            ),
            pair(
              // rest on minute / second wheels (Probid 17 Nov)
              meField(
                'Rest after each set',
                RestField(value: rest, maxMinutes: 5, onChanged: (v) => _put(() => e['rest_seconds'] = (v ?? rest).clamp(0, 300))),
              ),
              meField('RPE (0 = not set)', LibStepper(value: rpe, unit: '', min: 0, max: 10, onChanged: (v) => _put(() => e['rpe'] = v == 0 ? null : v))),
            ),
            pair(
              meField(
                'Rest after a warm-up set',
                RestField(
                  title: 'Rest after a warm-up set',
                  value: restWu,
                  sameAs: rest,
                  onChanged: (v) => _put(() => e['rest_warmup_seconds'] = v?.clamp(0, 300)),
                ),
              ),
              meField(
                'Rest after a drop set',
                RestField(
                  title: 'Rest after a drop set',
                  value: restDrop,
                  sameAs: rest,
                  onChanged: (v) => _put(() => e['rest_drop_seconds'] = v?.clamp(0, 300)),
                ),
              ),
            ),
            // one set's own rest and an extra timer after it (M75)
            SetRestsEditor(sets: sets, value: e['set_rests'], workRest: rest, onChanged: (v) => _put(() => e['set_rests'] = v)),
            Row(
              spacing: 10,
              children: [
                AppToggle(value: locked, onChanged: (v) => _put(() => e['rest_locked'] = v)),
                Expanded(
                  child: Text(
                    locked ? 'Rest is locked: ${widget.who} cannot change it' : '${_cap(widget.who)} can change the rest in the workout',
                    style: AppText.s(13, W.w6, color: AppColors.text2),
                  ),
                ),
              ],
            ),
          ],
          pair(
            meField(
              'Tempo (optional)',
              AppTextField(controller: tempo, placeholder: '3-1-1', onChanged: (v) => _put(() => e['tempo'] = v.trim())),
              hint: 'e.g. 3-1-1',
            ),
            meField(
              'Load (optional)',
              AppTextField(controller: load, placeholder: 'e.g. 40 kg', onChanged: (v) => _put(() => e['target_weight_kg'] = parseKg(v))),
              hint: 'Empty = body weight, or ${widget.who} picks',
            ),
          ),
          if (cardio)
            meField(
              'Target heart rate (BPM)',
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: bpmLo,
                      placeholder: 'Min, e.g. 120',
                      keyboard: TextInputType.number,
                      onChanged: (v) {
                        widget.errors.set(reps: widget.errors.reps);
                        _put(() => e['bpm_min'] = int.tryParse(v.trim()));
                      },
                    ),
                  ),
                  Text('to', style: AppText.s(13, W.w6, color: AppColors.muted)),
                  Expanded(
                    child: AppTextField(
                      controller: bpmHi,
                      placeholder: 'Max, e.g. 140',
                      keyboard: TextInputType.number,
                      onChanged: (v) {
                        widget.errors.set(reps: widget.errors.reps);
                        _put(() => e['bpm_max'] = int.tryParse(v.trim()));
                      },
                    ),
                  ),
                ],
              ),
              hint: '${_cap(widget.who)} sees this range and logs the BPM reached.',
              error: widget.errors.bpm,
            ),
          meField(
            'Note for ${widget.who} (optional)',
            AppTextField(controller: note, placeholder: 'e.g. 30° incline only', maxLines: 3, minLines: 2, onChanged: (v) => _put(() => e['note'] = v)),
          ),
        ],
      ),
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Update / Done: shows the errors and returns false when Reps is empty or the BPM range is wrong; otherwise tidies
/// [e] for the API (a warm-up / drop rest equal to the set rest is "same", one set's rests in the API shape, the
/// note trimmed) and returns true.
bool checkExerciseForm(Map e, ExerciseFormErrors errors) {
  String? reps, bpm;
  if ('${e['reps'] ?? ''}'.trim().isEmpty) reps = 'Enter reps, e.g. 8–10, AMRAP, 45 s.';
  if (isCardio(e)) {
    final lo = e['bpm_min'] as int?, hi = e['bpm_max'] as int?;
    if ((lo != null && (lo < 30 || lo > 250)) || (hi != null && (hi < 30 || hi > 250))) {
      bpm = 'BPM must be 30 to 250.';
    } else if (lo != null && hi != null && hi < lo) {
      bpm = 'Max must not be below min.';
    }
  }
  errors.set(reps: reps, bpm: bpm);
  if (reps != null || bpm != null) return false;
  final sets = (e['sets'] as num?)?.toInt() ?? 1, rest = (e['rest_seconds'] as num?)?.toInt() ?? 90;
  if (e['rest_warmup_seconds'] == rest) e['rest_warmup_seconds'] = null;
  if (e['rest_drop_seconds'] == rest) e['rest_drop_seconds'] = null;
  final sr = SetRest.toApi(e['set_rests'], sets);
  if (jsonEncode(sr) != jsonEncode(e['set_rests'])) e['set_rests'] = sr;
  if (e['note'] is String && e['note'] != (e['note'] as String).trim()) e['note'] = (e['note'] as String).trim();
  if (!isCardio(e)) {
    e.remove('bpm_min');
    e.remove('bpm_max');
  }
  return true;
}
