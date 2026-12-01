import 'package:twv/core/safe_notifier.dart';
import 'dart:async';
import 'dart:convert';


import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../lib_common.dart';

/// Program builder state (boards `ProgramBuilder` / `ProgramBuilderMobile`).
/// The whole week → day → exercise tree lives here; every change edits it locally and shows at once. Nothing
/// reaches clients until Save changes sends the tree with `PUT programs/<id>/structure/` (D-43); Discard reloads
/// the saved program. Undo puts back a copy of the tree from before the change. Ids from the server keep logged
/// workouts linked to their day.
class BuilderModel extends SafeNotifier {
  BuilderModel(this.id);
  final String id;

  Map? program;
  List<Map> weeks = [];
  int week = 1; // 1-based
  int sel = 0; // index of the open day in the week's day list
  bool loading = true, saving = false;
  ApiError? error, saveError;
  Map can = const {};

  bool _disposed = false;

  /// Changes made since the last save. [_rev] counts edits, so an edit made while a save is running stays unsaved.
  bool unsaved = false;
  int _rev = 0;

  String get name => '${program?['name'] ?? ''}';
  bool get archived => program?['archived'] == true;
  bool get canEdit => program?['can_edit'] == true;
  bool get canCreate => can['create'] == true;
  bool get canAssign => !plansViaPackageOnly && can['assign'] == true;
  int get clientCount => (program?['client_count'] as num?)?.toInt() ?? 0;

  Map get weekMap => weeks.firstWhere((w) => w['number'] == week, orElse: () => weeks.isEmpty ? {'days': []} : weeks.first);
  List<Map> get days {
    final ds = [for (final d in (weekMap['days'] as List? ?? const [])) d as Map];
    ds.sort((a, b) => (a['weekday'] as num).compareTo(b['weekday'] as num));
    return ds;
  }

  Map? get day => days.isEmpty ? null : days[sel.clamp(0, days.length - 1)];
  List<Map> exercisesOf(Map? d) => [for (final e in (d?['exercises'] as List?) ?? const []) e as Map];

  /// "12 weeks · 5 days / week · edited 2 Oct" (days = training days in week 1).
  String get sub {
    final w1 = weeks.where((w) => w['number'] == 1).firstOrNull;
    final n = [for (final d in (w1?['days'] as List? ?? const [])) d as Map].where((d) => d['is_rest'] != true).length;
    final by = '${(program?['owner'] as Map?)?['label'] ?? ''}';
    return '${plural(weeks.length, 'week')} · $n days / week${by.isEmpty ? '' : ' · $by'} · ${editedOn(program?['updated_at']).replaceFirst('Edited', 'edited')}';
  }

  String get dayHead => 'Week $week · ${weekdayNames[(day?['weekday'] as num?)?.toInt() ?? 0]}';

  Future<void> load() async {
    try {
      final r = await Future.wait([Services.api.get<Map>('programs/$id/'), Services.api.get<Map>('programs/counts/')]);
      _apply(r[0]);
      can = (r[1]['can'] as Map?) ?? const {};
      error = null;
    } on ApiError catch (e) {
      error = e;
    }
    loading = false;
    _notify();
  }

  void _apply(Map p) {
    program = p;
    weeks = [for (final w in (p['program_weeks'] as List? ?? const [])) w as Map];
    weeks.sort((a, b) => (a['number'] as num).compareTo(b['number'] as num));
    if (week > weeks.length) week = weeks.length.clamp(1, 999);
    if (sel >= days.length) sel = (days.length - 1).clamp(0, 6);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void pickWeek(int n) {
    week = n;
    if (sel >= days.length) sel = 0;
    _notify();
  }

  void pickDay(int i) {
    sel = i;
    _notify();
  }

  // ─────────────────────────────── tree edits

  /// A deep copy of the tree, for Undo.
  List<Map> snapshot() => [for (final w in jsonDecode(jsonEncode(weeks)) as List) w as Map];

  void restore(List<Map> snap) {
    weeks = snap;
    if (sel >= days.length) sel = (days.length - 1).clamp(0, 6);
    _changed();
  }

  /// Runs [f] on the tree, shows it and saves it.
  void edit(void Function() f) {
    f();
    _changed();
  }

  void _changed() {
    unsaved = true;
    _rev++;
    _notify();
  }

  /// Save changes: sends the whole tree. True when everything is saved (also when nothing had changed).
  Future<bool> save() async {
    while (saving) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!unsaved) return true;
    final rev = _rev;
    saving = true;
    _notify();
    try {
      final r = await Services.api.put<Map>('programs/$id/structure/', {'weeks': _payload()});
      // Copy the new ids onto the local tree (same shape as what was sent). The maps stay the same objects,
      // so a sheet that is open on a day or an exercise still edits the live tree. An edit made meanwhile
      // keeps the page unsaved, and its tree goes with the next save.
      if (rev == _rev) {
        _takeIds(r);
        unsaved = false;
      }
      program = {...?program, 'updated_at': r['updated_at'], 'weeks': r['weeks'], 'days_per_week': r['days_per_week']};
      saveError = null;
    } on ApiError catch (e) {
      saveError = e;
    }
    saving = false;
    _notify();
    return !unsaved;
  }

