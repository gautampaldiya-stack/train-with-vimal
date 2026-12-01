import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../app/shell/page.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/leave/leave_guard.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/badge.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tooltip.dart';
import '../../trainer/client_profile/cp_plans_edit.dart' show showExercisePicker;
import '../../trainer/client_profile/cp_plans_model.dart' show circuitKey, circuitOf, inCircuit, newCircuitKey, tidyCircuits;
import '../../trainer/client_profile/cp_plans_parts.dart' show CircuitHead, showExerciseDrawer;
import '../lib_common.dart';
import 'builder_model.dart';
import 'builder_sheets.dart';
import 'circuit_drawer.dart';
import 'set_rests.dart';

/// Program builder (boards `ProgramBuilder` / `ProgramBuilderMobile`): weeks as pills, the week's days as a
/// 7-column grid (a list on narrow screens), and the open day's exercises with sets, reps, RPE, tempo and rest.
/// Every change shows at once and is saved in the background ([BuilderModel]); most have Undo on the toast.
/// People who may not change the program (D-39) see it read-only with a Duplicate button.
class ProgramBuilderScreen extends StatefulWidget {
  const ProgramBuilderScreen({super.key, required this.id, this.open});
  final String id;

  /// Opened from a Programs card menu: 'assign' (Assign to clients) or 'clients' (Assigned clients).
  final String? open;
  @override
  State<ProgramBuilderScreen> createState() => _ProgramBuilderScreenState();
}

class _ProgramBuilderScreenState extends State<ProgramBuilderScreen> {
  late final m = BuilderModel(widget.id);
  final _note = TextEditingController();
  Object? _noteFor;
  final _pills = ScrollController();

  @override
  void initState() {
    super.initState();
    LeaveGuard.register(this, _askLeave);
    m.addListener(_syncTab);
    m.load().then((_) {
      if (!mounted) return;
      if (widget.open == 'assign' && m.canAssign) _assign();
      if (widget.open == 'clients') _clients();
    });
  }

  @override
  void dispose() {
    LeaveGuard.unregister(this);
    m.dispose();
    // After this frame: the Programs page under it may not change while the tree is being torn down.
    Future.microtask(() => programsChanged.value++);
    _note.dispose();
    _pills.dispose();
    super.dispose();
  }

  bool get _phone => context.isPhone;
  bool get _edit => m.canEdit;

  // ─────────────────────────────── helpers

  Future<void> _run(Future<void> Function() f, {String fail = 'Could not do that'}) async {
    try {
      await f();
    } on ApiError catch (e) {
      if (mounted) showToast(context, fail, sub: e.message, kind: ToastKind.err);
    }
  }

  /// Applies [f] to the tree and shows a toast whose Undo puts the tree back.
  void _change(void Function() f, {String? toast, String? sub, bool undo = true}) {
    final snap = m.snapshot();
    final keepSel = m.sel;
    m.edit(f);
    if (toast != null && mounted) {
      showToast(context, toast, sub: sub, action: undo ? 'Undo' : null, onAction: undo ? () {
        m.sel = keepSel;
        m.restore(snap);
      } : null);
    }
  }

  List<Map> _dayList() => m.days;

  /// Days stay in a row from Monday: after a move or remove, weekday = position.
  void _setDays(List<Map> ds) {
    for (var i = 0; i < ds.length; i++) {
      ds[i]['weekday'] = i;
    }
    m.weekMap['days'] = ds;
  }

  List _exList(Map d) => (d['exercises'] as List?) ?? (d['exercises'] = []);

  /// Coach note: goes into the open day as you type and is saved with Save changes.
  void _syncNote() {
    final d = m.day;
    final key = d == null ? null : (m.week, m.sel, d['id'], d['rest_note']);
    if (key == _noteFor) return;
    _noteFor = key;
    if (_note.text != '${d?['rest_note'] ?? ''}') _note.text = '${d?['rest_note'] ?? ''}';
  }

  void _typed(String v) {
    final d = m.day;
    if (d == null) return;
    m.edit(() => d['rest_note'] = v);
  }

  // ─────────────────────────────── save / leave (D-43)

  bool _tabWarn = false;

  void _syncTab() {
    if (_tabWarn == m.unsaved) return;
    _tabWarn = m.unsaved;
    LeaveGuard.unsaved(m.unsaved);
  }

  Future<bool> _save({bool toast = true}) async {
    final ok = await m.save();
    if (!mounted) return ok;
    if (ok && toast) showToast(context, 'Changes saved', sub: m.clientCount > 0 ? '${plural(m.clientCount, 'client')} see the new plan' : m.name);
    if (!ok) showToast(context, 'Could not save your changes', sub: m.saveError?.message, kind: ToastKind.err);
    return ok;
  }

  Future<void> _discard() async {
    final ok = await confirmAction(context,
        title: 'Discard your changes?', body: 'The program goes back to how it was when you last saved it.', confirm: 'Discard', danger: true, icon: AppIcons.undo);
    if (!ok || !mounted) return;
    _run(() async {
      await m.discard();
      if (mounted) showToast(context, 'Changes discarded', sub: m.name);
    }, fail: 'Could not discard');
  }

