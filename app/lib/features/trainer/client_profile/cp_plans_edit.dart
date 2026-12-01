import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/badge.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/select.dart';
import '../../../core/widgets/tooltip.dart';
import 'cp_common.dart';
import 'cp_plans_model.dart';
import 'cp_plans_parts.dart';
import '../../library/exercises/ex_common.dart' show ExCover, exEquipLabel;
import '../../library/programs/builder_sheets.dart' show setAlternatives, showAlternativesModal, showImportExercisesModal;
import '../../library/programs/circuit_drawer.dart';
import '../../library/programs/exercise_form.dart';
import '../../library/programs/set_rests.dart';

/// Workout plan editor for one client (`pe.workout`): `Edit X for Y` (saves Y's own copy through
/// `custom-structure`) or `New plan for Y: copy of X` (`new-from` + name, start, `Also save to the library`).
/// Left: the 7 days of the current week (blue dot = changed). Right: day name, Workout / Rest, the day's exercises
/// with their numbers and note (drag to reorder; Swap · Edit (a drawer, Previous / Next) · Remove),
/// `Add exercise` · `Add superset`, the coach note for the day.
/// Week pills (W1…, "Now" on the client's current week, Probid 1 Dec tracker Q1): any week can be shown and changed.
/// A changed day is copied to the same weekday of every later week of the plan when "Carry to later weeks" is on,
/// up to the next week where that day was changed too.
class WorkoutEditor extends StatefulWidget {
  const WorkoutEditor({super.key, required this.d, required this.dup, required this.onClose, this.startDay});
  final PlansData d;
  final bool dup;
  final int? startDay;
  final VoidCallback onClose;
  @override
  State<WorkoutEditor> createState() => _WorkoutEditorState();
}

class _WorkoutEditorState extends State<WorkoutEditor> {
  PlansData get d => widget.d;
  Map get a => d.workout!;
  late final Map tree = jsonDecode(jsonEncode(d.wTree ?? const {})) as Map;
  late final int nowWeek = planWeek(a);
  late int week = nowWeek;
  bool carry = true;
  late int sel = widget.startDay ?? DateTime.now().weekday - 1;
  /// Changed days as `week * 10 + weekday`.
  final touched = <int>{};
  int _key(int wd) => week * 10 + wd;
  int get _weeks => [((a['weeks'] as num?) ?? 0).toInt(), for (final w in weeksOf(tree)) (w['number'] as num).toInt()].reduce((x, y) => x > y ? x : y);
  late final name = TextEditingController(text: '${a['program_name']} · ${d.c.first} v2');
  late String when = d.workoutNext == null ? 'after_current' : 'now';
  bool lib = false, busy = false;
  int _gen = 0; // bumps field keys after swap / reorder

  /// Bumped on every change so the exercise edit drawer (its own route) redraws too.
  final _rev = ValueNotifier(0);

  String get first => d.c.first;

  @override
  void dispose() {
    name.dispose();
    _rev.dispose();
    super.dispose();
  }

  Map get _week {
    final w = weekOf(tree, week);
    if (w != null) return w;
    final nw = {'number': week, 'days': []};
    (tree['program_weeks'] ??= []).add(nw);
    return nw;
  }

  Map _day(int wd) {
    final w = _week;
    final dd = dayOf(w, wd);
    if (dd != null) return dd;
    final nd = {'weekday': wd, 'name': '', 'is_rest': true, 'rest_note': '', 'exercises': []};
    (w['days'] as List).add(nd);
    return nd;
  }

  List get _ex => (_day(sel)['exercises'] ??= []) as List;

  void _change(VoidCallback f) {
    setState(() {
      f();
      touched.add(_key(sel));
    });
    _rev.value++;
  }

  // ─────────────────────────────── save

  Map<String, dynamic> _payload({required bool keepIds}) {
    final weeks = [for (final w in weeksOf(tree)) jsonDecode(jsonEncode(w)) as Map]..sort((x, y) => (x['number'] as num).compareTo(y['number'] as num));
    if (carry) {
      for (final k in touched.toList()..sort()) {
        final wk = k ~/ 10, wd = k % 10;
        final from = dayOf(weekOf(tree, wk), wd);
        if (from == null) continue;
        for (final w in weeks) {
          final n = (w['number'] as num).toInt();
          if (n <= wk) continue;
          if (touched.contains(n * 10 + wd)) break; // changed there too: that one wins from here on
          final days = (w['days'] as List);
          final old = days.cast<Map>().where((x) => x['weekday'] == wd).firstOrNull;
          final copy = jsonDecode(jsonEncode(from)) as Map;
          copy['id'] = old?['id'];
          final oldEx = exercisesOf(old);
          final ex = (copy['exercises'] as List? ?? []).cast<Map>();
          for (var i = 0; i < ex.length; i++) {
            ex[i]['id'] = i < oldEx.length ? oldEx[i]['id'] : null;
          }
          if (old != null) days.remove(old);
          days.add(copy);
        }
      }
    }
    Map clean(Map m) => {for (final e in m.entries) if (keepIds || e.key != 'id') e.key: e.value};
    return {
      'weeks': [
        for (final w in weeks)
          {
            ...clean({'id': w['id'], 'number': w['number']}),
            'days': [
              for (final dd in (w['days'] as List).cast<Map>())
                {
                  ...clean({'id': dd['id']}),
                  'weekday': dd['weekday'],
                  'name': '${dd['name'] ?? ''}',
                  'is_rest': dd['is_rest'] == true || exercisesOf(dd).isEmpty,
                  'rest_note': '${dd['rest_note'] ?? ''}',
                  'exercises': [
                    for (final e in exercisesOf(dd))
                      {
                        ...clean({'id': e['id']}),
                        'exercise': e['exercise'],
                        'superset_group': '${e['superset_group'] ?? ''}',
                        'circuit': e['circuit'] ?? <String, dynamic>{},
                        'sets': e['sets'],
                        'reps': '${e['reps']}',
                        'rpe': e['rpe'],
                        'rest_seconds': e['rest_seconds'] ?? 0,
                        'rest_warmup_seconds': e['rest_warmup_seconds'],
                        'rest_drop_seconds': e['rest_drop_seconds'],
                        'rest_locked': e['rest_locked'] == true,
                        'set_rests': SetRest.toApi(e['set_rests'], (e['sets'] as num?)?.toInt() ?? 0),
                        'alternatives': [for (final a in (e['alternatives'] as List? ?? const [])) '$a'],
                        'tempo': '${e['tempo'] ?? ''}',
                        'target_weight_kg': e['target_weight_kg'],
                        'bpm_min': e['bpm_min'],
                        'bpm_max': e['bpm_max'],
                        'note': '${e['note'] ?? ''}',
                        'override': e['override'] ?? {},
                      },
                  ],
                },
            ],
          },
      ],
    };
  }

