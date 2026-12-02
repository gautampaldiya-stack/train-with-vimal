import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart' show CaIconBtn;
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/overlays.dart' show showAppMenu, MenuEntry;
import '../../../core/widgets/tooltip.dart' show CutText;
import '../home/home_parts.dart' show ChCard;
import '../train/exercise_details.dart' show showExerciseDetails;
import 'progress_pages.dart' show pxHeader, pxPage;
import '../../../app/units.dart';

/// Progress → Compare weeks (tracker L69 / L70, Probid 30 Nov): week A vs week B side by side. Each week moves with
/// ‹ ›. Workouts, the best set of every exercise (Bench this week vs last week), meals, check-ins, habits and body,
/// the change in green when B is better. Same numbers as the coach's Compare (`me/compare/`).
class ProgressWeeksScreen extends StatefulWidget {
  const ProgressWeeksScreen({super.key});
  @override
  State<ProgressWeeksScreen> createState() => _ProgressWeeksScreenState();
}

DateTime _monday(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

class _ProgressWeeksScreenState extends State<ProgressWeeksScreen> {
  late DateTime _b = _monday(DateTime.now());
  late DateTime _a = _b.subtract(const Duration(days: 7));
  Map? _d;
  String? _error;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gen = ++_gen;
    setState(() {
      _d = null;
      _error = null;
    });
    final f = DateFormat('yyyy-MM-dd');
    try {
      final d = await Services.api.get<Map>('me/compare/', query: {
        'a_from': f.format(_a),
        'a_to': f.format(_a.add(const Duration(days: 6))),
        'b_from': f.format(_b),
        'b_to': f.format(_b.add(const Duration(days: 6))),
      });
      if (gen == _gen && mounted) setState(() => _d = d);
    } on ApiError catch (e) {
      if (gen == _gen && mounted) setState(() => _error = e.offline ? 'You are offline. Connect to compare weeks.' : 'Could not load. Try again.');
    }
  }

  String _label(DateTime m) {
    final now = _monday(DateTime.now());
    final days = now.difference(m).inDays;
    if (days == 0) return 'This week';
    if (days == 7) return 'Last week';
    return '${DateFormat('d MMM').format(m)} – ${DateFormat('d MMM').format(m.add(const Duration(days: 6)))}';
  }

  String _range(DateTime m) => '${DateFormat('d MMM').format(m)} – ${DateFormat('d MMM').format(m.add(const Duration(days: 6)))}';

  /// Week A / Week B (Probid 30 Nov): tap the week for a list of weeks, or step with ‹ ›.
  Widget _picker(String tag, DateTime m, ValueChanged<DateTime> set, {required bool accent}) {
    final now = _monday(DateTime.now());
    final next = m.add(const Duration(days: 7));
    final canNext = !next.isAfter(now);
    void go(DateTime w) {
      if (w == m) return;
      set(w);
      _load();
    }

    final named = _label(m);
    final ink = accent ? AppColors.accentText : AppColors.text2;
    final back = CaIconBtn(AppIcons.chevronLeft, size: 30, tooltip: 'Week before', onTap: () => go(m.subtract(const Duration(days: 7))));
    final fwd = Opacity(
      opacity: canNext ? 1 : .3,
      child: CaIconBtn(AppIcons.chevronRight, size: 30, tooltip: 'Week after', onTap: canNext ? () => go(next) : () {}),
    );
    final label = Builder(
      builder: (anchor) => Hover(
        onTap: () => showAppMenu(anchor, [
          for (var i = 0; i < 16; i++)
            () {
              final w = now.subtract(Duration(days: 7 * i));
              final l = _label(w);
              return MenuEntry(l, sub: l == _range(w) ? null : _range(w), selected: w == m, onTap: () => go(w));
            }(),
        ], width: 220, alignRight: false),
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(color: h ? AppColors.outlineHover : null, borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
              Flexible(child: CutText(named, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w8))),
              const AppIcon(AppIcons.chevronDown, size: 16, color: AppColors.muted),
            ]),
            if (named != _range(m)) Text(_range(m), style: AppText.s(11.5, W.w5, color: AppColors.muted)),
          ]),
        ),
      ),
    );
    final phone = !_inline(context);
    return Expanded(
      child: Container(
        padding: phone ? const EdgeInsets.fromLTRB(6, 10, 6, 8) : const EdgeInsets.fromLTRB(8, 10, 8, 10),
        decoration: BoxDecoration(
          color: accent ? AppColors.accentSoft : AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent ? AppColors.accentRing : AppColors.line),
        ),
        child: Column(spacing: 4, children: [
          Text(tag, style: AppText.s(11, W.w8, color: ink, ls: 1)),
          // web: ‹ week ▾ › on one row, so the card is short (Probid 2 Dec: no empty space); phone: arrows under it
          if (phone) ...[
            label,
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [back, fwd]),
          ] else
            Row(children: [back, Expanded(child: label), fwd]),
        ]),
      ),
    );
  }

  /// ‹ week ▾ › on one row only when the page is wide enough (a narrow web window keeps the arrows under it).
  static bool _inline(BuildContext context) => !context.isPhone && MediaQuery.sizeOf(context).width >= 900;

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final head = pxHeader('Progress', () => context.go('/progress'), 'Compare weeks', 'Pick two weeks and see what changed');
    final pick = Stack(alignment: Alignment.center, children: [
      // the gap fits the "vs" chip, so it never sits on the arrows
      Row(spacing: _inline(context) ? 30 : 12, crossAxisAlignment: CrossAxisAlignment.start, children: [
        _picker('WEEK A', _a, (v) => _a = v, accent: false),
        _picker('WEEK B', _b, (v) => _b = v, accent: true),
      ]),
      // "vs" between the two weeks
      Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.line)),
        child: Text('vs', style: AppText.s(11, W.w8, color: AppColors.muted)),
      ),
    ]);
    if (d == null) {
      return pxPage(context, [
        ...head,
        pick,
        Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: _error == null
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.accent))
                : Column(spacing: 8, children: [
                    Text(_error!, textAlign: TextAlign.center, style: AppText.s(14, W.w5, color: AppColors.text2)),
                    TextButton(onPressed: _load, child: Text('Try again', style: AppText.s(14, W.w7, color: AppColors.accent))),
                  ]),
          ),
        ),
      ], fixed: 3);
    }
    final a = (d['a'] as Map?) ?? const {}, b = (d['b'] as Map?) ?? const {};
    Map s(Map side, String k) => (side[k] as Map?) ?? const {};
    // kg / cm / L from the server, shown in the client's units (D-105)
    num? kgU(Object? v) => v is num ? U.wOf(v) : null;
    num? cmU(Object? v) => v is num ? U.lenOf(v) : null;
    num? lU(Object? v) => v is num ? U.waterOf(v * 1000) : null;
    return pxPage(context, [
      ...head,
      pick,
      _card('Workouts', [
        _row('Workouts done', s(a, 'workouts')['done_week'], s(b, 'workouts')['done_week'], better: true),
        _row('Workouts completed', s(a, 'workouts')['completed'], s(b, 'workouts')['completed'], unit: '%', better: true),
        _row('Sets done', s(a, 'workouts')['sets'], s(b, 'workouts')['sets'], unit: '%', better: true),
        _row('Volume per workout', kgU(s(a, 'workouts')['volume'])?.round(), kgU(s(b, 'workouts')['volume'])?.round(), unit: ' ${U.w}', better: true),
        _row('Time per workout', s(a, 'workouts')['minutes'], s(b, 'workouts')['minutes'], unit: ' min'),
        _row('Missed workouts', s(a, 'workouts')['missed'], s(b, 'workouts')['missed'], better: false),
      ]),
      _exercises(s(a, 'workouts')['best'] as List? ?? const [], s(b, 'workouts')['best'] as List? ?? const []),
      _card('Meals', [
        _row('Calories a day', s(a, 'meals')['kcal'], s(b, 'meals')['kcal'], unit: ' kcal'),
        _row('Protein a day', s(a, 'meals')['protein'], s(b, 'meals')['protein'], unit: ' g', better: true),
        _row('Days on plan', s(a, 'meals')['on_plan'], s(b, 'meals')['on_plan'], unit: '%', better: true),
        _row('Meals logged a day', s(a, 'meals')['per_day'], s(b, 'meals')['per_day'], better: true),
      ]),
      _card('Check-ins and habits', [
        _row('Daily check-ins', s(a, 'checkins')['daily'], s(b, 'checkins')['daily'], unit: '%', better: true),
        _row('Sleep', s(a, 'checkins')['sleep'], s(b, 'checkins')['sleep'], unit: ' h', better: true),
        _row('All habits done', s(a, 'habits')['all'], s(b, 'habits')['all'], unit: '%', better: true),
        _row('Steps a day', s(a, 'habits')['steps'], s(b, 'habits')['steps'], better: true),
        _row('Water a day', lU(s(a, 'habits')['water']), lU(s(b, 'habits')['water']), unit: ' ${U.waterLabel}', better: true),
      ]),
      _card('Body', [
        _row('Weight change', kgU(s(a, 'body')['weight']), kgU(s(b, 'body')['weight']), unit: ' ${U.w}', signed: true),
        _row('Waist change', cmU(s(a, 'body')['waist']), cmU(s(b, 'body')['waist']), unit: ' ${U.len}', signed: true),
      ]),
    ], fixed: 3);
  }

  Widget _card(String title, List<Widget?> rows) {
    final kids = rows.whereType<Widget>().toList();
    return ChCard(children: [
      Row(children: [
        Expanded(child: Text(title, style: AppText.s(15.5, W.w8))),
        SizedBox(width: 72, child: Text('A', textAlign: TextAlign.right, style: AppText.s(12, W.w8, color: AppColors.muted))),
        SizedBox(width: 72, child: Text('B', textAlign: TextAlign.right, style: AppText.s(12, W.w8, color: AppColors.accentText))),
      ]),
      if (kids.isEmpty) Text('Nothing logged in these weeks', style: AppText.s(13, W.w5, color: AppColors.muted)),
      for (final (i, k) in kids.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.line),
        k,
      ],
    ]);
  }

  static double? _n(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
  static String _f(double v, {bool signed = false}) {
    final t = v == v.roundToDouble() ? NumberFormat.decimalPattern().format(v.round()) : v.toStringAsFixed(1);
    return signed && v > 0 ? '+$t' : t;
  }

  /// One number for A and B; the B side turns green / red when [better] says which way is good. Hidden when both empty.
  Widget? _row(String label, Object? av, Object? bv, {String unit = '', bool? better, bool signed = false}) {
    final x = _n(av), y = _n(bv);
    if (x == null && y == null) return null;
    final good = better == null || x == null || y == null || x == y ? null : (better ? y > x : y < x);
    return Row(children: [
      Expanded(child: Text(label, style: AppText.s(14, W.w5, color: AppColors.text2))),
      SizedBox(width: 72, child: Text(x == null ? '—' : '${_f(x, signed: signed)}$unit', textAlign: TextAlign.right, style: AppText.s(14, W.w6, tabular: true))),
      SizedBox(
        width: 72,
        child: Text(
          y == null ? '—' : '${_f(y, signed: signed)}$unit',
          textAlign: TextAlign.right,
          style: AppText.s(14, W.w7, tabular: true, color: good == null ? AppColors.text : (good ? AppColors.okText : AppColors.badText)),
        ),
      ),
    ]);
  }

  /// L70: each exercise's best set in A and in B (tap = its details).
  Widget _exercises(List a, List b) {
    final byA = {for (final x in a) '${(x as Map)['key']}': x}, byB = {for (final x in b) '${(x as Map)['key']}': x};
    final keys = {...byA.keys, ...byB.keys}.toList()
      ..sort((p, q) => '${(byB[p] ?? byA[p])!['name']}'.compareTo('${(byB[q] ?? byA[q])!['name']}'));
    String set(Map? m) => m == null ? '—' : '${_f(U.wOf(_n(m['kg']) ?? 0))}×${m['reps'] ?? '-'}';
    return ChCard(children: [
      Row(children: [
        Expanded(child: Text('Best set per exercise', style: AppText.s(15.5, W.w8))),
        SizedBox(width: 72, child: Text('A', textAlign: TextAlign.right, style: AppText.s(12, W.w8, color: AppColors.muted))),
        SizedBox(width: 72, child: Text('B', textAlign: TextAlign.right, style: AppText.s(12, W.w8, color: AppColors.accentText))),
      ]),
      if (keys.isEmpty) Text('No weighted sets in these weeks', style: AppText.s(13, W.w5, color: AppColors.muted)),
      for (final k in keys)
        () {
          final Map? x = byA[k], y = byB[k];
          final xa = x == null ? null : (_n(x['kg']) ?? 0) * (1 + (_n(x['reps']) ?? 1) / 30);
          final yb = y == null ? null : (_n(y['kg']) ?? 0) * (1 + (_n(y['reps']) ?? 1) / 30);
          final good = xa == null || yb == null || (xa - yb).abs() < .01 ? null : yb > xa;
          return InkWell(
            onTap: () => showExerciseDetails(context, exerciseId: k, name: '${(y ?? x)!['name']}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(child: Text('${(y ?? x)!['name']}', style: AppText.s(14, W.w6, color: AppColors.accentText))),
                SizedBox(width: 72, child: Text(set(x), textAlign: TextAlign.right, style: AppText.s(13.5, W.w6, tabular: true))),
                SizedBox(
                  width: 72,
                  child: Text(set(y), textAlign: TextAlign.right,
                      style: AppText.s(13.5, W.w7, tabular: true, color: good == null ? AppColors.text : (good ? AppColors.okText : AppColors.badText))),
                ),
              ]),
            ),
          );
        }(),
      Text('Better or worse uses the estimated 1RM of the best set.', style: AppText.s(12, W.w5, color: AppColors.muted)),
    ]);
  }
}