  /// Asked by the router before the builder closes: Save / Don't save / Cancel.
  Future<bool> _askLeave(BuildContext context) async {
    if (!m.unsaved) return true;
    final r = await showAppModal<String>(
      context,
      title: 'Save your changes?',
      body: 'You changed ${m.name}. Clients following it only see the changes after you save.',
      icon: AppIcons.alert,
      actions: (ctx) => [
        AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop(), expand: ctx.isPhone),
        AppButton("Don't save", kind: BtnKind.danger, onPressed: () => Navigator.of(ctx).pop('drop'), expand: ctx.isPhone),
        AppButton.primary('Save', onPressed: () => Navigator.of(ctx).pop('save'), expand: ctx.isPhone),
      ],
    );
    if (r == 'drop') {
      m.unsaved = false;
      _syncTab();
      return true;
    }
    if (r == 'save') return _save(toast: true);
    return false;
  }

  // ─────────────────────────────── program actions

  Future<void> _rename() async {
    final v = await showNameModal(context,
        title: 'Rename program', sub: 'Clients see the new name in their app', label: 'Program name', initial: m.name, button: 'Save');
    if (v == null || v == m.name) return;
    _run(() async {
      await m.rename(v);
      if (mounted) showToast(context, 'Program renamed', sub: v);
    }, fail: 'Could not rename it');
  }

  Future<void> _duplicate() async {
    if (!await confirmDuplicate(context, 'this program', body: 'Same weeks and workouts, no clients. The original stays as it is.')) return;
    await _run(() async {
        await m.flushNow();
        final c = await Services.api.post<Map>('programs/${m.id}/duplicate/');
        if (!mounted) return;
        context.go('/programs/${c['id']}');
        showToast(context, 'Program duplicated', sub: 'Now editing ${c['name']}');
      }, fail: 'Could not duplicate it');
  }

  void _archive() {
    final arch = m.archived;
    _run(() async {
      await m.setArchived(!arch);
      if (!mounted) return;
      showToast(context, arch ? 'Program restored' : 'Program archived',
          sub: 'Assigned clients keep their plan', action: 'Undo', onAction: () => _run(() => m.setArchived(arch)));
    });
  }

  Future<void> _delete() async {
    int n = 0;
    try {
      n = ((await Services.api.get<Map>('programs/${m.id}/delete-preview/'))['clients'] as num?)?.toInt() ?? 0;
    } on ApiError catch (_) {}
    if (!mounted) return;
    final ok = await confirmAction(context,
        title: 'Delete this program?',
        body: '${m.name} will be removed for good${n > 0 ? ' and unassigned from ${plural(n, 'client')}' : ''}. Workouts they already logged stay safe.',
        confirm: 'Delete',
        danger: true,
        icon: AppIcons.trash);
    if (!ok || !mounted) return;
    final name = m.name, id = m.id;
    _run(() async {
      m.unsaved = false; // the program is going away: nothing to save
      _syncTab();
      await Services.api.delete('programs/$id/');
      if (!mounted) return;
      final router = GoRouter.of(context);
      router.go('/programs');
      showToast(context, 'Program deleted', sub: name, action: 'Undo', onAction: () async {
        try {
          await Services.api.post('programs/$id/restore/');
          router.go('/programs/$id');
        } on ApiError catch (_) {}
      });
    }, fail: 'Could not delete it');
  }

  void _programMenu(BuildContext anchor) => showAppMenu(anchor, width: 220, [
        if (_edit && m.unsaved) MenuEntry('Discard changes', icon: AppIcons.undo, onTap: _discard),
        if (_edit) MenuEntry('Rename', icon: AppIcons.edit, onTap: _rename),
        if (m.canCreate) MenuEntry('Duplicate program', icon: AppIcons.copy, onTap: _duplicate),
        if (_edit) MenuEntry(m.archived ? 'Restore' : 'Archive', icon: m.archived ? AppIcons.undo : AppIcons.archive, onTap: _archive),
        if (_edit) const MenuEntry.separator(),
        if (_edit) MenuEntry('Delete', icon: AppIcons.trash, danger: true, onTap: _delete),
      ]);

  Future<void> _assign() async {
    // Clients get the saved plan, so unsaved changes are saved first.
    if (m.unsaved && !await _save(toast: false)) return;
    if (!mounted) return;
    final before = Services.api.get<List>('programs/${m.id}/clients/').then((r) => [
          for (final x in r) '${((x as Map)['client'] as Map?)?['id'] ?? x['client']}',
        ]);
    final r = await showAssignModal(context, m);
    if (r == null || !mounted) return;
    await m.reload();
    if (!mounted) return;
    final n = m.clientCount;
    List<String>? prev;
    try {
      prev = await before;
    } on ApiError catch (_) {}
    if (!mounted) return;
    showToast(context, n > 0 ? 'Assigned to ${plural(n, 'client')}' : 'Program unassigned',
        sub: '${r.$1} added · ${r.$2} removed',
        action: prev == null ? null : 'Undo',
        onAction: prev == null
            ? null
            : () => _run(() async {
                  await Services.api.post('programs/${m.id}/assign/', {'clients': prev});
                  await m.reload();
                }));
  }

  Future<void> _clients() async {
    final change = await showClientsDrawer(context, m);
    if (change == true && mounted) _assign();
  }

  // ─────────────────────────────── week actions

  /// Week ⋯ menu (next to the week pills): copy, add an empty week, delete.
  void _weekMenu(BuildContext anchor) {
    final w = m.week, last = w == m.weeks.length;
    showAppMenu(anchor, width: 250, [
      MenuEntry.header('Week $w'),
      MenuEntry(last ? 'Copy to a new week' : 'Copy to week ${w + 1}',
          icon: AppIcons.copy, sub: last ? 'Adds week ${w + 1} with the same days' : 'Replaces the days of week ${w + 1}', onTap: _copyWeek),
      MenuEntry('Copy week to…', icon: AppIcons.copy, sub: 'Pick one or more weeks', onTap: _copyWeekTo),
      MenuEntry('Add empty week', icon: AppIcons.plus, sub: 'Week ${m.weeks.length + 1}, no days yet', onTap: _addWeek),
      if (m.weeks.length > 1) ...[
        const MenuEntry.separator(),
        MenuEntry('Delete week $w', icon: AppIcons.trash, danger: true, onTap: _deleteWeek),
      ],
    ]);
  }

  void _addWeek() {
    final snap = m.snapshot(), keep = m.week;
    final n = m.addWeek();
    showToast(context, 'Week $n added', sub: 'Add days to it, or copy a week into it', action: 'Undo', onAction: () {
      m.week = keep;
      m.restore(snap);
    });
  }

  Future<void> _deleteWeek() async {
    final w = m.week;
    final n = m.days.where((d) => d['is_rest'] != true).length;
    final ok = await confirmAction(context,
        title: 'Delete week $w?',
        body: '${n > 0 ? '${plural(n, 'workout day')} and their exercises go. ' : ''}The weeks after it move up. Workouts clients already logged stay safe.',
        confirm: 'Delete week',
        danger: true,
        icon: AppIcons.trash);
    if (!ok || !mounted) return;
    final snap = m.snapshot();
    m.deleteWeek();
    showToast(context, 'Week $w deleted', sub: '${plural(m.weeks.length, 'week')} left', action: 'Undo', onAction: () {
      m.week = w;
      m.restore(snap);
    });
  }

  void _copyWeek() {
    final last = m.week == m.weeks.length;
    final snap = m.snapshot();
    final n = m.days.length, w = m.week;
    m.copyWeek();
    showToast(context, last ? 'Week ${w + 1} added' : 'Week $w copied to week ${w + 1}',
        sub: '${plural(n, 'day')} · all exercises and notes', action: 'Undo', onAction: () => m.restore(snap));
  }

  /// "Copy week to…" (Probid 1 Dec): tick any weeks (and / or a new week); weeks that already have days are
  /// replaced only after a confirm.
  Future<void> _copyWeekTo() async {
    final w = m.week;
    final r = await showCopyWeekModal(context, from: w, weeks: [
      for (final x in m.weeks) ((x['number'] as num).toInt(), (x['days'] as List? ?? const []).where((d) => (d as Map)['is_rest'] != true).length, (x['days'] as List? ?? const []).length),
    ]);
    if (r == null || r.isEmpty || !mounted) return;
    final full = [for (final x in m.weeks) if (r.contains((x['number'] as num).toInt()) && (x['days'] as List? ?? const []).isNotEmpty) (x['number'] as num).toInt()];
    if (full.isNotEmpty) {
      final ok = await confirmAction(context,
          title: 'Replace ${full.length == 1 ? 'week ${full.first}' : '${full.length} weeks'}?',
          body: 'Week${full.length == 1 ? '' : 's'} ${full.join(', ')} already ${full.length == 1 ? 'has' : 'have'} days. They are replaced by the days of week $w. Workouts clients already logged stay safe.',
          confirm: 'Replace',
          danger: true,
          icon: AppIcons.copy);
      if (!ok || !mounted) return;
    }
    final snap = m.snapshot(), n = m.days.length;
    final before = m.weeks.length;
    m.copyWeekTo(r);
    final added = m.weeks.length - before;
    final names = [for (final x in r.toList()..sort()) if (x <= before) 'week $x', if (added > 0) 'a new week ${m.weeks.length}'];
    showToast(context, 'Week $w copied to ${names.join(', ')}', sub: '${plural(n, 'day')} · all exercises and notes', action: 'Undo', onAction: () {
      m.week = w;
      m.restore(snap);
    });
  }

  // ─────────────────────────────── day actions

  Future<void> _addDay() async {
    final ds = _dayList();
    if (ds.length >= 7) return;
    final v = await showNameModal(context,
        title: 'Add day', sub: 'Week ${m.week}', label: 'Workout name', placeholder: 'e.g. Upper B', button: 'Add day', icon: AppIcons.plus);
    if (v == null || !mounted) return;
    _change(() {
      _setDays([...ds, {'weekday': ds.length, 'name': v, 'is_rest': false, 'rest_note': '', 'exercises': []}]);
      m.sel = ds.length;
    }, toast: '$v added', sub: weekdayNames[ds.length]);
  }

  Future<void> _renameDay() async {
    final d = m.day;
    if (d == null) return;
    final v = await showNameModal(context, title: 'Rename day', sub: m.dayHead, label: 'Workout name', initial: '${d['name'] ?? ''}', button: 'Save');
    if (v == null || !mounted) return;
    _change(() => d['name'] = v, toast: 'Day renamed', sub: v, undo: false);
  }

  void _moveDay(int by) {
    final ds = _dayList(), i = m.sel, j = i + by;
    if (j < 0 || j >= ds.length) return;
    _change(() {
      final t = ds[i];
      ds[i] = ds[j];
      ds[j] = t;
      _setDays(ds);
      m.sel = j;
    });
  }

  void _toggleRest() {
    final d = m.day;
    if (d == null) return;
    final rest = d['is_rest'] == true, title = dayTitle(d);
    _change(() {
      d['is_rest'] = !rest;
      if (rest && '${d['name']}' == 'Rest') d['name'] = '';
    },
        toast: rest ? 'Changed to a workout day' : '$title is now a rest day',
        // a rest day may keep work for the client (cardio, mobility), counted as a workout (Probid 1 Dec)
        sub: rest || m.exercisesOf(d).isEmpty ? null : 'Its exercises stay and count as a workout. Remove them for an empty day',
        undo: false);
  }

  void _removeDay() {
    final ds = _dayList(), i = m.sel;
    if (ds.length < 2) return;
    final title = dayTitle(ds[i]);
    _change(() {
      _setDays([for (var k = 0; k < ds.length; k++) if (k != i) ds[k]]);
      m.sel = (i - 1).clamp(0, 6);
    }, toast: '$title removed', sub: 'Later days of the week moved up');
  }

  void _dayMenu(BuildContext anchor) {
    final ds = _dayList(), i = m.sel, d = m.day!;
    final rest = d['is_rest'] == true;
    showAppMenu(anchor, width: 240, [
      MenuEntry.header(m.dayHead),
      MenuEntry('Rename', icon: AppIcons.edit, onTap: _renameDay),
      MenuEntry('Add circuit', icon: AppIcons.repeat, sub: 'Exercises done in rounds', onTap: _addCircuit),
      MenuEntry('Import from a plan', icon: AppIcons.download, sub: 'Exercises from another plan', onTap: _importExercises),
      MenuEntry('Move earlier', icon: AppIcons.chevronUp, sub: i > 0 ? 'Swap with ${weekdayNames[i - 1]}' : 'Already the first day', onTap: i > 0 ? () => _moveDay(-1) : null),
      MenuEntry('Move later',
          icon: AppIcons.chevronDown, sub: i < ds.length - 1 ? 'Swap with ${weekdayNames[i + 1]}' : 'Already the last day', onTap: i < ds.length - 1 ? () => _moveDay(1) : null),
      MenuEntry(rest ? 'Make workout day' : 'Make rest day', icon: rest ? AppIcons.dumbbell : AppIcons.moon, onTap: _toggleRest),
      if (ds.length > 1) const MenuEntry.separator(),
      if (ds.length > 1) MenuEntry('Remove day', icon: AppIcons.trash, danger: true, onTap: _removeDay),
    ]);
  }

  // ─────────────────────────────── exercise actions

  Future<void> _addExercises([int? dayIndex]) async {
    if (dayIndex != null) m.pickDay(dayIndex);
    final d = m.day;
    if (d == null) return;
    final have = {for (final e in m.exercisesOf(d)) '${e['exercise']}'};
    final picked = await showExercisePicker(context, title: 'Add exercises', sub: '${m.dayHead} · ${dayTitle(d)}', single: false, need: 1, have: have);
    if (picked == null || picked.isEmpty || !mounted) return;
    _change(() {
      final xs = _exList(d);
      for (final x in picked) {
        xs.add({
          'exercise': x['id'],
          'exercise_detail': x,
          'superset_group': '',
          'sets': x['default_sets'] ?? 3,
          'reps': '${x['default_reps'] ?? '10'}',
          'rpe': x['default_rpe'],
          'rest_seconds': x['default_rest_seconds'] ?? 90,
          'tempo': '${x['default_tempo'] ?? ''}',
          'target_weight_kg': null,
          'note': '',
          'override': <String, dynamic>{},
        });
      }
    },
        toast: picked.length == 1 ? '${picked.first['name']} added' : '${plural(picked.length, 'exercise')} added',
        sub: 'Default sets and reps from the exercise · ${_phone ? 'tap' : 'click'} a row to change them');
  }

  /// Day ⋯ → Import from a plan (Probid 1 Dec, tracker Q2): exercises from any library plan, with their sets.
  Future<void> _importExercises() async {
    final d = m.day;
    if (d == null) return;
    final rows = await showImportExercisesModal(context, sub: 'Into ${m.dayHead} · ${dayTitle(d)}');
    if (rows == null || rows.isEmpty || !mounted) return;
    _change(() => _exList(d).addAll(rows),
        toast: '${plural(rows.length, 'exercise')} imported', sub: 'With their sets, reps and notes · ${_phone ? 'tap' : 'click'} a row to change them');
  }

  // ─────────────────────────────── circuits (tracker P, Probid 1 Dec: "jaise cardio aata hai, waise")

  /// Add circuit: a name, rounds, rests and its exercises in order, added at the end of the day.
  Future<void> _addCircuit() async {
    final d = m.day;
    if (d == null) return;
    final xs = _exList(d);
    final rows = await showCircuitDrawer(context,
        sub: '${m.dayHead} · ${dayTitle(d)}', circuitKey: newCircuitKey(xs), have: {for (final e in xs) '${(e as Map)['exercise']}'});
    if (rows == null || rows.isEmpty || !mounted) return;
    final c = circuitOf(rows.first);
    _change(() => xs.addAll(rows), toast: '${c['name']} added', sub: '${plural(rows.length, 'exercise')} · ${c['rounds']} rounds');
  }

  /// Edit circuit: the same drawer with its exercises; the new rows take the old block's place.
  Future<void> _editCircuit(List xs, String key) async {
    final d = m.day;
    if (d == null) return;
    final members = [for (final e in xs) if (circuitKey(e as Map) == key) e];
    if (members.isEmpty) return;
    final rows = await showCircuitDrawer(context,
        sub: '${m.dayHead} · ${dayTitle(d)}',
        circuitKey: key,
        circuit: circuitOf(members.first),
        members: members,
        have: {for (final e in xs) if (circuitKey(e as Map) != key) '${e['exercise']}'});
    if (rows == null || rows.isEmpty || !mounted) return;
    final at = xs.indexOf(members.first);
    _change(() {
      xs.removeWhere((e) => circuitKey(e as Map) == key);
      xs.insertAll(at.clamp(0, xs.length), rows);
    }, toast: '${circuitOf(rows.first)['name']} updated', sub: '${plural(rows.length, 'exercise')} · ${circuitOf(rows.first)['rounds']} rounds', undo: false);
  }

  /// Ungroup: the exercises stay as normal rows (sets = the rounds, rest between rounds as their rest).
  void _ungroupCircuit(List xs, String key) {
    final members = [for (final e in xs) if (circuitKey(e as Map) == key) e];
    if (members.isEmpty) return;
    final c = circuitOf(members.first);
    _change(() {
      for (final e in members) {
        e['circuit'] = <String, dynamic>{};
        e['rest_seconds'] = (c['rest_rounds'] as num?)?.toInt() ?? e['rest_seconds'] ?? 90;
      }
    }, toast: '${c['name']} ungrouped', sub: 'Its ${plural(members.length, 'exercise')} stay as normal exercises');
  }

  void _deleteCircuit(List xs, String key) {
    final members = [for (final e in xs) if (circuitKey(e as Map) == key) e];
    if (members.isEmpty) return;
    final c = circuitOf(members.first);
    _change(() => xs.removeWhere((e) => circuitKey(e as Map) == key), toast: '${c['name']} removed', sub: plural(members.length, 'exercise'));
  }

  void _circuitMenu(BuildContext anchor, List xs, String key) {
    final members = [for (final e in xs) if (circuitKey(e as Map) == key) e];
    if (members.isEmpty) return;
    final first = xs.indexOf(members.first), last = xs.indexOf(members.last);
    showAppMenu(anchor, width: 250, [
      MenuEntry.header('${circuitOf(members.first)['name'] ?? 'Circuit'}'),
      MenuEntry('Edit circuit', icon: AppIcons.edit, sub: 'Name, rounds, rest and exercises', onTap: () => _editCircuit(xs, key)),
      MenuEntry('Move up', icon: AppIcons.chevronUp, onTap: first > 0 ? () => _moveEx(xs, first, -1) : null),
      MenuEntry('Move down', icon: AppIcons.chevronDown, onTap: last < xs.length - 1 ? () => _moveEx(xs, last, 1) : null),
      MenuEntry('Ungroup', icon: AppIcons.link, sub: 'Keep the exercises as normal rows', onTap: () => _ungroupCircuit(xs, key)),
      const MenuEntry.separator(),
      MenuEntry('Delete circuit', icon: AppIcons.trash, danger: true, onTap: () => _deleteCircuit(xs, key)),
    ]);
  }

  Future<void> _editSets(Map e) async {
    if (!_edit || m.day == null) return;
    final xs = _exList(m.day!);
    final at = xs.indexOf(e);
    if (at < 0) return;
    final d = await showEditExerciseDrawer(context, list: xs, start: at, sub: '${m.dayHead} · ${dayTitle(m.day!)}');
    final ch = d?.changed ?? const <Map>[];
    if (d == null || !mounted || ch.isEmpty) return;
    final n = ch.length;
    final one = n == 1 ? ch.first : null; // the numbers for the toast, before apply() clears the drafts
    _change(() => d.apply(),
        toast: one != null ? '${exNameOf(one)} updated' : '$n exercises updated',
        sub: one != null ? '${one['sets']} × ${one['reps']} · Rest ${restShort(one['rest_seconds'])}' : null,
        undo: false);
  }

  Future<void> _editForProgram(Map e) async {
    final r = await showEditForProgram(context, e, program: m.name, dayHead: '${m.dayHead} · ${dayTitle(m.day!)}');
    if (r == null || !mounted) return;
    if (r.isEmpty) return _reset(e);
    _change(() => e['override'] = r, toast: '${exNameOf(e)} edited for this program', sub: 'The library and other programs stay the same');
  }

  Future<void> _alternatives(Map e) async {
    final r = await showAlternativesModal(context, e);
    if (r == null || !mounted) return;
    _change(() => setAlternatives(e, r),
        toast: r.isEmpty ? 'Alternatives removed' : '${r.length} ${r.length == 1 ? 'alternative' : 'alternatives'} for ${exNameOf(e)}',
        sub: 'The client sees them under Skip in the workout');
  }

  void _reset(Map e) {
    final name = exNameOf(e);
    _change(() => e['override'] = <String, dynamic>{}, toast: '$name reset to the library version', sub: 'Library changes reach it again');
  }

  /// ↑ / ↓. Inside a circuit an exercise moves within it; a circuit (moved from its first or last row) and a
  /// normal exercise jump over a whole circuit next to them.
  void _moveEx(List xs, int i, int by) {
    final j = i + by;
    if (j < 0 || j >= xs.length) return;
    final k = circuitKey(xs[i] as Map), kj = circuitKey(xs[j] as Map);
    if (k.isNotEmpty && k == kj) {
      _change(() {
        final t = xs[i];
        xs[i] = xs[j];
        xs[j] = t;
      });
      return;
    }
    // the block that moves (one row, or a whole circuit) and the block it jumps over
    (int, int) block(int at) {
      final key = circuitKey(xs[at] as Map);
      if (key.isEmpty) return (at, at);
      var a = at, b = at;
      while (a > 0 && circuitKey(xs[a - 1] as Map) == key) {
        a--;
      }
      while (b < xs.length - 1 && circuitKey(xs[b + 1] as Map) == key) {
        b++;
      }
      return (a, b);
    }

    final (a, b) = block(i);
    final (c, d) = block(j);
    _change(() {
      final mine = xs.sublist(a, b + 1), other = xs.sublist(c, d + 1);
      final lo = by < 0 ? c : a;
      xs.replaceRange(lo, (by < 0 ? b : d) + 1, by < 0 ? [...mine, ...other] : [...other, ...mine]);
    });
  }

  void _superset(List xs, int i) {
    final e = xs[i] as Map, g = '${e['superset_group'] ?? ''}';
    if (g.isNotEmpty) {
      _change(() {
        e['superset_group'] = '';
        cleanSupersets(xs);
      });
      return;
    }
    if (i + 1 >= xs.length) return;
    final next = xs[i + 1] as Map, ng = '${next['superset_group'] ?? ''}';
    final used = {for (final o in xs) '${(o as Map)['superset_group'] ?? ''}'};
    final letter = ng.isNotEmpty ? ng : 'ABCDEFGH'.split('').firstWhere((c) => !used.contains(c), orElse: () => 'A');
    _change(() {
      e['superset_group'] = letter;
      next['superset_group'] = letter;
    });
  }

  void _removeEx(List xs, int i) {
    final name = exNameOf(xs[i] as Map);
    _change(() {
      xs.removeAt(i);
      cleanSupersets(xs);
      tidyCircuits(xs);
    }, toast: '$name removed', sub: dayTitle(m.day!));
  }

  /// Exercise details: the same drawer as the client page (video, numbers, how to, cues, muscles); its footer
  /// opens the exercise page or the sets of this row.
  void _details(List xs, int i) {
    final list = [for (final x in xs) x as Map];
    final d = m.day!;
    showExerciseDrawer(context,
        list: list,
        start: i,
        dayLabel: '${m.dayHead} · ${dayTitle(d)}',
        dayNote: '${d['rest_note'] ?? ''}',
        program: m.name,
        was: (_) => null,
        footer: (ctx, n) => [
              AppButton('Open exercise page', icon: AppIcons.open, onPressed: () {
                Navigator.of(ctx).pop();
                context.go('/exercises/${list[n]['exercise']}');
              }),
              if (_edit)
                AppButton.primary('Edit exercise', icon: AppIcons.edit, onPressed: () {
                  Navigator.of(ctx).pop();
                  _editSets(list[n]);
                }),
            ]);
  }

  void _exMenu(BuildContext anchor, List xs, int i) {
    final e = xs[i] as Map;
    final g = '${e['superset_group'] ?? ''}';
    final edited = (e['override'] as Map?)?.isNotEmpty == true;
    final alts = (e['alternatives'] as List?)?.length ?? 0;
    final ck = circuitKey(e);
    // inside a circuit: ↑ ↓ stay in the circuit, no superset; the next row in a circuit cannot join a superset
    final up = ck.isEmpty || (i > 0 && circuitKey(xs[i - 1] as Map) == ck);
    final down = ck.isEmpty || (i < xs.length - 1 && circuitKey(xs[i + 1] as Map) == ck);
    final nextFree = i < xs.length - 1 && !inCircuit(xs[i + 1] as Map);
    showAppMenu(anchor, width: 240, [
      MenuEntry('Edit exercise', icon: AppIcons.edit, onTap: () => _editSets(e)),
      MenuEntry('Edit for this program', icon: AppIcons.docLines, onTap: () => _editForProgram(e)),
      if (edited) MenuEntry('Reset to library version', icon: AppIcons.undo, onTap: () => _reset(e)),
      MenuEntry('Exercise details', icon: AppIcons.eye, onTap: () => _details(xs, i)),
      MenuEntry('Alternatives${alts > 0 ? ' ($alts)' : ''}', icon: AppIcons.swap, onTap: () => _alternatives(e)),
      if (ck.isNotEmpty) MenuEntry('Edit circuit', icon: AppIcons.repeat, onTap: () => _editCircuit(xs, ck)),
      MenuEntry('Move up', icon: AppIcons.chevronUp, onTap: i > 0 && up ? () => _moveEx(xs, i, -1) : null),
      MenuEntry('Move down', icon: AppIcons.chevronDown, onTap: i < xs.length - 1 && down ? () => _moveEx(xs, i, 1) : null),
      if (ck.isEmpty && g.isNotEmpty)
        MenuEntry('Remove from superset', icon: AppIcons.link, onTap: () => _superset(xs, i))
      else if (ck.isEmpty && nextFree)
        MenuEntry('Make superset with next', icon: AppIcons.link, onTap: () => _superset(xs, i)),
      const MenuEntry.separator(),
      MenuEntry('Remove', icon: AppIcons.trash, danger: true, onTap: () => _removeEx(xs, i)),
    ]);
  }

  // ─────────────────────────────── build

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          if (m.loading) {
            return StaffPage(children: [
              _crumb(),
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5))),
            ]);
          }
          if (m.error != null || m.program == null) {
            final gone = m.error?.status == 404;
            return StaffPage(children: [
              _crumb(),
              AppCard(
                child: EmptyState(gone ? 'This program is gone' : 'Could not open this program',
                    icon: AppIcons.dumbbell,
                    sub: gone ? 'It may have been deleted.' : m.error?.message,
                    action: AppButton(gone ? 'Back to programs' : 'Try again', onPressed: gone ? () => context.go('/programs') : m.load)),
              ),
            ]);
          }
          _syncNote();
          final phone = _phone;
          return StaffPage(
            onRefresh: m.reload,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 12 : 14, children: [
                _crumb(),
                _head(phone),
              ]),
              if (m.archived) _archBanner(),
              if (!_edit) _readOnly(),
              if (m.saveError != null) _saveFailed(),
              _weekCard(phone),
              if (m.day != null) _panel(phone),
            ],
          );
        },
      );

  Widget _crumb() => Row(spacing: 6, children: [
        Hover(
          onTap: () => context.go('/programs'),
          builder: (_, h, _) => Text('Programs', style: AppText.s(13, W.w5, color: h ? AppColors.text : AppColors.muted)),
        ),
        const AppIcon(AppIcons.chevronRight, size: 13, color: AppColors.chevron),
        Text('Master plan', style: AppText.s(13, W.w6)),
      ]);

  Widget _head(bool phone) {
    final clientsL = m.clientCount > 0 ? plural(m.clientCount, 'client') : 'No clients yet';
    final narrow = compactTop(context);
    return PageTop(
      title: m.name,
      sub: m.unsaved ? '${m.sub} · unsaved changes' : m.sub,
      actions: [
        if (_edit || m.canCreate) Builder(builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Program options', onPressed: () => _programMenu(b))),
        AppButton(clientsL, icon: AppIcons.clientsAlt, iconOnly: phone || narrow, tooltip: 'Clients on this program', onPressed: _clients),
        if (m.canAssign && !m.archived)
          m.unsaved
              ? AppButton('Assign', icon: AppIcons.plus, iconOnly: true, tooltip: 'Assign to clients', onPressed: _assign)
              : AppButton.primary('Assign', icon: AppIcons.plus, iconOnly: phone, tooltip: 'Assign to clients', onPressed: _assign),
        if (_edit && m.unsaved && !phone && !narrow) AppButton('Discard', tooltip: 'Go back to the last saved version', onPressed: m.saving ? null : _discard),
        if (_edit && m.unsaved)
          AppButton.primary(phone ? 'Save' : 'Save changes', icon: AppIcons.check, tooltip: 'Save and send the changes to clients', onPressed: m.saving ? null : _save),
      ],
    );
  }

  Widget _archBanner() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: AppColors.warnBg, borderRadius: AppRadius.all(AppRadius.card)),
        child: Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const AppBadge('Archived', tone: Tone.warn, plain: true),
          Text('Hidden from the programs list. You can still edit it.', style: AppText.s(13, W.w6, color: AppColors.warnText)),
          if (_edit) SizedBox(height: 32, child: AppButton('Restore', size: BtnSize.sm, onPressed: _archive)),
        ]),
      );

  Widget _readOnly() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(AppRadius.card)),
        child: Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const AppIcon(AppIcons.lock, size: 15, color: AppColors.muted),
          Text('Only Vimal or a trainer with “Edit gym templates” can change this program.', style: AppText.s(13, W.w6, color: AppColors.text2)),
          if (m.canCreate) AppButton('Duplicate to edit', size: BtnSize.sm, icon: AppIcons.copy, onPressed: _duplicate),
        ]),
      );

  Widget _saveFailed() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: AppColors.badBg, borderRadius: AppRadius.all(AppRadius.card)),
        child: Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Your changes are not saved. ${m.saveError!.message}', style: AppText.s(13, W.w6, color: AppColors.badText)),
          AppButton('Try again', size: BtnSize.sm, onPressed: _save),
        ]),
      );

  // ─────────────────────────────── week card

  Widget _weekCard(bool phone) {
    final copy = Builder(builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Week ${m.week} options', onPressed: () => _weekMenu(b)));
    final pills = SingleChildScrollView(
      controller: _pills,
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 6, children: [
        for (final w in m.weeks)
          () {
            final n = (w['number'] as num).toInt(), on = n == m.week;
            return AppTooltip(
              message: 'Show week $n',
              child: Hover(
              onTap: () => m.pickWeek(n),
              builder: (_, h, _) => Container(
                height: 30,
                constraints: const BoxConstraints(minWidth: 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: on ? AppColors.text : (h ? AppColors.pbPillHover : AppColors.sub), borderRadius: AppRadius.all(8)),
                child: Text('W$n', style: AppText.s(12.5, W.w7, color: on ? Colors.white : AppColors.text2)),
              ),
            ),
            );
          }(),
      ]),
    );
    return AppCard(
      padding: phone ? const EdgeInsets.all(12) : const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 10 : 14, children: [
        // week pills scroll sideways; Copy week stays on the same line, at the right
        Row(spacing: phone ? 8 : 12, children: [Expanded(child: pills), if (_edit) copy]),
        LayoutBuilder(builder: (context, c) => c.maxWidth >= 840 ? _grid() : _dayRows()),
      ]),
    );
  }

  Widget _grid() {
    final ds = _dayList();
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
      for (var i = 0; i < 7; i++)
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            Padding(padding: const EdgeInsets.only(left: 2), child: Text(weekdayShort[i].toUpperCase(), style: AppText.over)),
            if (i < ds.length) ...[
              _dayCard(ds[i], i),
              if (_edit) Align(alignment: Alignment.centerLeft, child: _addText(() => _addExercises(i), i, height: 26)),
            ] else if (i == ds.length && _edit)
              _slot(132),
          ]),
        ),
    ]);
  }

  Widget _dayRows() {
    final ds = _dayList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      for (var i = 0; i < ds.length; i++)
        Row(spacing: 8, children: [
          SizedBox(width: 38, child: Text(weekdayShort[i].toUpperCase(), style: AppText.over)),
          Expanded(child: _dayCard(ds[i], i, compact: true)),
          if (_edit) _addText(() => _addExercises(i), i, height: 32),
        ]),
      if (ds.length < 7 && _edit)
        Row(spacing: 8, children: [
          SizedBox(width: 38, child: Text(weekdayShort[ds.length].toUpperCase(), style: AppText.over)),
          Expanded(child: _slot(46)),
        ]),
    ]);
  }

  Widget _addText(VoidCallback onTap, int day, {required double height}) => AppTooltip(
        message: 'Add exercises to ${weekdayNames[day]}',
        child: Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(color: h ? AppColors.hover : null, borderRadius: AppRadius.all(AppRadius.btn)),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
            const AppIcon(AppIcons.plus, size: 14, color: AppColors.accentText),
            Text('Add', style: AppText.s(12, W.w7, color: AppColors.accentText)),
          ]),
        ),
      ),
      );

  Widget _slot(double h) => AppTooltip(
        message: 'Add another training day',
        child: Hover(
        onTap: _addDay,
        builder: (_, hv, _) => Container(
          constraints: BoxConstraints(minHeight: h),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hv ? AppColors.pbSlotHover : null,
            borderRadius: AppRadius.all(10),
            border: Border.all(color: hv ? AppColors.accent : AppColors.line2, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            AppIcon(AppIcons.plus, size: 15, color: hv ? AppColors.accentText : AppColors.muted),
            Text('Day', style: AppText.s(13, W.w6, color: hv ? AppColors.accentText : AppColors.muted)),
          ]),
        ),
      ),
      );

  Widget _dayCard(Map d, int i, {bool compact = false}) {
    final on = i == m.sel, rest = d['is_rest'] == true;
    final ex = m.exercisesOf(d);
    return Hover(
      onTap: () => m.pickDay(i),
      builder: (_, h, _) {
        final border = on ? AppColors.accent : (h ? AppColors.pbDayHover : (rest ? AppColors.line : AppColors.line2));
        final deco = BoxDecoration(
          color: on ? AppColors.pbOnBg : (rest ? AppColors.pbRestBg : AppColors.card),
          borderRadius: AppRadius.all(10),
          border: Border.all(color: border),
          boxShadow: on ? const [BoxShadow(color: AppColors.accentSoft, spreadRadius: 3)] : null,
        );
        final title = CutText(dayTitle(d), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(compact ? 14 : 13.5, W.w7));
        final sum = CutText(daySummary(d), maxLines: compact ? 1 : 2, overflow: TextOverflow.ellipsis, style: AppText.s(compact ? 12 : 11.5, W.w5, color: AppColors.muted));
        const moon = AppTooltip(message: 'Rest day', child: AppIcon(AppIcons.moon, size: 16, color: AppColors.muted));
        const dumbbell = AppTooltip(message: 'Workout day', child: AppIcon(AppIcons.dumbbell, size: 16, color: AppColors.muted));
        final box = compact
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: deco,
                child: Row(spacing: 8, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [title, sum])),
                  if (rest) moon,
                ]),
              )
            // every day the same size: name, "4 exercises · 35 min" (or the rest note), and its icon
            : Container(
                height: 104,
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
                decoration: deco,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 3, children: [
                  title,
                  sum,
                  const Spacer(),
                  Align(alignment: Alignment.centerLeft, child: rest ? moon : (ex.isEmpty ? const SizedBox(height: 16) : dumbbell)),
                ]),
              );
        return Semantics(button: true, selected: on, label: '${weekdayNames[i]}, ${dayTitle(d)}', child: box);
      },
    );
  }

  // ─────────────────────────────── day panel

  Widget _panel(bool phone) {
    final d = m.day!;
    final rest = d['is_rest'] == true;
    final ex = m.exercisesOf(d);
    final sets = ex.fold<int>(0, (a, e) => a + ((e['sets'] as num?)?.toInt() ?? 0));
    final sumL = rest
        ? (ex.isEmpty ? 'Rest day' : 'Rest day · ${plural(ex.length, 'exercise')}')
        : (ex.isEmpty ? 'No exercises yet' : '≈ ${dayMinutes(ex)} min · $sets sets · ${plural(ex.length, 'exercise')}');
    final menu = Builder(builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Day options', onPressed: () => _dayMenu(b)));
    final add = AppButton('Add exercise', icon: AppIcons.plus, expand: phone,
        tooltip: rest ? 'Light work for this rest day, e.g. cardio or mobility' : 'Pick exercises from the library for ${weekdayNames[m.sel]}',
        onPressed: () => _addExercises());
    final addC = AppButton('Add circuit', icon: AppIcons.repeat, expand: phone,
        tooltip: 'A few exercises done one after another, in rounds', onPressed: _addCircuit);
    final titles = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
      Text(m.dayHead.toUpperCase(), style: AppText.over),
      Text(dayTitle(d), style: AppText.h2.copyWith(fontSize: phone ? 18 : 20)),
      Text(sumL, style: AppText.sub),
    ]);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: phone ? const EdgeInsets.fromLTRB(14, 14, 14, 12) : const EdgeInsets.fromLTRB(20, 16, 20, 14),
          child: phone
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                  // ⋯ sits next to the day name; Add exercise takes the full width under it
                  Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [Expanded(child: titles), if (_edit) menu]),
                  if (_edit) Row(spacing: 8, children: [Expanded(child: add), Expanded(child: addC)]),
                ])
              : Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 10, children: [Expanded(child: titles), if (_edit) menu, if (_edit) addC, if (_edit) add]),
        ),
        if (rest) _restBlock(phone, ex.isNotEmpty),
        if (!rest || ex.isNotEmpty)
          if (ex.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
              child: Text('No exercises yet. Add one from the exercise library.', textAlign: TextAlign.center, style: AppText.s(13, W.w5, color: AppColors.muted)),
            )
          else
            Padding(
              padding: EdgeInsets.only(top: rest ? 12 : 0),
              child: LayoutBuilder(builder: (context, c) => phone || c.maxWidth < 760 ? _cards(d) : _table(d)),
            ),
        _noteBox(phone, rest),
      ]),
    );
  }

  /// "1", "2", superset rows "A1", "A2"; a circuit's exercises 1, 2 … inside its card.
  List<String> _tags(List xs) {
    var n = 0;
    return [
      for (var i = 0; i < xs.length; i++)
        () {
          final ck = circuitKey(xs[i] as Map);
          if (ck.isNotEmpty) return '${xs.take(i).where((o) => circuitKey(o as Map) == ck).length + 1}';
          final g = '${(xs[i] as Map)['superset_group'] ?? ''}';
          if (g.isEmpty) return '${++n}';
          final k = xs.take(i).where((o) => '${(o as Map)['superset_group'] ?? ''}' == g).length;
          return '$g${k + 1}';
        }(),
    ];
  }

  Widget _tag(String t, bool ss, {bool ci = false}) => Container(
        constraints: const BoxConstraints(minWidth: 26),
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: ci ? AppColors.ciTagBg : (ss ? AppColors.pbSsTagBg : AppColors.sub), borderRadius: AppRadius.all(6)),
        child: Text(t, style: AppText.s(11.5, W.w8, color: ci ? AppColors.ciText : (ss ? AppColors.pbSsTagText : AppColors.text2))),
      );

  /// The green band over a circuit's exercises, with its ⋯ (Edit circuit, Ungroup, Delete circuit).
  Widget _circuitHead(List xs, int i, {required bool phone}) {
    final ck = circuitKey(xs[i] as Map);
    final n = xs.where((o) => circuitKey(o as Map) == ck).length;
    return Container(
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
      child: CircuitHead(circuitOf(xs[i] as Map),
          count: n,
          pad: phone ? const EdgeInsets.fromLTRB(14, 9, 14, 9) : const EdgeInsets.fromLTRB(14, 9, 10, 9),
          trailing: _edit
              ? Builder(builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Circuit options', small: true, ghost: true, onPressed: () => _circuitMenu(b, xs, ck)))
              : null),
    );
  }

  bool _circuitStart(List xs, int i) {
    final ck = circuitKey(xs[i] as Map);
    return ck.isNotEmpty && (i == 0 || circuitKey(xs[i - 1] as Map) != ck);
  }

  Widget _exName(Map e) {
    final edited = (e['override'] as Map?)?.isNotEmpty == true;
    final note = '${e['note'] ?? ''}'.trim();
    final alts = [for (final a in (e['alternatives_detail'] as List? ?? const [])) '${(a as Map)['name'] ?? ''}'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(exNameOf(e), style: AppText.s(13.5, W.w7)),
        if (edited) const AppBadge('Edited for this program', tone: Tone.warn, plain: true),
      ]),
      Padding(padding: const EdgeInsets.only(top: 1), child: Text(exMuscles(e), style: AppText.s(12, W.w5, color: AppColors.muted))),
      if (note.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(spacing: 5, children: [
            const AppIcon(AppIcons.docLines, size: 13, color: AppColors.muted),
            Flexible(child: Text(note, style: AppText.s(12, W.w5, color: AppColors.text2))),
          ]),
        ),
      if (alts.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(spacing: 5, children: [
            const AppIcon(AppIcons.swap, size: 13, color: AppColors.muted),
            Flexible(child: Text('Or: ${alts.join(', ')}', style: AppText.s(12, W.w5, color: AppColors.text2))),
          ]),
        ),
    ]);
  }

  Widget _rowMenu(List xs, int i) => _edit
      ? Builder(builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Exercise options', small: true, ghost: true, onPressed: () => _exMenu(b, xs, i)))
      : const SizedBox(width: 30);

  static const _cols = [44.0, null, 76.0, 120.0, 72.0, 110.0, 90.0, 48.0];

  Widget _cell(int col, Widget child, {bool num = false}) {
    final w = _cols[col];
    final c = Padding(padding: EdgeInsets.only(left: col == 0 ? 14 : 10, right: col == 1 ? 10 : (col == 7 ? 10 : 0)), child: Align(alignment: num ? Alignment.centerRight : Alignment.centerLeft, child: child));
    return w == null ? Expanded(child: c) : SizedBox(width: w, child: c);
  }

  Widget _table(Map d) {
    final xs = _exList(d);
    final tags = _tags(xs);
    String g(int i) => i < 0 || i >= xs.length ? '' : '${(xs[i] as Map)['superset_group'] ?? ''}';
    final head = Container(
      height: 34,
      decoration: const BoxDecoration(color: AppColors.tableHead, border: Border(top: BorderSide(color: AppColors.line), bottom: BorderSide(color: AppColors.line))),
      child: Row(children: [
        for (final (i, l) in ['', 'Exercise', 'Sets', 'Reps', 'RPE', 'Tempo', 'Rest', ''].indexed)
          _cell(i, Text(l, style: AppText.s(12, W.w7, color: AppColors.muted)), num: i == 2 || i == 4 || i == 6),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head,
      for (var i = 0; i < xs.length; i++) ...[
        if (_circuitStart(xs, i)) _circuitHead(xs, i, phone: false),
        () {
          final e = xs[i] as Map, ci = inCircuit(e), ss = !ci && g(i).isNotEmpty, endOfSs = ss && g(i + 1) != g(i);
          final endOfCi = ci && (i == xs.length - 1 || circuitKey(xs[i + 1] as Map) != circuitKey(e));
          final v = AppText.s(13.5, W.w5, tabular: true), b = AppText.s(13.5, W.w7, tabular: true);
          return Hover(
            onTap: _edit ? () => _editSets(e) : null,
            builder: (_, h, _) => Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: ci ? AppColors.ciRow : (ss ? AppColors.pbSsRow : (h && _edit ? AppColors.tableHead : null)),
                border: Border(bottom: BorderSide(color: (ss && !endOfSs) || (ci && !endOfCi) ? Colors.transparent : AppColors.line)),
              ),
              foregroundDecoration: ci || ss ? BoxDecoration(border: Border(left: BorderSide(color: ci ? AppColors.ciBar : AppColors.pbSsBar, width: 3))) : null,
              child: Row(children: [
                _cell(0, _tag(tags[i], ss, ci: ci)),
                _cell(1, _exName(e)),
                _cell(2, Text('${e['sets']}', style: b), num: true),
                _cell(3, Text('${e['reps']}', style: b)),
                _cell(4, Text(e['rpe'] == null || e['rpe'] == 0 ? '–' : '${e['rpe']}', style: v), num: true),
                _cell(5, Text('${e['tempo'] ?? ''}'.isEmpty ? '–' : '${e['tempo']}', style: v)),
                _cell(6, Text(ci ? '–' : restCell(e), style: v), num: true),
                _cell(7, _rowMenu(xs, i)),
              ]),
            ),
          );
        }(),
      ],
    ]);
  }

  /// Phone: one card per exercise, the numbers as grey chips under the name.
  Widget _cards(Map d) {
    final xs = _exList(d);
    final tags = _tags(xs);
    Widget chip(String l, String v, bool ss) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(color: ss ? AppColors.card : AppColors.sub, borderRadius: AppRadius.all(6)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: AppText.s(10.5, W.w6, color: AppColors.muted)),
            CutText(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w6, tabular: true)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < xs.length; i++) ...[
        if (_circuitStart(xs, i)) _circuitHead(xs, i, phone: true),
        () {
          final e = xs[i] as Map, ci = inCircuit(e), ss = ci || '${e['superset_group'] ?? ''}'.isNotEmpty;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _edit ? () => _editSets(e) : null,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                  color: ci ? AppColors.ciRow : (ss ? AppColors.pbSsRow : null),
                  border: Border(top: BorderSide(color: ci && !_circuitStart(xs, i) ? AppColors.ciTagBg : AppColors.line))),
              foregroundDecoration: ss ? BoxDecoration(border: Border(left: BorderSide(color: ci ? AppColors.ciBar : AppColors.pbSsBar, width: 3))) : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
                  SizedBox(width: 34, child: Align(alignment: Alignment.topLeft, child: _tag(tags[i], ss && !ci, ci: ci))),
                  Expanded(child: _exName(e)),
                  _rowMenu(xs, i),
                ]),
                Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: Row(spacing: 6, children: [
                    Expanded(flex: ci ? 11 : 8, child: chip(ci ? 'Rounds' : 'Sets', '${e['sets']}', ss)),
                    Expanded(flex: 13, child: chip('Reps', '${e['reps']}', ss)),
                    Expanded(flex: 8, child: chip('RPE', e['rpe'] == null || e['rpe'] == 0 ? '–' : '${e['rpe']}', ss)),
                    Expanded(flex: 10, child: chip('Tempo', '${e['tempo'] ?? ''}'.isEmpty ? '–' : '${e['tempo']}', ss)),
                    Expanded(flex: ci ? 9 : 12, child: chip('Rest', ci ? '–' : restCell(e), ss)),
                  ]),
                ),
              ]),
            ),
          );
        }(),
      ],
    ]);
  }

  Widget _restBlock(bool phone, bool hasWork) => Padding(
        padding: EdgeInsets.symmetric(horizontal: phone ? 14 : 20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.pbRestBg, borderRadius: AppRadius.all(AppRadius.card), border: Border.all(color: AppColors.line2)),
          child: Wrap(spacing: 14, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const AppIcon(AppIcons.moon, size: 22, color: AppColors.muted),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: phone ? 260 : 520),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Text('Rest day', style: AppText.s(14, W.w7)),
                Text(
                    hasWork
                        ? 'Clients see a rest day with the exercises below. They count like any workout: planned, reminded, missed if skipped.'
                        : 'Clients see no workout on this day. Add exercise for light work (cardio, mobility), or use the note below.',
                    style: AppText.s(13, W.w5, color: AppColors.muted)),
              ]),
            ),
            if (_edit) AppButton('Make workout day', icon: AppIcons.dumbbell, onPressed: _toggleRest),
          ]),
        ),
      );

  Widget _noteBox(bool phone, bool rest) => Container(
        padding: phone ? const EdgeInsets.fromLTRB(14, 12, 14, 14) : const EdgeInsets.fromLTRB(20, 14, 20, 18),
        decoration: rest ? null : const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          Text('Coach note for the client', style: AppText.label),
          AppTextField(
            controller: _note,
            enabled: _edit,
            maxLines: 4,
            minLines: 2,
            placeholder: rest ? 'e.g. 8k steps and 10 minutes of mobility' : 'e.g. Slow on the way down, pause at the bottom',
            onChanged: _typed,
          ),
          Text('Saved with Save changes. Clients see it on this day.', style: AppText.cap),
        ]),
      );
}