  /// Discard: back to the saved program.
  Future<void> discard() async {
    final r = await Services.api.get<Map>('programs/$id/');
    _apply(r);
    unsaved = false;
    saveError = null;
    _rev++;
    _notify();
  }

  void _takeIds(Map r) {
    final sw = [for (final w in (r['program_weeks'] as List? ?? const [])) w as Map]..sort((a, b) => (a['number'] as num).compareTo(b['number'] as num));
    if (sw.length != weeks.length) return;
    for (var i = 0; i < sw.length; i++) {
      weeks[i]['id'] = sw[i]['id'];
      final ld = [for (final d in (weeks[i]['days'] as List? ?? const [])) d as Map]..sort((a, b) => (a['weekday'] as num).compareTo(b['weekday'] as num));
      final sd = [for (final d in (sw[i]['days'] as List? ?? const [])) d as Map]..sort((a, b) => (a['weekday'] as num).compareTo(b['weekday'] as num));
      if (ld.length != sd.length) continue;
      for (var j = 0; j < sd.length; j++) {
        ld[j]['id'] = sd[j]['id'];
        final le = (ld[j]['exercises'] as List?) ?? const [], se = (sd[j]['exercises'] as List?) ?? const [];
        if (le.length != se.length) continue;
        for (var k = 0; k < se.length; k++) {
          (le[k] as Map)['id'] = (se[k] as Map)['id'];
        }
      }
    }
  }