  String? _check() {
    for (final e in [for (final w in weeksOf(tree)) for (final dd in (w['days'] as List? ?? const [])) ...exercisesOf(dd as Map)]) {
      if ('${e['reps']}'.trim().isEmpty) return 'Enter reps for ${exName(e)}, e.g. 8–10.';
      final s = (e['sets'] as num?) ?? 0;
      if (s < 1 || s > 12) return 'Sets for ${exName(e)} must be 1 to 12.';
      if (((e['rest_seconds'] as num?) ?? 0) > 300) return 'Rest for ${exName(e)} can be up to 5 min.';
      if (((e['rest_warmup_seconds'] as num?) ?? 0) > 300 || ((e['rest_drop_seconds'] as num?) ?? 0) > 300) return 'Rest for ${exName(e)} can be up to 5 min.';
      final r = e['rpe'] as num?;
      if (r != null && (r < 1 || r > 10)) return 'RPE for ${exName(e)} must be 1 to 10.';
      final lo = e['bpm_min'] as num?, hi = e['bpm_max'] as num?;
      if ((lo != null && (lo < 30 || lo > 250)) || (hi != null && (hi < 30 || hi > 250))) return 'BPM for ${exName(e)} must be 30 to 250.';
      if (lo != null && hi != null && hi < lo) return 'Max BPM for ${exName(e)} must not be below min.';
    }
    return null;
  }

