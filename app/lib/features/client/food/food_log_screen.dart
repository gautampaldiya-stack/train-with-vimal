import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../app/shell/back_nav.dart' show BackIntercept;
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/card.dart' show Divider1;
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../home/home_model.dart' show inNum, mealTime;
import '../train/train_parts.dart' show TwoTabs;
import '../train/train_history.dart' show histTile;
import 'food_model.dart';
import 'food_parts.dart';
import '../../../core/widgets/tooltip.dart';
import 'food_sheets.dart' show fdError;

/// Log food (boards `ClientFoodLog` phone and `ClientFoodLogWeb`, route `/food/log?meal=`): search the coach's
/// foods and yours, + adds one to the picked meal at once (through the outbox, so it works offline). Quick add
/// takes just the numbers; Create custom food saves one to My foods. Every number can be typed.
class FoodLogScreen extends StatefulWidget {
  const FoodLogScreen({super.key, this.meal, this.at, this.date, this.replace, this.replaceName});
  final String? meal;

  /// Replace (Probid 7 Dec 2026, `?replace=<meal item id>&rname=Curd`): the first food added takes that planned
  /// food's place; the server skips it in the same save.
  final int? replace;
  final String? replaceName;

  /// "Other time" (`?meal=Evening chai&at=16:30`): eaten outside the meal times.
  final String? at;

  /// `?date=` yesterday: foods go to yesterday's meals (Probid 2026-11-03). Anything else = today.
  final String? date;
  @override
  State<FoodLogScreen> createState() => _FoodLogScreenState();
}

/// A food from `me/foods/`: kcal and macros per 100 g, its units and the default serving.
class FdFood {
  FdFood(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get name => '${j['name']}';
  bool get mine => j['mine'] == true;
  List<double> get per100 => [for (final k in ['kcal', 'protein', 'carbs', 'fat']) _n(j[k]) ?? 0];
  /// A number from the API: a num, a decimal string ("40.00") or null.
  static double? _n(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

  List<({int id, String name, double grams})> get units => [
    for (final u in (j['units'] as List? ?? []))
      if (_n((u as Map)['id']) != null) (id: _n(u['id'])!.toInt(), name: '${u['name']}', grams: _n(u['grams']) ?? 0),
  ];

  /// The food's default serving unit; null = grams (a food with no units sends `{"id": null, "name": "g"}`).
  ({int id, String name, double grams})? get unit {
    final d = j['default_unit'] as Map?;
    final id = _n(d?['id']), g = _n(d?['grams']);
    return d == null || id == null || g == null || g <= 0 ? null : (id: id.toInt(), name: '${d['name']}', grams: g);
  }

  double get qty => _n(j['default_quantity']) ?? 1;

  /// Grams of [q] of [u] (null = grams).
  double grams(({int id, String name, double grams})? u, double q) => u == null ? q : q * u.grams;
  List<double> mac(double grams) => [for (final v in per100) v * grams / 100];
  double get defGrams => unit == null ? 100 : grams(unit, qty);
  String get defAmt => unit == null ? '100 g' : amtOf(unit!.name, qty);
  String get line {
    final m = mac(defGrams);
    return '$defAmt · ${inNum(m[0])} kcal · ${m[1].round()} g P';
  }
}

class _FoodLogScreenState extends State<FoodLogScreen> {
  final day = FoodController();
  final _q = TextEditingController();
  Timer? _debounce;
  String _tab = 'All';
  bool _all = false;
  String? _meal;
  int? _replace; // the planned food still to be replaced (cleared once the first food is sent)
  bool _off = false;

  /// Add to → Other time: the time it was eaten (today), and [_meal] is its name. Always off-plan.
  DateTime? _at;
  bool get _offNow => _off || _at != null;
  String _why = '';

  // The list
  final List<FdFood> _foods = [];
  int _count = 0, _page = 1, _seq = 0;
  bool _hasNext = false, _loading = true, _loadingMore = false;
  String? _error;
  int _libCount = 0; // "40 foods in Aman's library and yours"

  // Added while offline (not in the day view yet)
  final List<FEntry> _pending = [];

  /// Picked with + but not logged yet: Add N foods logs them all, back asks first (Probid 2026-10-30).
  final List<_Sel> _sel = [];

  // Quick add
  final _qa = [0.0, 0.0, 0.0, 0.0];
  static const _qaSteps = [25.0, 1.0, 1.0, 1.0];
  static const _qaLabels = ['Calories', 'Protein (g)', 'Carbs (g)', 'Fat (g)'];
  static const _qaNames = ['Calories', 'Protein', 'Carbs', 'Fat'];
  // (tint, dot, text) per Quick add number
  static List<(Color, Color, Color)> get _qaTint => [
    (AppColors.warmBg, AppColors.warm, AppColors.text2),
    (AppColors.accentSoft, AppColors.accent, AppColors.accentText),
    (AppColors.amberBg, AppColors.nvCarbs, AppColors.amberText),
    (AppColors.purpleBg, AppColors.nvFat, AppColors.purpleText),
  ];

  @override
  void initState() {
    super.initState();
    _meal = widget.meal;
    _replace = widget.replace;
    final hm = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(widget.at ?? '');
    if (hm != null) {
      final n = DateTime.now();
      final t = DateTime(n.year, n.month, n.day, int.parse(hm[1]!), int.parse(hm[2]!));
      _at = t.isAfter(n) ? n : t;
      _meal = (widget.meal ?? '').trim().isEmpty ? 'Other time' : widget.meal;
    }
    final on = DateTime.tryParse(widget.date ?? '');
    if (on != null && DateUtils0.same(on, day.today.subtract(const Duration(days: 1)))) day.startOn(on);
    day.addListener(_onDay);
    day.start();
    _search();
    Services.outbox.online.addListener(_onOnline);
  }

  /// Back online: a list that failed to load offline loads again.
  void _onOnline() {
    if (Services.outbox.online.value && _error != null && mounted) _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    day.removeListener(_onDay);
    Services.outbox.online.removeListener(_onOnline);
    day.dispose();
    _q.dispose();
    super.dispose();
  }

  void _onDay() {
    final d = day.data;
    if (d == null) return;
    // The server has caught up with the foods added offline.
    _pending.removeWhere((p) => d.log.any((e) => e.name == p.name && e.mealName == p.mealName && (e.time.difference(p.time).inSeconds).abs() < 120));
    if (mounted) setState(() {});
  }

  // ─────────────────────────────── No meal plan (Probid 2026-11-04)

  /// No plan: meals and their times come from the plan, so nothing can be added to a meal. She can look through
  /// the foods and create her own custom foods only.
  bool get _noPlan {
    final d = day.data;
    return d != null && (!d.hasPlan || d.meals.isEmpty);
  }

  bool _blockNoPlan() {
    if (!_noPlan) return false;
    showToast(context, 'Your plan is not created yet', sub: 'You can use this after it is created.', kind: ToastKind.info);
    return true;
  }

  // ─────────────────────────────── Meals

  List<String> get _mealNames {
    final ms = day.data?.meals ?? const <FMeal>[];
    if (ms.isEmpty) return const ['Breakfast', 'Lunch', 'Snack', 'Dinner'];
    return [for (final m in ms) m.name];
  }

  FMeal? _mealOf(String name) => day.data?.meals.where((m) => m.name == name).firstOrNull;

  String get meal {
    if (_at != null) return _meal ?? 'Other time';
    if (_meal != null && _mealNames.contains(_meal)) return _meal!;
    final ms = day.data?.meals ?? const <FMeal>[];
    // the first meal still open; else the last one (Probid 7 Dec 2026: any meal, any time)
    final open = ms.where((m) => m.open).firstOrNull ?? ms.lastOrNull;
    return open?.name ?? (ms.isNotEmpty ? ms.first.name : (_meal ?? 'Snack'));
  }

  /// Foods added to [name] today outside the plan's own rows.
  /// With [other] the "Other time" entries of that name, otherwise the ones added to the meal [name].
  List<FEntry> _added(String name, {bool? other}) {
    final o = other ?? (_at != null && name == meal);
    return [
      for (final e in day.data?.log ?? const <FEntry>[])
        if (e.mealName == name && e.otherTime == o && !(e.fromPlan && e.meal != null)) e,
      for (final e in _pending)
        if (e.mealName == name && e.otherTime == o) e,
    ];
  }

  // ─────────────────────────────── Search

  void _onQuery(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _all = false;
      _search();
    });
    setState(() {});
  }