  List<Map> _payload() => [
        for (final w in weeks)
          {
            if (w['id'] != null) 'id': w['id'],
            'number': w['number'],
            'days': [
              for (final d in (w['days'] as List? ?? const []))
                {
                  if ((d as Map)['id'] != null) 'id': d['id'],
                  'weekday': d['weekday'],
                  'name': '${d['name'] ?? ''}',
                  'is_rest': d['is_rest'] == true,
                  'rest_note': '${d['rest_note'] ?? ''}',
                  'exercises': [
                    for (final e in (d['exercises'] as List? ?? const []))
                      {
                        if ((e as Map)['id'] != null) 'id': e['id'],
                        'exercise': e['exercise'],
                        'superset_group': '${e['superset_group'] ?? ''}',
                        'sets': e['sets'],
                        'reps': '${e['reps']}',
                        'rpe': e['rpe'],
                        'rest_seconds': e['rest_seconds'],
                        'rest_warmup_seconds': e['rest_warmup_seconds'],
                        'rest_drop_seconds': e['rest_drop_seconds'],
                        'rest_locked': e['rest_locked'] == true,
                        'set_rests': e['set_rests'] ?? const [],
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
      ];

  /// Saves first, for calls that work on the saved program (Copy week, Duplicate, Assign).
  Future<void> flushNow() async {
    if (!await save()) throw saveError!;
  }

  // ─────────────────────────────── program-level calls

  /// Fresh program details. With unsaved changes the local tree stays; only names, counts and dates update.
  Future<void> reload() async {
    final r = await Services.api.get<Map>('programs/$id/');
    if (unsaved) {
      program = r;
    } else {
      _apply(r);
    }
    _notify();
  }

  Future<void> rename(String v) async {
    final r = await Services.api.patch<Map>('programs/$id/', {'name': v});
    program = {...?program, 'name': r['name'], 'updated_at': r['updated_at']};
    _notify();
  }

  Future<void> setArchived(bool v) async {
    final r = await Services.api.post<Map>('programs/$id/${v ? 'archive' : 'unarchive'}/');
    program = {...?program, 'archived': r['archived'], 'archived_at': r['archived_at']};
    _notify();
  }

  /// Add empty week: a new last week with no days. Returns its number.
  int addWeek() {
    final n = weeks.length + 1;
    weeks.add({'number': n, 'days': []});
    week = n;
    sel = 0;
    _changed();
    return n;
  }

  /// Delete the open week; the weeks after it move up one number.
  void deleteWeek() {
    if (weeks.length <= 1) return;
    weeks.removeWhere((w) => w['number'] == week);
    for (final w in weeks) {
      if ((w['number'] as num) > week) w['number'] = (w['number'] as num).toInt() - 1;
    }
    if (week > weeks.length) week = weeks.length;
    sel = 0;
    _changed();
  }

  /// Copy the current week into each week of [to] (replacing their days); a number past the last week adds that
  /// week (Probid 1 Dec, "Copy week to…": any week or several). Done on the local tree, so it is saved with Save
  /// changes like any other edit; the copied days and rows get new ids when saved.
  void copyWeekTo(Iterable<int> to) {
    for (final n in to.toSet().toList()..sort()) {
      if (n == week) continue;
      final src = jsonDecode(jsonEncode(weekMap['days'] ?? const [])) as List;
      for (final d in src) {
        (d as Map).remove('id');
        for (final e in (d['exercises'] as List? ?? const [])) {
          (e as Map).remove('id');
        }
      }
      final dest = weeks.where((w) => w['number'] == n).firstOrNull;
      if (dest == null) {
        weeks.add({'number': weeks.length + 1, 'days': src});
      } else {
        dest['days'] = src;
      }
    }
    _changed();
  }

  /// Copy week N → N+1 (or a new week after the last one).
  void copyWeek() => copyWeekTo([week + 1]);
}

// ─────────────────────────────── helpers for one exercise row

String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

Map exDetail(Map e) => (e['exercise_detail'] as Map?) ?? const {};

/// A cardio exercise (logged as minutes + heart rate): the coach sets a target BPM range for it (tracker F42).
bool isCardio(Map e) {
  final x = exDetail(e);
  return x['log_type'] == 'distance' || x['muscle_group'] == 'cardio';
}

/// "120–140 bpm", "from 120 bpm", "up to 140 bpm" or "".
String bpmRange(Map e) {
  final lo = e['bpm_min'], hi = e['bpm_max'];
  if (lo != null && hi != null) return '$lo–$hi bpm';
  if (lo != null) return 'from $lo bpm';
  if (hi != null) return 'up to $hi bpm';
  return '';
}

/// "Chest · also Shoulders, Triceps" (+ " · library: Dips" when renamed for this program).
String exMuscles(Map e, {bool library = true}) {
  final x = exDetail(e);
  final main = '${x['primary_muscle'] ?? ''}'.isNotEmpty ? '${x['primary_muscle']}' : cap('${x['muscle_group'] ?? ''}');
  final also = [for (final a in (x['also_works'] as List? ?? const [])) '${(a as Map)['muscle']}'];
  final renamed = '${(e['override'] as Map?)?['name'] ?? ''}';
  return [
    main,
    if (also.isNotEmpty) 'also ${also.join(', ')}',
    if (library && renamed.isNotEmpty && renamed != '${x['name']}') 'library: ${x['name']}',
  ].where((s) => s.isNotEmpty).join(' · ');
}

/// "90s", "2 min", "No rest" (`.pb-t` Rest column).
String restShort(Object? s) {
  final n = (s as num?)?.toInt() ?? 0;
  if (n == 0) return 'No rest';
  if (n >= 120 && n % 60 == 0) return '${n ~/ 60} min';
  return '${n}s';
}

/// Minutes for a day, the boards' estimate: each set ≈ 40 s of work (or the minutes in "30 min") + its rest.
int dayMinutes(List<Map> ex) {
  var s = 0;
  final circuits = <String>{};
  for (final e in ex) {
    final sets = (e['sets'] as num?)?.toInt() ?? 1;
    final m = RegExp(r'(\d+)\s*min').firstMatch('${e['reps']}');
    // a circuit's exercise rests "between exercises"; the rest between rounds counts once per circuit (tracker P)
    final c = (e['circuit'] as Map?) ?? const {};
    final key = '${c['key'] ?? ''}';
    final rest = key.isEmpty ? (e['rest_seconds'] as num?)?.toInt() ?? 0 : (c['rest_exercises'] as num?)?.toInt() ?? 0;
    s += sets * ((m != null ? int.parse(m.group(1)!) * 60 : 40) + rest);
    if (key.isNotEmpty && circuits.add(key)) s += sets * ((c['rest_rounds'] as num?)?.toInt() ?? 0);
  }
  final r = ((s / 300).round() * 5);
  return r < 5 ? 5 : r;
}

/// Day card line: "6 exercises · 35 min" / "Rest day" / "No exercises yet".
String daySummary(Map d) {
  final ex = [for (final e in (d['exercises'] as List?) ?? const []) e as Map];
  if (d['is_rest'] == true) {
    if (ex.isNotEmpty) return 'Rest · ${plural(ex.length, 'exercise')}'; // rest-day workout (Probid 1 Dec)
    return '${d['rest_note'] ?? ''}'.trim().isEmpty ? 'Rest day' : '${d['rest_note']}'.trim();
  }
  if (ex.isEmpty) return 'No exercises yet';
  return '${plural(ex.length, 'exercise')} · ${dayMinutes(ex)} min';
}

/// Day name to show: its name, else "Rest" / "Workout".
String dayTitle(Map d) {
  final n = '${d['name'] ?? ''}'.trim();
  if (n.isNotEmpty) return n;
  return d['is_rest'] == true ? 'Rest' : 'Workout';
}

/// Superset groups with only one row left stop being a superset (boards: "group me ek hi bache to superset khatam").
void cleanSupersets(List ex) {
  final counts = <String, int>{};
  for (final e in ex) {
    final g = '${(e as Map)['superset_group'] ?? ''}';
    if (g.isNotEmpty) counts[g] = (counts[g] ?? 0) + 1;
  }
  for (final e in ex) {
    final g = '${(e as Map)['superset_group'] ?? ''}';
    if (g.isNotEmpty && counts[g]! < 2) e['superset_group'] = '';
  }
}