  Future<void> _save() async {
    final err = _check();
    if (err != null) return showToast(context, 'Check the plan', sub: err, kind: ToastKind.info);
    if (widget.dup && name.text.trim().length < 2) return showToast(context, 'Enter a plan name', kind: ToastKind.info);
    setState(() => busy = true);
    final base = 'clients/${d.c.id}/programs/';
    try {
      if (widget.dup) {
        final n = await Services.api.post<Map>('$base${a['id']}/new-from/', {'name': name.text.trim(), 'save_to_library': lib, 'when': when});
        if (touched.isNotEmpty) await Services.api.put('$base${n['id']}/custom-structure/', _payload(keepIds: false));
        if (!mounted) return;
        showToast(context, 'New plan assigned', sub: '${name.text.trim()} · ${when == 'now' ? 'from today' : 'after the current plan'}', kind: ToastKind.ok);
      } else {
        if (touched.isEmpty) return widget.onClose();
        await Services.api.put('$base${a['id']}/custom-structure/', _payload(keepIds: a['custom'] == true));
        if (!mounted) return;
        showToast(context, 'Saved for $first', sub: '${touched.length} day${touched.length == 1 ? '' : 's'} changed · the master stays the same', kind: ToastKind.ok);
      }
      widget.onClose();
      d.reload();
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => busy = false);
        showToast(context, 'Could not save the plan', sub: e.message, kind: ToastKind.info);
      }
    }
  }

  Future<void> _cancel() async {
    if (touched.isNotEmpty) {
      final ok = await confirmAction(context, title: 'Leave without saving?', body: 'Your changes for $first are lost.', confirm: 'Leave', danger: true);
      if (!ok) return;
    }
    widget.onClose();
  }

  Future<void> _reset() async {
    final ok = await confirmAction(context,
        title: 'Reset to master?',
        body: 'Every change made for $first goes away. $first gets the master program "${a['master_name']}" again. Logged workouts stay.',
        confirm: 'Reset to master',
        danger: true,
        icon: AppIcons.reset);
    if (!ok || !mounted) return;
    try {
      await Services.api.post('clients/${d.c.id}/programs/${a['id']}/reset-to-master/', const {});
      if (!mounted) return;
      showToast(context, '$first follows the master again', sub: '${a['master_name']}', kind: ToastKind.ok);
      widget.onClose();
      d.reload();
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not reset the plan', sub: e.message, kind: ToastKind.info);
    }
  }

  // ─────────────────────────────── edits

  /// [keepRest]: exercises for a rest day (Probid 1 Dec); the day stays a rest day and counts as a workout.
  Future<void> _pick({int? swap, bool superset = false, bool keepRest = false}) async {
    final day = _day(sel);
    final have = {for (final e in exercisesOf(day)) '${e['exercise']}'};
    final picked = await showExercisePicker(context,
        title: swap != null ? 'Swap ${exName(_ex[swap] as Map)}' : (superset ? 'Add a superset' : 'Add exercises'),
        sub: '${weekdayFull[sel]} · ${'${day['name'] ?? ''}'.isEmpty ? 'Workout' : day['name']} · only for $first',
        single: swap != null,
        need: superset ? 2 : 1,
        have: have);
    if (picked == null || picked.isEmpty) return;
    final prev = jsonEncode(_ex);
    _change(() {
      Map make(Map x, {Map? like}) => {
            'exercise': x['id'],
            'exercise_detail': x,
            'superset_group': like?['superset_group'] ?? '',
            'sets': like?['sets'] ?? x['default_sets'] ?? 3,
            'reps': like?['reps'] ?? x['default_reps'] ?? '10',
            'rpe': like?['rpe'] ?? x['default_rpe'],
            'rest_seconds': like?['rest_seconds'] ?? x['default_rest_seconds'] ?? 90,
            'tempo': like?['tempo'] ?? x['default_tempo'] ?? '',
            'target_weight_kg': like?['target_weight_kg'],
            'note': '',
            'override': {},
            'circuit': like?['circuit'] ?? <String, dynamic>{},
          };
      if (swap != null) {
        final old = _ex[swap] as Map;
        _ex[swap] = {...make(picked.first, like: old), 'id': old['id']};
      } else {
        String g = '';
        if (superset) {
          final used = {for (final e in _ex) '${(e as Map)['superset_group'] ?? ''}'};
          g = ['A', 'B', 'C', 'D', 'E'].firstWhere((x) => !used.contains(x), orElse: () => 'F');
        }
        for (final x in picked) {
          _ex.add({...make(x), 'superset_group': g, if (superset) 'rest_seconds': 60});
        }
        final day = _day(sel);
        if (!keepRest) day['is_rest'] = false;
      }
      _gen++;
    });
    if (!mounted) return;
    final what = swap != null ? 'Swapped for $first' : (superset ? 'Superset added' : '${picked.length} exercise${picked.length == 1 ? '' : 's'} added');
    showToast(context, what, sub: '${weekdayFull[sel]} · only for $first', kind: ToastKind.ok, action: 'Undo', onAction: () {
      if (!mounted) return;
      setState(() {
        _day(sel)['exercises'] = jsonDecode(prev);
        _gen++;
      });
    });
  }

  void _remove(int i) {
    final e = _ex[i] as Map;
    final prev = jsonEncode(_ex);
    _change(() {
      _ex.removeAt(i);
      tidyCircuits(_ex);
      _gen++;
    });
    showToast(context, 'Removed for $first', sub: exName(e), kind: ToastKind.ok, action: 'Undo', onAction: () {
      if (!mounted) return;
      setState(() {
        _day(sel)['exercises'] = jsonDecode(prev);
        _gen++;
      });
    });
  }

  // ─────────────────────────────── circuits (tracker P)

  /// Add / Edit circuit for this client: the circuit drawer; Edit puts the new rows in the old block's place.
  Future<void> _circuit({String? key, bool keepRest = false}) async {
    final day = _day(sel);
    final members = [for (final e in _ex) if (key != null && circuitKey(e as Map) == key) e];
    final rows = await showCircuitDrawer(context,
        sub: '${weekdayFull[sel]} · ${'${day['name'] ?? ''}'.isEmpty ? 'Workout' : day['name']} · only for $first',
        circuitKey: key ?? newCircuitKey(_ex),
        circuit: members.isEmpty ? null : circuitOf(members.first),
        members: members,
        have: {for (final e in _ex) if (key == null || circuitKey(e as Map) != key) '${(e as Map)['exercise']}'},
        who: first);
    if (rows == null || rows.isEmpty || !mounted) return;
    final at = members.isEmpty ? _ex.length : _ex.indexOf(members.first);
    _change(() {
      if (key != null) _ex.removeWhere((e) => circuitKey(e as Map) == key);
      _ex.insertAll(at.clamp(0, _ex.length), rows);
      if (!keepRest) _day(sel)['is_rest'] = false;
      _gen++;
    });
    showToast(context, '${circuitOf(rows.first)['name']} ${key == null ? 'added' : 'updated'}', sub: '${weekdayFull[sel]} · only for $first', kind: ToastKind.ok);
  }

  void _circuitMenu(BuildContext anchor, String key) {
    final members = [for (final e in _ex) if (circuitKey(e as Map) == key) e];
    if (members.isEmpty) return;
    final c = circuitOf(members.first);
    showAppMenu(anchor, width: 250, [
      MenuEntry.header('${c['name'] ?? 'Circuit'}'),
      MenuEntry('Edit circuit', icon: AppIcons.edit, sub: 'Name, rounds, rest and exercises', onTap: () => _circuit(key: key, keepRest: true)),
      MenuEntry('Ungroup', icon: AppIcons.link, sub: 'Keep the exercises as normal rows', onTap: () => _change(() {
            for (final e in members) {
              e['circuit'] = <String, dynamic>{};
              e['rest_seconds'] = (c['rest_rounds'] as num?)?.toInt() ?? 90;
            }
            _gen++;
          })),
      const MenuEntry.separator(),
      MenuEntry('Delete circuit', icon: AppIcons.trash, danger: true, onTap: () => _change(() {
            _ex.removeWhere((e) => circuitKey(e as Map) == key);
            _gen++;
          })),
    ]);
  }

  /// Import from a plan (Probid 1 Dec, tracker Q2): exercises from this client's plans or the library.
  Future<void> _import() async {
    final rows = await showImportExercisesModal(context, clientId: d.c.id, sub: 'Into ${weekdayFull[sel]} of week $week · only for $first');
    if (rows == null || rows.isEmpty || !mounted) return;
    _change(() {
      _ex.addAll(rows);
      _gen++;
    });
    showToast(context, '${rows.length == 1 ? exName(rows.first) : '${rows.length} exercises'} imported', sub: '${weekdayFull[sel]} · only for $first', kind: ToastKind.ok);
  }

  // ─────────────────────────────── build

  @override
  Widget build(BuildContext context) {
    final phone = context.isPhone;
    final diffN = WorkoutDiff(tree, d.wMaster).daysChanged(week);
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
        Text(widget.dup ? 'New plan for $first: copy of ${a['program_name']}' : 'Edit ${a['program_name']} for $first', style: AppText.s(17, W.w7, ls: -.2)),
        _Info(widget.dup
            ? 'A new plan only for $first. ${pronounSub(d.c).capFirst} keeps the current plan until the copy starts. The master stays the same.'
            : 'Only $first’s copy changes. The master plan and other clients stay the same. Changed items get a blue dot.'),
      ]),
      Text(
        widget.dup
            ? 'Change what you need below, then pick when it starts.'
            : 'Week $week of $_weeks${week == nowWeek ? ' (this week)' : ''} · ${carry ? 'changes carry to the later weeks' : 'changes stay in the week you change'} · ${diffN + touched.length == 0 ? 'same as the master' : '${touched.isEmpty ? diffN : touched.length} day${(touched.isEmpty ? diffN : touched.length) == 1 ? '' : 's'} changed${touched.isEmpty ? ' from the master' : ''}'}',
        style: AppText.cap,
      ),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      PlanEditBar(
        onBack: _cancel,
        onCancel: _cancel,
        onReset: !widget.dup && a['custom'] == true ? _reset : null,
        save: widget.dup ? 'Assign copy' : 'Save for $first',
        busy: busy,
        onSave: _save,
      ),
      head,
      if (widget.dup) _dupBar(context),
      _weekBar(phone),
      phone
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [_days(true), _dayCard(context)])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [SizedBox(width: 230, child: _days(false)), Expanded(child: _dayCard(context))]),
    ]);
  }

  Widget _dupBar(BuildContext context) {
    final end = planEnd(a);
    final opts = [
      if (end != null) ('after_current', 'After current plan ends · ${DateFormat('EEE, d MMM').format(end.add(const Duration(days: 1)))}'),
      ('now', 'From today · replaces current'),
    ];
    Widget f(String l, Widget c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [Text(l, style: AppText.label), c]);
    final fields = [
      f('Plan name', AppTextField(controller: name, placeholder: 'Plan name')),
      f('Starts', AppSelect(opts.firstWhere((o) => o.$1 == when, orElse: () => opts.last).$2, entries: [for (final (k, l) in opts) MenuEntry(l, selected: k == when, onTap: () => setState(() => when = k))])),
      f('Length', Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(AppRadius.input), border: Border.all(color: AppColors.line2)),
        child: Text('${a['weeks']} weeks', style: AppText.s(14, W.w6, color: AppColors.muted)),
      )),
    ];
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        context.isPhone
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: fields)
            : Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [for (final x in fields) Expanded(child: x)]),
        Hover(
          onTap: () => setState(() => lib = !lib),
          builder: (_, _, _) => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: AppToggle(value: lib, onChanged: (v) => setState(() => lib = v))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Text('Also save to the library as a new master plan', style: AppText.s(13.5, W.w7)),
                Text('Other clients can then get it too.', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  /// Week pills W1…Wn ("Now" = the client's week today) and the "Carry to later weeks" switch (Probid 1 Dec).
  Widget _weekBar(bool phone) {
    final n = _weeks;
    final pills = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 6, children: [
        for (var w = 1; w <= n; w++)
          () {
            final on = w == week, now = w == nowWeek;
            final changed = touched.any((k) => k ~/ 10 == w);
            return AppTooltip(
              message: now ? 'Week $w · this week' : 'Show week $w',
              child: Hover(
                onTap: () => setState(() => week = w),
                builder: (_, h, _) => Container(
                  height: 30,
                  constraints: const BoxConstraints(minWidth: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: on ? AppColors.text : (h ? AppColors.pbPillHover : AppColors.sub), borderRadius: AppRadius.all(8)),
                  child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
                    Text(now ? 'W$w · Now' : 'W$w', style: AppText.s(12.5, W.w7, color: on ? Colors.white : AppColors.text2)),
                    if (changed) Container(width: 6, height: 6, decoration: BoxDecoration(color: on ? Colors.white : AppColors.accent, shape: BoxShape.circle)),
                  ]),
                ),
              ),
            );
          }(),
      ]),
    );
    final sw = Hover(
      onTap: () => setState(() => carry = !carry),
      builder: (_, _, _) => Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
        AppToggle(value: carry, onChanged: (v) => setState(() => carry = v)),
        Text('Carry to later weeks', style: AppText.s(13, W.w6)),
      ]),
    );
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: phone
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [pills, sw])
          : Row(spacing: 16, children: [Expanded(child: pills), sw]),
    );
  }

  /// `.cp-days`: one row per weekday (day chip, name, "6 exercises" / "Rest day", blue dot when changed).
  Widget _days(bool phone) {
    final diff = WorkoutDiff(tree, d.wMaster);
    Widget row(int i) {
      final dd = dayOf(weekOf(tree, week), i);
      final rest = isRest(dd);
      final on = i == sel;
      final changed = touched.contains(_key(i)) || diff.day(week, i);
      return Hover(
        onTap: () => setState(() => sel = i),
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: on ? AppColors.accentSoft : (h ? AppColors.hover : null), borderRadius: BorderRadius.circular(AppRadius.item)),
          child: Row(spacing: 10, children: [
            Container(
              width: 38,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? AppColors.accent : AppColors.accentSoft, borderRadius: BorderRadius.circular(8)),
              child: Text(weekdayShort[i], style: AppText.s(12, W.w8, color: on ? AppColors.white : AppColors.accentText)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                CutText(rest ? 'Rest' : '${dd?['name'] ?? ''}'.ifEmpty('Workout'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.rowTitle),
                Text(rest ? (exercisesOf(dd).isEmpty ? 'Rest day' : 'Rest · ${exercisesOf(dd).length} exercises') : '${exercisesOf(dd).length} exercises', style: AppText.rowSub),
              ]),
            ),
            if (changed) Container(width: 7, height: 7, decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)),
          ]),
        ),
      );
    }

    if (phone) {
      // Phone: the seven days fit in one strip (day over "5 ex" / "Rest"), no sideways scrolling.
      return AppCard(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: DayStrip(
          days: [
            for (var i = 0; i < 7; i++)
              () {
                final dd = dayOf(weekOf(tree, week), i);
                return (weekdayShort[i], isRest(dd) ? 'Rest' : '${dd?['name'] ?? ''}'.ifEmpty('Workout'), touched.contains(_key(i)) || diff.day(week, i), isRest(dd));
              }(),
          ],
          short: [
            for (var i = 0; i < 7; i++)
              () {
                final dd = dayOf(weekOf(tree, week), i);
                return isRest(dd) ? 'Rest' : '${exercisesOf(dd).length} ex';
              }(),
          ],
          selected: sel,
          onPick: (i) => setState(() => sel = i),
        ),
      );
    }
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < 7; i++) row(i)]),
      ),
    );
  }

  Widget _dayCard(BuildContext context) {
    final day = _day(sel);
    final ex = exercisesOf(day);
    final rest = day['is_rest'] == true; // a rest day may keep exercises, counted as a workout (Probid 1 Dec)
    final tags = tagsOf(ex);
    final diff = WorkoutDiff(tree, d.wMaster);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
            Row(mainAxisSize: context.isPhone ? MainAxisSize.max : MainAxisSize.min, spacing: 8, children: [
              // Phone: the name takes what is left beside the 140 px select (200 + 140 would overflow at 360).
              () {
                final cell = _Cell(
                  key: ValueKey('name$sel$_gen'),
                  value: '${day['name'] ?? ''}',
                  placeholder: rest ? 'Rest' : 'Day name',
                  onChanged: (v) => _change(() => day['name'] = v),
                );
                return context.isPhone ? Expanded(child: cell) : SizedBox(width: 200, child: cell);
              }(),
              SizedBox(
                width: 140,
                child: AppSelect(rest ? 'Rest' : 'Workout', entries: [
                  MenuEntry('Workout', selected: !rest, onTap: () => _change(() => day['is_rest'] = false)),
                  // the exercises stay (a rest-day workout); Remove them for an empty rest day
                  MenuEntry('Rest', selected: rest, onTap: () => _change(() {
                        day['is_rest'] = true;
                        _gen++;
                      })),
                ]),
              ),
            ]),
            Text(
                rest
                    ? (ex.isEmpty ? 'No exercises' : '${ex.length} ${ex.length == 1 ? 'exercise' : 'exercises'} · drag to reorder · tap one to edit it')
                    : '${ex.length} exercises · drag to reorder · tap one to edit it',
                style: AppText.cap),
          ]),
        ),
        if (rest)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
              Text(
                  ex.isEmpty
                      ? 'Rest day. $first sees only ${pronoun(d.c)} rest note.'
                      : 'Rest day with exercises. $first sees them like a workout; skipped = missed.',
                  style: AppText.s(13, W.w5, color: AppColors.muted)),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (ex.isEmpty) AppButton('Add exercise', icon: AppIcons.plus, size: BtnSize.sm, onPressed: () => _pick(keepRest: true)),
                AppButton('Make it a workout day', size: BtnSize.sm, onPressed: () => _change(() => day['is_rest'] = false)),
              ]),
            ]),
          ),
        if (!rest || ex.isNotEmpty) ...[
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: ex.length,
              onReorderItem: (o, n) => _change(() {
                final x = _ex.removeAt(o);
                _ex.insert(n, x);
                tidyCircuits(_ex); // a circuit's exercises stay together
                _gen++;
              }),
              itemBuilder: (ctx, i) => _exRow(i, ex[i], tags[i], diff.exercise(week, sel, i, ex[i]), key: ValueKey('r$i$_gen')),
            ),
          ),
          if (ex.isEmpty) const PdEmpty('No exercises yet. Add the first one.'),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              _AddBtn('Add exercise', () => _pick(keepRest: rest)),
              _AddBtn('Add superset', () => _pick(superset: true, keepRest: rest)),
              _AddBtn('Add circuit', () => _circuit(keepRest: rest)),
              _AddBtn('Import from a plan', _import),
            ]),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            Text(rest ? 'Rest day note' : 'Coach note for this day', style: AppText.label),
            _Cell(
              key: ValueKey('note$sel$_gen'),
              value: '${day['rest_note'] ?? ''}',
              placeholder: rest ? 'Walk 8,000 steps and stretch for 10 minutes' : 'Shown to $first above the workout',
              lines: 4,
              onChanged: (v) => _change(() => day['rest_note'] = v),
            ),
          ]),
        ),
      ]),
    );
  }

  /// One exercise of the day (`.cp-exl` row): drag handle, tag, name (ⓘ with the note) and what changed, its
  /// numbers in even columns (sets × reps, RPE, tempo, rest, load), and Swap / Edit / Remove.
  Widget _exRow(int i, Map e, (String, bool) tag, String? was, {required Key key}) => LayoutBuilder(
        key: key,
        // Narrow day card (phone, or tablet / small desktop next to the 230 day list): actions beside the name and
        // the numbers at their own width, wrapping when they must. Wide: even columns.
        builder: (context, k) => _exRowIn(i, e, tag, was, phone: context.isPhone || k.maxWidth < 640),
      );

  Widget _exRowIn(int i, Map e, (String, bool) tag, String? was, {required bool phone}) {
    final note = '${e['note'] ?? ''}'.trim();
    final alts = [for (final a in (e['alternatives_detail'] as List? ?? const [])) '${(a as Map)['name'] ?? ''}'];
    Widget stat(String l, String v, double w) => SizedBox(
          width: phone ? null : w,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
            Text(l, style: AppText.s(11, W.w6, color: AppColors.muted)),
            CutText(v.isEmpty ? '–' : v, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w7, color: v.isEmpty ? AppColors.muted : AppColors.text, tabular: true)),
          ]),
        );
    final ci = inCircuit(e);
    final stats = [
      stat(ci ? 'Rounds × reps' : 'Sets × reps', '${e['sets'] ?? '–'} × ${'${e['reps'] ?? ''}'.ifEmpty('–')}', 112),
      stat('RPE', '${e['rpe'] ?? ''}', 44),
      stat('Tempo', '${e['tempo'] ?? ''}', 64),
      stat('Rest', ci ? '' : (SetRest.summary(e['set_rests'], (e['sets'] as num?)?.toInt() ?? 0).isEmpty ? restText(e['rest_seconds']) : 'Per set'), 76),
      stat('Load', loadText(e), 64),
    ];
    final acts = Row(mainAxisSize: MainAxisSize.min, spacing: 2, children: [
      AppIconButton(AppIcons.swap, tooltip: 'Swap exercise', ghost: true, small: true, onPressed: () => _pick(swap: i)),
      AppIconButton(AppIcons.replace, tooltip: alts.isEmpty ? 'Alternatives' : 'Alternatives (${alts.length})', ghost: true, small: true, onPressed: () => _alternatives(e)),
      AppIconButton(AppIcons.edit, tooltip: 'Edit', ghost: true, small: true, onPressed: () => _editExercise(i)),
      AppIconButton(AppIcons.trash, tooltip: 'Remove', ghost: true, small: true, onPressed: () => _remove(i)),
    ]);
    final name = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
      Row(spacing: 6, children: [
        Flexible(child: CutText(exName(e), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w7))),
        // The note for the client sits behind ⓘ (tooltip), so the row stays short.
        if (note.isNotEmpty)
          AppTooltip(
            message: note,
            child: const Padding(padding: EdgeInsets.symmetric(horizontal: 1), child: AppIcon(AppIcons.info, size: 14, color: AppColors.muted)),
          ),
        if (was != null) Container(width: 7, height: 7, decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)),
      ]),
      if (was != null) CutText(was, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.cap),
      if (e['edited'] == true && was == null) Text('Edited in the program', style: AppText.cap),
      if (alts.isNotEmpty) CutText('Or: ${alts.join(', ')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.cap),
    ]);
    // the first exercise of a circuit carries the circuit's band (⋯ Edit circuit, Ungroup, Delete) above it
    final ck = circuitKey(e);
    final head = ck.isNotEmpty && (i == 0 || circuitKey(_ex[i - 1] as Map) != ck)
        ? Container(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
            child: CircuitHead(circuitOf(e),
                count: _ex.where((o) => circuitKey(o as Map) == ck).length,
                trailing: Builder(
                    builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Circuit options', small: true, ghost: true, onPressed: () => _circuitMenu(b, ck)))),
          )
        : null;
    final row = Material(
      color: ci ? AppColors.ciRow : AppColors.card,
      child: Hover(
        onTap: () => _editExercise(i),
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
          decoration: BoxDecoration(color: h ? AppColors.outlineHover : null, border: const Border(bottom: BorderSide(color: AppColors.line))),
          foregroundDecoration: ci ? const BoxDecoration(border: Border(left: BorderSide(color: AppColors.ciBar, width: 3))) : null,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: ReorderableDragStartListener(
                index: i,
                child: const MouseRegion(cursor: SystemMouseCursors.grab, child: AppIcon(AppIcons.drag, size: 16, color: AppColors.chevron)),
              ),
            ),
            numTag(tag, ci: inCircuit(e)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
                if (phone) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: name), acts]) else name,
                // A Wrap, not a Row: at mid widths (side nav + 230 day list) the five columns need 396 px and
                // the name column can be narrower, so the last ones (Load, then Rest) drop to a second line.
                Wrap(spacing: phone ? 16 : 14, runSpacing: 6, children: stats),
              ]),
            ),
            if (!phone) acts,
          ]),
        ),
      ),
    );
    return head == null ? row : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, row]);
  }

  /// Edit drawer for one exercise of the day: sets, reps, RPE, tempo, rest, load, note. Previous / Next walk the
  /// day's exercises. Changes stay in a draft until Done (tracker F43); back, swipe down or a tap outside drops them.
  /// Alternatives for one exercise (Q5): up to 4 the client can do instead, from Skip in the workout.
  Future<void> _alternatives(Map e) async {
    final r = await showAlternativesModal(context, e);
    if (r == null || !mounted) return;
    _change(() => setAlternatives(e, r));
  }

  /// Edit drawer for one exercise of the day (Probid 1 Dec: new style, the same details as the program builder's
  /// form): the exercise with its picture, Swap and Alternatives, then [ExerciseSetsForm]. Previous / Next walk the
  /// day's exercises. Changes stay in a draft until Done (tracker F43); back, swipe down or a tap outside drops them.
  Future<void> _editExercise(int start) {
    final i = ValueNotifier(start);
    final drafts = ExerciseDrafts(_ex);
    final errors = <int, ExerciseFormErrors>{};
    final tick = ValueNotifier(0); // the alternatives changed on the draft
    void go(int by) => i.value = (i.value + by + _ex.length) % _ex.length;
    void done(BuildContext ctx) {
      for (final MapEntry(key: n, value: d) in drafts.copies.toList()) {
        if (n < _ex.length && !checkExerciseForm(d, errors.putIfAbsent(n, ExerciseFormErrors.new))) {
          i.value = n; // show the one that needs a fix
          return;
        }
      }
      if (drafts.apply()) _change(() {});
      Navigator.of(ctx).pop();
    }

    return showAppDrawer(
      context,
      title: 'Edit exercise',
      sub: '${weekdayFull[sel]} · only for $first',
      icon: AppIcons.dumbbell,
      headerAction: ValueListenableBuilder(
        valueListenable: i,
        builder: (_, n, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          AppIconButton(AppIcons.chevronLeft, tooltip: 'Previous', ghost: true, small: true, onPressed: _ex.length < 2 ? null : () => go(-1)),
          AppIconButton(AppIcons.chevronRight, tooltip: 'Next', ghost: true, small: true, onPressed: _ex.length < 2 ? null : () => go(1)),
        ]),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: Listenable.merge([i, _rev, tick]),
        builder: (ctx, _) {
          final n = i.value;
          if (n >= _ex.length) return const SizedBox();
          final e = drafts.of(n);
          final tag = tagsOf(exercisesOf(_day(sel)))[n];
          final alts = (e['alternatives'] as List?)?.length ?? 0;
          final x = (e['exercise_detail'] as Map?) ?? const {};
          final ss = '${e['superset_group'] ?? ''}';
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            const SizedBox(height: 2),
            // the exercise: picture, tag, name, equipment / superset, Swap and Alternatives
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(AppRadius.item)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                Row(spacing: 12, children: [
                  SizedBox(width: 52, height: 52, child: ExCover(x, iconSize: 22, badge: false, mini: true)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                      Row(spacing: 8, children: [
                        numTag(tag, ci: inCircuit(e)),
                        Flexible(child: CutText(exName(e), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w8))),
                      ]),
                      Text(
                        [
                          'Exercise ${n + 1} of ${_ex.length}',
                          if (exEquipLabel(x).isNotEmpty) exEquipLabel(x),
                          if (ss.isNotEmpty) 'superset $ss',
                        ].join(' · '),
                        style: AppText.cap,
                      ),
                    ]),
                  ),
                ]),
                Row(spacing: 8, children: [
                  AppButton('Swap', icon: AppIcons.swap, size: BtnSize.sm, onPressed: () => _pick(swap: n).then((_) => drafts.drop(n))),
                  AppButton(alts == 0 ? 'Alternatives' : 'Alternatives ($alts)', icon: AppIcons.replace, size: BtnSize.sm, onPressed: () => showAlternativesModal(context, e).then((r) {
                    if (r == null) return;
                    setAlternatives(e, r); // on the draft: kept with Done, dropped with a tap outside
                    tick.value++;
                  })),
                ]),
              ]),
            ),
            ExerciseSetsForm(
              key: ValueKey('ef$n$_gen'),
              e: e,
              who: first,
              errors: errors.putIfAbsent(n, ExerciseFormErrors.new),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
              const Padding(padding: EdgeInsets.only(top: 1), child: AppIcon(AppIcons.info, size: 15, color: AppColors.muted)),
              Expanded(child: Text('Only $first’s plan changes. The changes carry to the later weeks when you save.', style: AppText.cap)),
            ]),
            const SizedBox(height: 4),
          ]);
        },
      ),
      footer: (ctx) => [
        if (ctx.isPhone) ...[
          // one row for Previous / Next (a phone sheet stacks its footer), none when the day has one exercise
          if (_ex.length > 1)
            Row(spacing: 8, children: [
              Expanded(child: AppButton('Previous', icon: AppIcons.chevronLeft, expand: true, onPressed: () => go(-1))),
              Expanded(child: AppButton('Next', trailingIcon: AppIcons.chevronRight, expand: true, onPressed: () => go(1))),
            ]),
        ] else
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: i,
              builder: (_, n, _) => Text(n < _ex.length ? 'Exercise ${n + 1} of ${_ex.length} · only for $first' : '', style: AppText.cap),
            ),
          ),
        AppButton.primary('Done', icon: AppIcons.check, onPressed: () => done(ctx)),
      ],
    ).whenComplete(() => disposeLater([i, tick, ...errors.values]));
  }
}