  void _setQuery(String q) {
    _q.text = q;
    _q.selection = TextSelection.collapsed(offset: q.length);
    _all = false;
    _search();
  }

  Future<void> _search({bool more = false}) async {
    final n = ++_seq;
    final q = _q.text.trim();
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      if (_tab == 'Recent') {
        final r = await Services.api.get<List<dynamic>>('me/foods/recent/');
        if (n != _seq) return;
        final all = [for (final x in r) FdFood((x as Map).cast<String, dynamic>())];
        final hits = q.isEmpty ? all : all.where((f) => f.name.toLowerCase().contains(q.toLowerCase())).toList();
        _foods
          ..clear()
          ..addAll(hits);
        _count = hits.length;
        _hasNext = false;
      } else {
        final page = more ? _page + 1 : 1;
        final r = await Services.api.get<Map<String, dynamic>>('me/foods/', query: {
          if (q.isNotEmpty) 'search': q,
          if (_tab == 'My foods') 'group': 'mine',
          'page': page,
        });
        if (n != _seq) return;
        final list = [for (final x in (r['results'] as List? ?? [])) FdFood((x as Map).cast<String, dynamic>())];
        if (!more) _foods.clear();
        _foods.addAll(list);
        _page = page;
        _count = (r['count'] as num?)?.toInt() ?? _foods.length;
        _hasNext = r['next'] != null;
        if (_tab == 'All' && q.isEmpty) _libCount = _count;
      }
      _error = null;
    } on ApiError catch (e) {
      if (n != _seq) return;
      _error = e.offline ? 'You are offline. Search works again once you are back online. Quick add works now.' : e.message;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  // ─────────────────────────────── Writes

  Future<FEntry?> _log(Map<String, dynamic> body, {required String title, required String sub, bool quiet = false}) async {
    final m = meal;
    final at = _at;
    final full = {
      'meal_name': m,
      'off_plan': _offNow,
      'reason': _offNow ? _why : '',
      'date': ymd(day.day),
      if (at != null) ...{'other_time': true, 'logged_at': at.toUtc().toIso8601String()},
      ...body,
    };
    final rep = _at == null ? _replace : null;
    if (rep != null) full['replaces'] = rep;
    try {
      final send = {...full}..removeWhere((k, _) => k.startsWith('_'));
      // what the Food page shows for it while it waits offline (the server ignores it)
      send['preview'] = {
        'name': body['name'] ?? title.replaceFirst(RegExp(r' added to .*$'), ''),
        'quantity': body['quantity'] ?? 1,
        'unit': body['unit_name'] ?? 'serving',
        'kcal': body['_kcal'] ?? body['kcal'] ?? 0,
        'protein': body['_protein'] ?? body['protein'] ?? 0,
        'carbs': body['_carbs'] ?? body['carbs'] ?? 0,
        'fat': body['_fat'] ?? body['fat'] ?? 0,
        'source': _offNow ? 'off_plan' : 'quick_add',
        if (rep != null) 'swapped_from': widget.replaceName ?? '',
      };
      final r = await Services.outbox.enqueue('POST', 'me/food-log/', send, tag: 'food:log:add');
      if (rep != null) _replace = null; // sent (or saved offline): the next foods are just added
      if (!mounted) return null;
      FEntry? added;
      if (r is Map) {
        final j = r.cast<String, dynamic>();
        added = FEntry({...j, 'time': j['logged_at'], 'unit': j['unit_name']});
      } else {
        // Offline: show it now, it is sent when the phone is back online.
        added = FEntry({
          'id': 'local-${DateTime.now().microsecondsSinceEpoch}',
          'time': (at ?? DateTime.now()).toUtc().toIso8601String(),
          'other_time': at != null,
          'meal_name': m,
          'name': body['name'] ?? title.replaceFirst(RegExp(r' added to .*$'), ''),
          'quantity': body['quantity'] ?? 1,
          'unit': body['unit_name'] ?? 'serving',
          'kcal': body['_kcal'] ?? body['kcal'] ?? 0,
          'protein': body['_protein'] ?? body['protein'] ?? 0,
          'carbs': 0,
          'fat': 0,
          'source': _offNow ? 'off_plan' : 'quick_add',
          'reason': _offNow ? _why : '',
          'food': body['food'],
          if (rep != null) 'swapped_from': widget.replaceName ?? '',
        });
        _pending.add(added);
      }
      setState(() {});
      final e = added;
      if (quiet) return e;
      showToast(context, title, sub: sub, kind: ToastKind.ok, action: 'Undo', onAction: () => _remove(e, toast: false));
      await day.load();
      return e;
    } on ApiError catch (e) {
      if (mounted) fdError(context, e);
      if (quiet) rethrow;
      return null;
    }
  }

  /// Add N foods: logs every picked food into [meal] at once, then back to the meal plan.
  Future<void> _addSelected() async {
    if (_sel.isEmpty) return;
    final m = meal, picks = [..._sel];
    // a meal already logged: ask before adding to it (Probid 2026-11-03)
    if (_at == null && (_mealOf(m)?.logged ?? false)) {
      final n = picks.length, k = picks.fold(0, (a, x) => a + x.kcal);
      final ok = await confirmAction(context,
          title: '$m is already logged',
          body: 'Add ${n == 1 ? picks.first.name : '$n foods'} to it? +${inNum(k)} kcal will count${DateUtils0.same(day.day, day.today) ? ' today' : ''}.',
          confirm: 'Add to $m',
          icon: AppIcons.plus);
      if (!ok || !mounted) return;
    }
    final done = <FEntry>[];
    try {
      for (final x in picks) {
        final e = await _log(x.body, title: x.name, sub: '', quiet: true);
        if (e != null) done.add(e);
        _sel.remove(x);
      }
    } on ApiError {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted) return;
    final k = picks.fold(0, (a, x) => a + x.kcal);
    setState(() {});
    final replaced = widget.replace != null && _replace == null ? widget.replaceName : null;
    showToast(context, replaced != null ? '$replaced replaced with ${picks.length == 1 ? picks.first.name : '${picks.length} foods'}' : (picks.length == 1 ? '${picks.first.name} added to $m' : '${picks.length} foods added to $m'),
        sub: '+${inNum(k)} kcal${_offNow ? ' · marked off-plan' : ''}', kind: ToastKind.ok, action: 'Undo', onAction: () {
      for (final e in done) {
        _remove(e, toast: false);
      }
    });
    await day.load();
    if (mounted) context.go('/food');
  }

  /// Back from Log food: with foods picked but not added, ask first.
  Future<bool> _leave() async {
    if (_sel.isEmpty) {
      context.go('/food');
      return true;
    }
    final n = _sel.length, m = meal;
    final go = await showAppSheet<String>(
      context,
      title: 'Add ${n == 1 ? _sel.first.name : '$n selected foods'} to $m?',
      sub: 'You picked ${n == 1 ? 'it' : 'them'} but did not add ${n == 1 ? 'it' : 'them'} yet · +${inNum(_sel.fold(0, (a, x) => a + x.kcal))} kcal',
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        CaButton('Add to $m', small: true, icon: AppIcons.check, onPressed: () => Navigator.of(ctx).pop('add')),
        Row(spacing: 8, children: [
          Expanded(child: CaButton('Cancel', small: true, kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop())),
          Expanded(child: CaButton('Discard', small: true, kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop('discard'))),
        ]),
      ]),
    );
    if (!mounted) return true;
    if (go == 'add') {
      await _addSelected();
    } else if (go == 'discard') {
      setState(_sel.clear);
      context.go('/food');
    }
    return true;
  }

  Future<void> _remove(FEntry e, {bool toast = true}) async {
    _pending.remove(e);
    day.data?.log.remove(e);
    setState(() {});
    if (!e.id.startsWith('local-')) {
      try {
        await Services.outbox.enqueue('DELETE', 'me/food-log/${e.id}/', {}, tag: 'food:log:remove');
      } on ApiError {
        // Already gone.
      }
    }
    if (toast && mounted) {
      showToast(context, '${e.name} removed', sub: 'Taken out of ${e.mealName}', kind: ToastKind.del, action: 'Undo', onAction: () {
        Services.outbox.enqueue('POST', 'me/food-log/', {...e.again(), 'date': ymd(day.day)}, tag: 'food:log:add').then((_) => day.load(), onError: (_) {});
      });
    }
    await day.load();
  }

  void _add(FdFood f, {({int id, String name, double grams})? unit, double? qty, bool useDefault = true}) {
    if (_blockNoPlan()) return;
    final u = useDefault ? f.unit : unit;
    final q = useDefault ? (f.unit == null ? 100.0 : f.qty) : qty!;
    final g = f.grams(u, q);
    final m = f.mac(g);
    final amt = u == null ? amtOf('g', q) : amtOf(u.name, q);
    setState(() {
      _sel.removeWhere((x) => x.food == f.id);
      _sel.add(_Sel(
        name: f.name,
        line: '$amt · ${m[1].round()} g protein',
        kcal: m[0].round(),
        food: f.id,
        body: {'food': f.id, 'quantity': q, if (u != null) 'unit': u.id, 'name': f.name, '_kcal': m[0].round(), '_protein': m[1], 'unit_name': u?.name ?? 'g'},
      ));
    });
  }

  /// My foods → hold a food → Delete. It leaves My foods and search; days it was logged on keep it (each entry has
  /// its own copy). Undo brings it back.
  Future<void> _deleteMine(FdFood f) async {
    final ok = await confirmAction(context,
        title: 'Delete this food?',
        body: '${f.name} is removed from My foods. Days you already logged it on stay as they are.',
        confirm: 'Delete',
        danger: true,
        icon: AppIcons.trash);
    if (!ok || !mounted) return;
    try {
      await Services.api.delete('me/foods/${f.id}/');
      if (!mounted) return;
      setState(() {
        _sel.removeWhere((x) => x.food == f.id);
        _foods.removeWhere((x) => x.id == f.id);
        _count = (_count - 1).clamp(0, 1 << 30);
      });
      showToast(context, 'Food deleted', sub: f.name, kind: ToastKind.ok, action: 'Undo', onAction: () async {
        try {
          await Services.api.post('me/foods/${f.id}/restore/', {});
          if (mounted) _search();
        } on ApiError catch (e) {
          if (mounted) fdError(context, e);
        }
      });
    } on ApiError catch (e) {
      if (mounted) fdError(context, e);
    }
  }

  void _toggle(FdFood f) {
    if (_blockNoPlan()) return;
    if (_sel.any((x) => x.food == f.id)) {
      setState(() => _sel.removeWhere((x) => x.food == f.id));
      return;
    }
    final has = _added(meal).where((e) => '${e.j['food']}' == f.id).lastOrNull;
    if (has != null) {
      _remove(has);
    } else {
      _add(f);
    }
  }

  void _quickAdd() {
    if (_blockNoPlan()) return;
    if (_qa[0] <= 0) {
      showToast(context, 'Enter the calories first', sub: 'Protein, carbs and fat are optional', kind: ToastKind.warn);
      return;
    }
    final v = [..._qa];
    setState(() {
      _sel.add(_Sel(
        name: 'Quick add',
        line: 'Your numbers · ${v[1].round()} g protein',
        kcal: v[0].round(),
        body: {'name': 'Quick add', 'kcal': v[0].round(), 'protein': v[1], 'carbs': v[2], 'fat': v[3]},
      ));
      _qa.setAll(0, [0, 0, 0, 0]);
    });
  }

  // ─────────────────────────────── Build

  @override
  Widget build(BuildContext context) => BackIntercept(
    onBack: () {
      if (_sel.isEmpty) return false;
      _leave();
      return true;
    },
    // /food/log sits on top of /food in the router, so the phone's back pops this page itself: ask here too.
    child: PopScope(
      canPop: _sel.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: context.isPhone ? _phone() : _web(),
    ),
  );

  /// Picked foods: one tap adds them all to the meal.
  Widget _addBtn() {
    final k = _sel.fold(0, (a, x) => a + x.kcal);
    return CaButton('Add ${_sel.length == 1 ? '1 food' : '${_sel.length} foods'} to $meal · +${inNum(k)} kcal', icon: AppIcons.check, onPressed: _addSelected);
  }

  Widget _phone() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: _top()),
    Expanded(child: _phoneScroll()),
    if (_sel.isNotEmpty)
      Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(color: AppColors.white, border: Border(top: BorderSide(color: AppColors.line))),
        child: _addBtn(),
      ),
  ]);

  Widget _phoneScroll() => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(0, 4, 0, 20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      // What she added and Quick add first, the food list last, so Show all only grows the end of the page
      // (Probid 2026-10-30). The header above stays put.
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _addedCard()),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _exCard()),
      _foodSection(),
    ]),
  );

  /// Phone: the foods as one white section from edge to edge (Probid 19 Nov): its own header (what the list is,
  /// how many), the search box and the tabs inside it, then the rows.
  Widget _foodSection() {
    final q = _q.text.trim();
    final (title, cnt) = _listTitle();
    return Container(
      decoration: BoxDecoration(color: AppColors.white, border: Border.symmetric(horizontal: BorderSide(color: AppColors.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            Row(spacing: 12, children: [
              histTile(AppIcons.bowl, bg: AppColors.okBg, fg: AppColors.okText, size: 38),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                  Text(title, style: AppText.s(16.5, W.w8)),
                  CutText(cnt, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                ]),
              ),
            ]),
            Container(
              height: 44,
              padding: const EdgeInsets.only(left: 12, right: 6),
              // white with a line: the grey fill read as see-through on the white section (Probid 19 Nov)
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line2),
                boxShadow: AppShadows.tab,
              ),
              child: Row(spacing: 8, children: [
                AppIcon(AppIcons.search, size: 17, color: AppColors.text2),
                Expanded(child: _searchField()),
                if (q.isNotEmpty) CaIconBtn(AppIcons.close, tooltip: 'Clear search', onTap: () => _setQuery('')),
              ]),
            ),
            TwoTabs(
              labels: const ['All', 'Recent', 'My foods'],
              index: const ['All', 'Recent', 'My foods'].indexOf(_tab),
              onPick: _pickTab,
              solid: true,
            ),
          ]),
        ),
        CaSwipe(index: const ['All', 'Recent', 'My foods'].indexOf(_tab), count: 3, onPick: _pickTab, child: _listCard(bare: true)),
      ]),
    );
  }

  Widget _searchField() => TextField(
        controller: _q,
        autofocus: !context.isPhone,
        onChanged: _onQuery,
        textInputAction: TextInputAction.search,
        style: AppText.s(13.5, W.w6),
        cursorColor: AppColors.accent,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: 'Search food, e.g. paneer, dal, roti',
          hintStyle: AppText.s(13.5, W.w4, color: AppColors.muted),
        ),
      );

  /// What the food list is showing, and a line under it.
  (String, String) _listTitle() {
    final q = _q.text.trim();
    final coach = day.data?.coach ?? 'your coach';
    final String cnt;
    if (q.isNotEmpty) {
      cnt = '$_count ${_count == 1 ? 'result' : 'results'} for “$q”';
    } else if (_tab == 'Recent') {
      cnt = 'Foods you logged lately';
    } else if (_tab == 'My foods') {
      cnt = 'Foods you created';
    } else {
      cnt = '${_libCount > 0 ? _libCount : _count} foods in $coach’s library and yours';
    }
    final title = q.isNotEmpty ? 'Search results' : switch (_tab) { 'Recent' => 'Recent foods', 'My foods' => 'My foods', _ => 'All foods' };
    return (title, cnt);
  }

  /// Web: the header, search and tabs stay put; only the food list (and the right column) scroll.
  Widget _web() => CaWeb(
    web: true,
    child: LayoutBuilder(builder: (context, page) {
      final inner = (page.maxWidth - 64).clamp(0.0, 1080.0);
      final two = inner >= 720 && page.maxHeight >= 520;
      Widget frame(Widget child, {double bottom = 72}) => Padding(
        padding: EdgeInsets.fromLTRB(32, 32, 32, bottom),
        child: Align(alignment: Alignment.topCenter, child: SizedBox(width: inner, child: child)),
      );
      if (!two) {
        return CaPinned(
          web: true,
          head: _top(),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(32, 4, 32, 72),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: inner,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  _addedCard(),
                  _exCard(),
                  ..._searchPart(),
                ]),
              ),
            ),
          ),
        );
      }
      return frame(
        bottom: 24,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _top(),
          const SizedBox(height: 16),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
              Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: _searchPart(scroll: true))),
              Expanded(
                flex: 2,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [_addedCard(), _exCard()]),
                ),
              ),
            ]),
          ),
        ]),
      );
    }),
  );

  void _pickTab(int i) {
    _tab = const ['All', 'Recent', 'My foods'][i];
    _all = false;
    _search();
  }

  Widget _top() => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
    Padding(padding: const EdgeInsets.only(top: 2), child: CaBackBtn(tooltip: 'Back to meal plan', onTap: _leave)),
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(DateUtils0.same(day.day, day.today) ? 'Log food' : 'Log food · yesterday, ${fdDay(day.day)}', style: AppText.s(12, W.w6, color: AppColors.muted)),
        Builder(
          builder: (bc) => Semantics(
            button: true,
            label: 'Change the meal',
            child: Hover(
              onTap: () => _mealMenu(bc),
              builder: (_, h, _) => Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                Flexible(child: CutText(_noPlan ? 'No meal plan yet' : 'Add to $meal', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(20, W.w8, color: _noPlan ? AppColors.muted : (h ? AppColors.accentText : AppColors.text)))),
                if (!_noPlan) AppIcon(AppIcons.chevronDown, size: 16, color: AppColors.muted),
              ]),
            ),
          ),
        ),
        if (_replace != null && (widget.replaceName ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
              AppIcon(AppIcons.swap, size: 13, color: AppColors.accentText),
              Flexible(child: CutText('Replacing ${widget.replaceName} · it will be skipped', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w6, color: AppColors.accentText))),
            ]),
          ),
        if (_at != null)
          Hover(
            onTap: _otherSheet,
            builder: (_, h, _) => Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
              AppIcon(AppIcons.clock, size: 13, color: h ? AppColors.accentText : AppColors.muted),
              Text('Other time · ${fdClock(_at!)} · off-plan', style: AppText.s(12, W.w6, color: h ? AppColors.accentText : AppColors.muted)),
            ]),
          ),
      ]),
    ),
  ]);

  String _mealSub(String name) {
    final add = _added(name, other: false);
    if (add.isNotEmpty) return '${inNum(add.fold(0, (a, e) => a + e.kcal))} kcal added now';
    final m = _mealOf(name);
    return m == null ? 'Nothing added yet' : 'Plan: ${m.foods}';
  }

  Future<void> _mealMenu(BuildContext anchor) async {
    if (_blockNoPlan()) return;
    final names = _mealNames;
    String label(String n) {
      final m = _mealOf(n);
      return m == null ? n : '$n · ${mealTime(m.timeRaw)}';
    }

    if (anchor.isPhone) {
      await showAppSheet(
        context,
        title: 'Add to',
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, n) in names.indexed) _mealItem(ctx, label(n), _mealSub(n), _at == null && n == meal, first: i == 0, () => _pickMeal(n)),
          _mealItem(ctx, 'Other time', _otherSub, _at != null, icon: AppIcons.clock, _otherSheet),
        ]),
      );
      return;
    }
    final box = anchor.findRenderObject() as RenderBox;
    final overlay = Overlay.of(anchor).context.findRenderObject() as RenderBox;
    final at = box.localToGlobal(Offset.zero, ancestor: overlay);
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'menu',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 90),
      transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (ctx, _, _) => Stack(children: [
        Positioned(
          left: at.dx.clamp(8, overlay.size.width - 308),
          top: at.dy + box.size.height + 6,
          width: 300,
          child: Material(
            color: Colors.transparent,
            child: CaWeb(
              web: true,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: AppColors.card, borderRadius: AppRadius.all(AppRadius.menu), border: Border.all(color: AppColors.line), boxShadow: AppShadows.menu),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                    child: Text('ADD TO', style: AppText.s(11, W.w7, color: AppColors.muted, ls: .55)),
                  ),
                  for (final n in names) _mealItem(ctx, label(n), _mealSub(n), _at == null && n == meal, menu: true, () => _pickMeal(n)),
                  const Divider1(),
                  _mealItem(ctx, 'Other time', _otherSub, _at != null, menu: true, icon: AppIcons.clock, _otherSheet),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  void _pickMeal(String n) {
    _setMeal(n);
  }

  void _setMeal(String n) => setState(() {
    _meal = n;
    _at = null;
  });

  String get _otherSub => _at != null ? '${fdClock(_at!)} · straight to your food log · off-plan' : 'Ate outside your meal times? Pick when';

  /// Add to → Other time: a name and the time it was eaten (today, not later than now).
  void _otherSheet() {
    if (_blockNoPlan()) return;
    final now = DateTime.now();
    final name = TextEditingController(text: _at != null ? meal : '');
    final at = ValueNotifier<DateTime>(_at ?? now.subtract(Duration(minutes: now.minute % 5)));
    final valid = ValueNotifier<bool>(true);
    final dayStart = DateTime(now.year, now.month, now.day);
    void set(DateTime t) {
      valid.value = true; // a quick pick refills the boxes
      at.value = t.isAfter(DateTime.now()) ? DateTime.now() : (t.isBefore(dayStart) ? dayStart : t);
    }
    // the clock is read at the tap, not when the sheet opened: "Now" is the real current time (Probid 2026-11-03)
    Widget quick(String l, int ago) {
      final on = (at.value.difference(DateTime.now().subtract(Duration(minutes: ago))).inMinutes).abs() < 1;
      return FdChip(l, height: 30, on: on, onTap: () => set(DateTime.now().subtract(Duration(minutes: ago))));
    }

    showAppSheet(
      context,
      listen: Listenable.merge([at, valid]),
      owns: [name, at, valid],
      title: 'Other time',
      sub: 'Ate outside your meal times? It goes straight to your food log at this time, marked off-plan.',
      webWidth: 440,
      footerStretch: true,
      builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        CaField(label: 'Name', controller: name, hint: 'e.g. Evening chai', autofocus: true, action: TextInputAction.done),
        Text('Time', style: AppText.s(13, W.w6)),
        FdTimeInput(value: at.value, onChanged: (t) => at.value = t, onValid: (v) => valid.value = v),
        if (at.value.isAfter(DateTime.now()))
          Text('That time has not come yet. Pick a time up to now.', textAlign: TextAlign.center, style: AppText.s(12.5, W.w6, color: AppColors.badText)),
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          quick('Now', 0),
          quick('30 min ago', 30),
          quick('1 h ago', 60),
          quick('2 h ago', 120),
        ]),
        fdCap('Today only. Add foods from the library, Quick add or My foods; your coach sees them at this time.'),
      ]),
      footer: (ctx) => [
        Row(spacing: 8, children: [
          Expanded(child: CaButton('Cancel', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop())),
          Expanded(
            // on only for a full, real time that is not later than now (Probid 2026-11-03)
            child: CaButton('Use this time', icon: AppIcons.check, onPressed: !valid.value || at.value.isAfter(DateTime.now()) ? null : () {
              Navigator.of(ctx).pop();
              final n = name.text.trim();
              setState(() {
                _at = at.value;
                _meal = n.isEmpty ? 'Other time' : n;
              });
              showToast(context, 'Adding to ${_meal!} · ${fdClock(at.value)}', sub: 'Tap + on a food, then Add', kind: ToastKind.info);
            }),
          ),
        ]),
      ],
    );
  }

  Widget _mealItem(BuildContext ctx, String title, String sub, bool on, VoidCallback pick, {bool menu = false, bool first = false, AppIconData? icon}) => Semantics(
    button: true,
    selected: on,
    child: Hover(
      onTap: () {
        Navigator.of(ctx).pop();
        pick();
      },
      builder: (_, h, _) => Container(
        padding: EdgeInsets.symmetric(horizontal: menu ? 10 : 4, vertical: menu ? 7 : 10),
        decoration: BoxDecoration(
          color: menu && h ? AppColors.sub : null,
          borderRadius: menu ? AppRadius.all(AppRadius.item) : null,
          border: menu || first ? null : Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(spacing: 10, children: [
          if (icon != null) AppIcon(icon, size: 16, color: on ? AppColors.accent : AppColors.text2),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.s(menu ? 13.5 : 14.5, on ? W.w7 : W.w6)),
              CutText(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w5, color: AppColors.muted)),
            ]),
          ),
          if (on) AppIcon(AppIcons.check, size: 15, color: AppColors.accent, stroke: 2.2),
        ]),
      ),
    ),
  );

  // ─────────────────────────────── Search, tabs, list

  List<Widget> _searchPart({bool scroll = false}) {
    final q = _q.text.trim();
    return [
      Container(
        height: 44,
        padding: const EdgeInsets.only(left: 12, right: 6),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
        child: Row(spacing: 8, children: [
          AppIcon(AppIcons.search, size: 17, color: AppColors.muted),
          Expanded(
            child: TextField(
              controller: _q,
              autofocus: !context.isPhone,
              onChanged: _onQuery,
              textInputAction: TextInputAction.search,
              style: AppText.s(13.5, W.w6),
              cursorColor: AppColors.accent,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search food, e.g. paneer, dal, roti',
                hintStyle: AppText.s(13.5, W.w4, color: AppColors.muted),
              ),
            ),
          ),
          if (q.isNotEmpty) CaIconBtn(AppIcons.close, tooltip: 'Clear search', onTap: () => _setQuery('')),
        ]),
      ),
      // no "Try" suggestion chips under the search (Probid 2026-11-03)
      TwoTabs(
        labels: const ['All', 'Recent', 'My foods'],
        index: const ['All', 'Recent', 'My foods'].indexOf(_tab),
        onPick: _pickTab,
      ),
      // a flick left / right moves between the tabs (Probid 18 Nov)
      if (scroll)
        Flexible(child: CaSwipe(index: const ['All', 'Recent', 'My foods'].indexOf(_tab), count: 3, onPick: _pickTab, child: _listCard(scroll: true)))
      else
        CaSwipe(index: const ['All', 'Recent', 'My foods'].indexOf(_tab), count: 3, onPick: _pickTab, child: _listCard()),
    ];
  }

  Widget _listCard({bool scroll = false, bool bare = false}) {
    final q = _q.text.trim();
    final coach = day.data?.coach ?? 'your coach';
    final String cnt;
    if (q.isNotEmpty) {
      cnt = '$_count ${_count == 1 ? 'result' : 'results'} for “$q”';
    } else if (_tab == 'Recent') {
      cnt = 'Foods you logged lately';
    } else if (_tab == 'My foods') {
      cnt = 'Foods you created';
    } else {
      cnt = '${_libCount > 0 ? _libCount : _count} foods in $coach’s library and yours';
    }
    // In the scrolling web list every loaded food shows; elsewhere the first 8, then Show all.
    final showAll = scroll || _all || q.isNotEmpty;
    final rows = showAll ? _foods : _foods.take(8).toList();
    final added = _added(meal);
    final body = <Widget>[
        if (_loading && _foods.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent))),
          )
        else if (_error != null)
          Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_error!, textAlign: TextAlign.center, style: AppText.s(13, W.w4, color: AppColors.muted)))
        else if (_foods.isEmpty)
          q.isNotEmpty
              ? CaEmpty(icon: AppIcons.search, title: 'Nothing found for "$q"', sub: 'Check the spelling, or use Quick add or create a custom food.')
              : _tab == 'My foods'
                  ? const CaEmpty(icon: AppIcons.food, title: 'No foods of your own yet', sub: 'Foods you create show up here, ready to log again.')
                  : _tab == 'Recent'
                      ? const CaEmpty(icon: AppIcons.clock, title: 'Nothing logged recently', sub: 'Foods you log show up here, so you can add them again in one tap.')
                      : const CaEmpty(icon: AppIcons.food, title: 'No foods here yet', sub: 'Search above to find a food.')
        else
          for (final f in rows) _foodRow(f, _sel.any((x) => x.food == f.id) || added.any((e) => '${e.j['food']}' == f.id)),
        if (!showAll && _count > 8 && _error == null)
          _more('Show all $_count foods', () => setState(() => _all = true))
        else if (showAll && _hasNext && _error == null)
          _more(_loadingMore ? 'Loading…' : 'Show more foods', _loadingMore ? null : () => _search(more: true)),
    ];
    // Header: what the list is, with the count beside it, on a light band with a line under it (Probid 2026-11-03).
    final title = q.isNotEmpty ? 'Search results' : switch (_tab) { 'Recent' => 'Recent foods', 'My foods' => 'My foods', _ => 'All foods' };
    final head = Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
      decoration: BoxDecoration(color: AppColors.sub, border: Border(bottom: BorderSide(color: AppColors.line))),
      child: Row(spacing: 8, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
            Text(title, style: AppText.s(14, W.w8)),
            CutText(cnt, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w5, color: AppColors.muted)),
          ]),
        ),
        if (!_loading && _error == null && _count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: AppColors.line)),
            child: Text('${_libCount > 0 && q.isEmpty && _tab != 'Recent' && _tab != 'My foods' ? _libCount : _count}', style: AppText.s(11.5, W.w8, color: AppColors.text2)),
          ),
      ]),
    );
    // Rows sit 14 from the left and 14 from the right; a scrolling list keeps its own 12 gutter for the scrollbar.
    Widget rowsOf(double right) => Padding(
      padding: EdgeInsets.fromLTRB(14, 0, right, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
    );
    // phone: only the rows, 16 from the edges, with a line above the first (the section has the header)
    if (bare) {
      return Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
      );
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: scroll
          ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              head,
              Flexible(
                child: SingleChildScrollView(
                  key: PageStorageKey('fl-$_tab'),
                  child: rowsOf(14 + 12),
                ),
              ),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, rowsOf(14)]),
    );
  }

  Widget _more(String label, VoidCallback? onTap) => Hover(
    onTap: onTap,
    builder: (_, h, _) => Container(
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
      child: Text(label, style: AppText.s(13, W.w7, color: h ? AppColors.accentHover : AppColors.accentText)),
    ),
  );

  Widget _foodRow(FdFood f, bool on) => Container(
    // every row the same height, a line between rows (not above the first: the header has one)
    constraints: const BoxConstraints(minHeight: 58),
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(border: identical(f, _foods.firstOrNull) ? null : Border(top: BorderSide(color: AppColors.line))),
    child: Row(spacing: 12, children: [
      histTile(f.mine ? AppIcons.person : AppIcons.bowl, bg: f.mine ? AppColors.purpleBg : AppColors.sub, fg: f.mine ? AppColors.purpleText : AppColors.text2, size: 36),
      Expanded(
        child: Semantics(
          button: true,
          label: 'Pick the amount of ${f.name}',
          child: Hover(
            onTap: () => _portion(f),
            // the client's own food: hold it (or right-click) to delete it (Probid 2026-11-04)
            builder: (_, h, _) => GestureDetector(
              onLongPress: f.mine ? () => _deleteMine(f) : null,
              onSecondaryTap: f.mine ? () => _deleteMine(f) : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Row(children: [
                Flexible(child: CutText(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(14, W.w7, color: h ? AppColors.accentText : AppColors.text))),
                if (f.mine) fdTag('Mine'),
              ]),
              Text(f.line, style: AppText.s(12, W.w4, color: AppColors.muted)),
            ]),
            ),
          ),
        ),
      ),
      Semantics(
        button: true,
        label: on ? 'Remove ${f.name}' : 'Add ${f.name}',
        child: Hover(
          onTap: () => _toggle(f),
          builder: (_, h, _) => AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.okSolid : (h ? AppColors.accentSoft : AppColors.white),
              shape: BoxShape.circle,
              border: Border.all(color: on ? AppColors.okSolid : (h ? AppColors.accent : AppColors.line)),
            ),
            child: AppIcon(on ? AppIcons.check : AppIcons.plus, size: 16, color: on ? AppColors.onAccent : AppColors.accent, stroke: on ? 2.6 : 1.8),
          ),
        ),
      ),
    ]),
  );

  // ─────────────────────────────── Added to the meal

  Widget _addedCard() {
    final m = meal, pm = _mealOf(m);
    final add = _added(m);
    final k = add.fold(0, (a, e) => a + e.kcal);
    // Probid 19 Nov: nicer cards, a coloured tile and the meal like the Food page
    return ChCardLite(gap: 10, children: [
      Row(spacing: 12, children: [
        histTile(add.isEmpty ? AppIcons.food : AppIcons.checkCircle,
            bg: add.isEmpty ? AppColors.tnBlueBg : AppColors.okBg, fg: add.isEmpty ? AppColors.accent : AppColors.okText, size: 38),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
            Text(pm == null ? m : '$m · ${mealTime(pm.timeRaw)}', style: AppText.s(15.5, W.w8)),
            if (pm != null) Text('Plan: ${pm.foods} · ${inNum(pm.kcal)} kcal', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
          ]),
        ),
        if (add.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(8)),
            child: Text('+${inNum(k)} kcal', style: AppText.s(12.5, W.w8, color: AppColors.accentText, tabular: true)),
          ),
      ]),
      if (_sel.isNotEmpty) ...[
        _addedHead('Picked · not added yet', _sel.length, _sel.fold(0, (a, x) => a + x.kcal), AppColors.accentText),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final x in _sel) _addedRow(x.name, x.line, x.kcal, () => setState(() => _sel.remove(x)), picked: true),
        ]),
        if (!context.isPhone) _addBtn(),
      ],
      if (add.isEmpty && _sel.isEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(12)),
          child: Row(spacing: 8, children: [
            AppIcon(AppIcons.plus, size: 15, color: AppColors.muted),
            Expanded(child: Text('Nothing added yet. Tap + on a food below.', style: AppText.s(13, W.w5, color: AppColors.text2))),
          ]),
        )
      else if (add.isNotEmpty) ...[
        if (_sel.isNotEmpty) _addedHead('Added to $m', add.length, k, AppColors.okText),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final e in add)
            _addedRow(e.name, '${e.amount} · ${e.protein.round()} g protein${e.reason.isEmpty ? '' : ' · ${e.reason}'}', e.kcal, () => _remove(e),
                offPlan: e.source == 'off_plan'),
        ]),
        if (_sel.isEmpty) CaButton('Done · back to meal plan', onPressed: () => context.go('/food')),
      ],
    ]);
  }

  /// Heading of a group in the added card: name, how many, their kcal.
  Widget _addedHead(String t, int n, int kcal, Color ink) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(spacing: 8, children: [
          Expanded(child: Text('${t.toUpperCase()} · $n', style: AppText.s(11, W.w8, color: ink, ls: .55))),
          Text('${inNum(kcal)} kcal', style: AppText.s(11.5, W.w8, color: ink)),
        ]),
      );

  /// One food in the added card (Probid B13): every row the same height, name (and Off-plan) over the amount
  /// and protein, kcal in one column on the right, a small remove button.
  Widget _addedRow(String name, String sub, int kcal, VoidCallback remove, {bool offPlan = false, bool picked = false}) => Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: Row(spacing: 10, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 2, children: [
              Row(spacing: 6, children: [
                Flexible(child: CutText(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w7))),
                if (offPlan) fdTag('Off-plan', amber: true),
              ]),
              CutText(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w4, color: AppColors.muted)),
            ]),
          ),
          Text('${inNum(kcal)} kcal', style: AppText.s(13, W.w8, tabular: true, color: picked ? AppColors.accentText : AppColors.text)),
          CaIconBtn(AppIcons.close, size: 30, tooltip: 'Remove', onTap: remove),
        ]),
      );

  // ─────────────────────────────── Can't find the exact food?

  /// Quick add (Probid 19 Nov: this card on its own, nicer): a warm header band with its tile, the four tinted
  /// numbers, Off-plan as a soft switch row, then the two buttons.
  Widget _exCard() => Container(
    clipBehavior: Clip.antiAlias,
    // the line is drawn on top, so the header band never covers the rounded corners (Probid 19 Nov)
    decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(16)),
    foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        // white header too (Probid 19 Nov: white, not pink); the tile keeps the colour
        color: AppColors.white,
        child: Row(spacing: 12, children: [
          histTile(AppIcons.bolt, bg: AppColors.warmBg, fg: AppColors.warm, size: 38),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text('Quick add', style: AppText.s(15.5, W.w8)),
              Text('Can’t find the exact food? Add the numbers, or save it as your own food.', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          _boxes(_qa, (k, v) => setState(() => _qa[k] = v)),
          Semantics(
            button: true,
            checked: _offNow,
            child: Hover(
              onTap: () {
                if (_at != null) {
                  showToast(context, 'Other time food is always off-plan', sub: '${day.data?.coach ?? 'Your coach'} sees it in your food log at ${fdClock(_at!)}', kind: ToastKind.info);
                  return;
                }
                setState(() {
                  _off = !_off;
                  _why = '';
                });
              },
              builder: (_, h, _) => Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                // white with a line like the boxes above; amber only when it is on (Probid 19 Nov)
                decoration: BoxDecoration(
                  color: _offNow ? AppColors.amberBg : (h ? AppColors.outlineHover : AppColors.white),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _offNow ? AppColors.amberBg : AppColors.line),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                  Padding(padding: const EdgeInsets.only(top: 1), child: CaCheckBox(_offNow)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                      Text('Off-plan meal', style: AppText.s(13.5, W.w7)),
                      Text('Party or eating out: what you add is marked off-plan for ${day.data?.coach ?? 'your coach'}.', style: AppText.s(12, W.w4, color: AppColors.muted)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          if (_offNow)
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in const ['Ate out', 'Party', 'Travelling'])
                  FdChip(t, height: 28, amber: true, on: _why == t, onTap: () => setState(() => _why = _why == t ? '' : t)),
              ]),
            ),
          Row(spacing: 8, children: [
            Expanded(child: LayoutBuilder(builder: (_, b) => fdBtn('Create custom food', _customFood, icon: b.maxWidth >= 178 ? AppIcons.plus : null))),
            Expanded(child: Opacity(opacity: _noPlan ? .45 : 1, child: fdBtn('Quick add', _quickAdd, icon: AppIcons.plus, kind: CaBtnKind.pri))),
          ]),
        ]),
      ),
    ]),
  );

  /// `fl-qs`: Calories / Protein / Carbs / Fat, each with − + and a number you can type.
  Widget _boxes(List<double> v, void Function(int, double) set) => LayoutBuilder(builder: (_, b) {
    final w = (b.maxWidth - 8) / 2;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (var k = 0; k < 4; k++)
        Container(
          width: w,
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
          // a soft tint per number, like the macro colours everywhere (Probid 19 Nov: boxes looked plain)
          // plain boxes, colour only in the dot (Probid 19 Nov: "itne color mat do")
          decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            Row(spacing: 6, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: _qaTint[k].$2, shape: BoxShape.circle)),
              Expanded(child: Text(_qaNames[k], style: AppText.s(12.5, W.w7, color: AppColors.text2))),
              Text(k == 0 ? 'kcal' : 'g', style: AppText.s(11.5, W.w6, color: AppColors.muted)),
            ]),
            NumStepper(
              value: v[k],
              step: _qaSteps[k],
              max: k == 0 ? 10000 : 1000,
              spread: true,
              btn: 30,
              decimals: k != 0,
              name: _qaLabels[k].toLowerCase(),
              label: (x) => x == x.roundToDouble() ? '${x.round()}' : '${(x * 10).round() / 10}',
              onChanged: (x) => set(k, x),
            ),
          ]),
        ),
    ]);
  });

  // ─────────────────────────────── Portion sheet

  void _portion(FdFood f) {
    final st = ValueNotifier<({({int id, String name, double grams})? unit, double q})>((unit: f.unit, q: f.unit == null ? 100 : f.qty));
    showAppSheet(
      context,
      listen: st,
      title: f.name,
      sub: 'Default ${f.defAmt} · ${inNum(f.mac(f.defGrams)[0])} kcal',
      webWidth: 460,
      footerStretch: true,
      builder: (_) {
        final s = st.value;
        final g = f.grams(s.unit, s.q);
        final m = f.mac(g);
        final step = s.unit == null ? 10.0 : .5;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(spacing: 2, children: [
              NumStepper(
                value: s.q,
                step: step,
                min: step,
                max: s.unit == null ? 5000 : 100,
                big: true,
                decimals: s.unit != null,
                name: 'amount',
                label: (q) => s.unit == null ? amtOf('g', q) : amtOf(s.unit!.name, q),
                onChanged: (q) => st.value = (unit: s.unit, q: q),
              ),
              SizedBox(height: 16, child: Text(s.unit == null ? '' : '= ${g.round()} g', style: AppText.s(12, W.w6, color: AppColors.muted))),
            ]),
          ),
          Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
            for (final u in [null, ...f.units])
              FdChip(u == null ? 'grams' : u.name.replaceFirst(RegExp(r'^1 '), ''), on: s.unit?.id == u?.id, onTap: () {
                if (s.unit?.id == u?.id) return;
                final nq = u == null ? ((g / 10).round() * 10).toDouble().clamp(10.0, 5000.0) : ((g / u.grams * 2).round() / 2).clamp(.5, 100.0);
                st.value = (unit: u, q: nq.toDouble());
              }),
          ]),
          fdMacroBoxes(m),
        ]);
      },
      footer: (ctx) => [
        CaButton('Select', icon: AppIcons.check, onPressed: () {
          Navigator.of(ctx).pop();
          final s = st.value;
          _add(f, unit: s.unit, qty: s.q, useDefault: false);
        }),
      ],
    );
  }

  // ─────────────────────────────── Create custom food

  void _customFood() {
    final name = TextEditingController(), serving = TextEditingController(text: '1 serving');
    final v = ValueNotifier<List<double>>([0, 0, 0, 0]);
    final err = ValueNotifier<String?>(null);
    final busy = ValueNotifier<bool>(false);
    showAppSheet(
      context,
      listen: Listenable.merge([v, err, busy]),
      owns: [name, serving, v, err, busy],
      title: 'Create custom food',
      sub: 'Saved to My foods, only you see it',
      webWidth: 480,
      footerStretch: true,
      builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        CaField(label: 'Name', controller: name, hint: 'e.g. Mom’s veg upma', error: err.value, autofocus: true, action: TextInputAction.next),
        CaField(label: 'Serving', controller: serving, hint: 'e.g. 1 katori'),
        _boxes(v.value, (k, x) => v.value = [for (var i = 0; i < 4; i++) i == k ? x : v.value[i]]),
      ]),
      footer: (ctx) => [
        Row(spacing: 8, children: [
          Expanded(child: CaButton('Cancel', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop())),
          Expanded(
            child: CaButton('Save food', loading: busy.value, onPressed: () async {
              final n = name.text.trim();
              if (n.isEmpty) {
                err.value = 'Enter the food’s name';
                return;
              }
              if (v.value[0] <= 0) {
                showToast(context, 'Enter the calories first', sub: 'Protein, carbs and fat are optional', kind: ToastKind.warn);
                return;
              }
              busy.value = true;
              try {
                await Services.api.post<Map<String, dynamic>>('me/foods/', {
                  'name': n,
                  'serving': serving.text.trim().isEmpty ? '1 serving' : serving.text.trim(),
                  'kcal': v.value[0].round(),
                  'protein': v.value[1],
                  'carbs': v.value[2],
                  'fat': v.value[3],
                });
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (!mounted) return;
                _q.text = '';
                _tab = 'My foods';
                _all = false;
                _search();
                showToast(context, '$n saved to My foods', sub: 'Tap + to pick it, then Add', kind: ToastKind.ok);
              } on ApiError catch (e) {
                busy.value = false;
                if (e.fields.containsKey('name')) {
                  err.value = '${e.fields['name']}';
                } else if (mounted) {
                  showToast(context, e.offline ? 'You are offline' : 'Could not save this food',
                      sub: e.offline ? 'Use Quick add for now, or save it when you are back online' : e.message, kind: ToastKind.err);
                }
              }
            }),
          ),
        ]),
      ],
    );
  }
}

/// `ca-card` with 12/14 padding (`fl-added`, `fl-ex`).
class ChCardLite extends StatelessWidget {
  const ChCardLite({super.key, required this.children, this.gap = 8});
  final List<Widget> children;
  final double gap;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: children),
  );
}

/// A food picked on Log food, waiting for Add N foods.
class _Sel {
  _Sel({required this.name, required this.line, required this.kcal, required this.body, this.food});
  final String name, line;
  final int kcal;
  final Map<String, dynamic> body;
  final String? food;
}