/// "90 s", "2 min", "1 min 30 s", "90" → seconds.
int parseRest(String s) {
  final t = s.toLowerCase().replaceAll(' ', '');
  final m = RegExp(r'^(\d+)min(?:(\d+)s?)?$').firstMatch(t);
  if (m != null) return int.parse(m[1]!) * 60 + int.parse(m[2] ?? '0');
  return int.tryParse(t.replaceAll('s', '').replaceAll('sec', '')) ?? 0;
}

/// "50 kg" / "42.5" → "50" / "42.5"; anything else (Body, Band) → null.
String? parseKg(String s) {
  final m = RegExp(r'^(\d+(?:\.\d+)?)').firstMatch(s.trim());
  return m?[1];
}

/// `.cp-ci`: a small input box that keeps its own text and reports each change.
class _Cell extends StatefulWidget {
  const _Cell({super.key, required this.value, required this.onChanged, this.placeholder = '', this.lines = 1});
  final String value, placeholder;
  final ValueChanged<String> onChanged;

  /// More than 1: a text area that many lines tall (the day's coach note).
  final int lines;
  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  late final t = TextEditingController(text: widget.value);
  @override
  void dispose() {
    t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.lines > 1
      ? AppTextField(controller: t, placeholder: widget.placeholder, maxLines: widget.lines, minLines: widget.lines, fontSize: 13, onChanged: widget.onChanged)
      : AppTextField(controller: t, placeholder: widget.placeholder, height: 32, fontSize: 13, onChanged: widget.onChanged);
}

class _AddBtn extends StatelessWidget {
  const _AddBtn(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: h ? AppColors.accentSoft : null,
            borderRadius: AppRadius.all(AppRadius.input),
            border: Border.all(color: h ? AppColors.changedLine : AppColors.line2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            const AppIcon(AppIcons.plus, size: 14, color: AppColors.accentText),
            Text(label, style: AppText.s(12.5, W.w7, color: AppColors.accentText)),
          ]),
        ),
      );
}

class _Info extends StatelessWidget {
  const _Info(this.tip);
  final String tip;
  @override
  Widget build(BuildContext context) => AppTooltip(message: tip, child: const Padding(padding: EdgeInsets.all(3), child: AppIcon(AppIcons.info, size: 16, color: AppColors.muted)));
}

/// Exercise picker drawer (`cwk.pk`): search, muscle tabs, tick rows (or pick one to swap), `Add exercise(s)` /
/// `Add superset` / `Swap`. Exercises already on the day are greyed with `On this day`.
Future<List<Map>?> showExercisePicker(BuildContext context,
    {required String title, required String sub, required bool single, required int need, required Set<String> have, bool alt = false}) {
  final picked = ValueNotifier<List<Map>>([]);
  return showAppDrawer<List<Map>>(
    context,
    title: title,
    sub: sub,
    icon: AppIcons.dumbbell,
    fixedBody: true,
    builder: (ctx) => _ExercisePicker(picked: picked, single: single, need: need, have: have, alt: alt),
    footer: (ctx) => [
      ValueListenableBuilder(
        valueListenable: picked,
        builder: (_, p, _) {
          final t = Text(p.isEmpty ? (single ? 'Pick one' : 'Tick the exercises to add') : '${p.length} selected', style: AppText.cap);
          return ctx.isPhone ? t : Expanded(child: t);
        },
      ),
      if (!ctx.isPhone) AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop()),
      ValueListenableBuilder(
        valueListenable: picked,
        builder: (_, p, _) => AppButton.primary(
          alt ? 'Add' : single ? 'Swap' : (need == 2 ? 'Add superset' : (p.length > 1 ? 'Add ${p.length} exercises' : 'Add exercise')),
          icon: AppIcons.check,
          expand: ctx.isPhone,
          onPressed: p.length >= need ? () => Navigator.of(ctx).pop(p) : null,
        ),
      ),
    ],
  ).whenComplete(() => disposeLater([picked]));
}


/// The picker list: 50 exercises a page from the server, more while scrolling. Search asks the server once typing
/// stops (400 ms), not on every letter; the muscle tabs filter on the server too, with counts for the search (D-81).
class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker({required this.picked, required this.single, required this.need, required this.have, this.alt = false});
  final bool alt; // picking an alternative (Q5): other words, no "Swap"
  final ValueNotifier<List<Map>> picked;
  final bool single;
  final int need;
  final Set<String> have;

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  static const _pageSize = 50;
  static const groups = [('', 'All'), ('chest', 'Chest'), ('back', 'Back'), ('legs', 'Legs'), ('shoulders', 'Shoulders'), ('arms', 'Arms'), ('core', 'Core'), ('cardio', 'Cardio')];

  final search = TextEditingController();
  final scroll = ScrollController();
  Timer? _debounce;
  int _req = 0;
  String q = '', mus = '';
  List<Map> list = [];
  Map<String, int> counts = {};
  int total = 0;
  String? next;
  bool loading = true, more = false, failed = false;

  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 300) _more();
    });
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _query => {'search': q, 'page_size': _pageSize, if (mus.isNotEmpty) 'muscle': mus};

  Future<void> _load() async {
    final req = ++_req;
    setState(() => loading = true);
    try {
      final r = await Future.wait([
        Services.api.get<Map>('exercises/', query: _query),
        Services.api.get<Map>('exercises/facets/', query: {'search': q}),
      ]);
      if (req != _req || !mounted) return;
      setState(() {
        list = [for (final x in r[0]['results'] as List) x as Map];
        next = r[0]['next'] as String?;
        counts = {for (final m in (r[1]['muscle'] as List? ?? const [])) '${m['value']}': (m['count'] as num?)?.toInt() ?? 0};
        total = counts.values.fold(0, (a, b) => a + b);
        loading = failed = false;
      });
      if (scroll.hasClients) scroll.jumpTo(0);
    } on ApiError {
      if (req != _req || !mounted) return;
      setState(() {
        loading = false;
        failed = true;
      });
    }
  }

  Future<void> _more() async {
    final n = next;
    if (n == null || more || loading) return;
    final req = _req;
    setState(() => more = true);
    try {
      final r = await Services.api.get<Map>('exercises/', query: {..._query, 'page': Uri.parse(n).queryParameters['page']});
      if (req != _req || !mounted) return;
      setState(() {
        list = [...list, for (final x in r['results'] as List) x as Map];
        next = r['next'] as String?;
      });
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not load more', sub: e.message, kind: ToastKind.err);
    }
    if (mounted) setState(() => more = false);
  }

  void _search(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final t = v.trim();
      if (t == q) return;
      q = t;
      _load();
    });
  }

  void _muscle(String k) {
    if (k == mus) return;
    mus = k;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final picked = widget.picked, single = widget.single, need = widget.need, have = widget.have;
    return ValueListenableBuilder(
      valueListenable: picked,
      builder: (ctx, _, _) {
        final rows = list;
        Widget row(int i) {
      final x = rows[i];
      final on2 = have.contains('${x['id']}');
      final on = picked.value.any((p) => p['id'] == x['id']);
      return Hover(
        onTap: on2 ? null : () => picked.value = single ? [x] : (on ? picked.value.where((p) => p['id'] != x['id']).toList() : [...picked.value, x]),
        builder: (_, h, _) => Opacity(
          opacity: on2 ? .55 : 1,
          child: Padding(
            // `.pb-pkr`, tightened: 8px rows with a 1px line between them.
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(spacing: 12, children: [
              single ? AppRadio(selected: on) : AppCheckbox(value: on),
              // the exercise's picture (or the dumbbell tile), with ▶ and the length only when it has a video
              SizedBox(width: 52, height: 40, child: ExCover(x, radius: 8, iconSize: 16, inset: 3, mini: true)),
              Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              CutText('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w7, color: h && !on2 ? AppColors.accentText : AppColors.text)),
              CutText(['${x['primary_muscle'] ?? ''}'.ifEmpty('${x['muscle_group']}'), '${x['level'] ?? ''}'.capFirst].where((s) => s.isNotEmpty).join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.text2)),
            ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, spacing: 3, children: [
            if (on2) AppBadge(widget.alt ? 'Already in' : 'On this day', tone: Tone.info, plain: true),
            Text('${exEquipLabel(x)} · ${x['default_sets'] ?? 3} × ${x['default_reps'] ?? '10'}', style: AppText.cap),
              ]),
            ]),
          ),
        ),
      );
    }

        // `.pb-pk`: search, muscle tabs and the hint stay put (`.pb-pkh`); only the list scrolls (`.pb-pklist`).
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 14),
          AppSearchField(controller: search, placeholder: 'Search exercises', onChanged: _search),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 6, children: [
              for (final (k, l) in groups) FilterChipX(l, selected: mus == k, count: k.isEmpty ? total : counts[k] ?? 0, onTap: () => _muscle(k)),
            ]),
          ),
          if (single || need == 2) ...[
            const SizedBox(height: 6),
            Text(widget.alt ? 'Pick one. The client does it with the same sets, reps and rest.' : single ? 'Pick one exercise. Sets, reps and rest stay the same.' : 'Pick 2 exercises. They are done back to back.', style: AppText.cap),
          ],
          const SizedBox(height: 4),
          Expanded(
            child: failed
                ? const Align(alignment: Alignment.topCenter, child: EmptyState('Could not load the exercises'))
                : loading && rows.isEmpty
                    ? const CpLoading()
                    : rows.isEmpty
                        ? const Align(alignment: Alignment.topCenter, child: EmptyState('No exercises match'))
                        : ListView.separated(
                            controller: scroll,
                            padding: const EdgeInsets.only(top: 2, bottom: 12),
                            itemCount: rows.length + (next != null ? 1 : 0),
                            separatorBuilder: (_, _) => const Divider1(),
                            itemBuilder: (_, i) => i < rows.length ? row(i) : const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))),
                          ),
          ),
        ]);
      },
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
  String get capFirst => isEmpty ? this : this[0].toUpperCase() + substring(1);
}
