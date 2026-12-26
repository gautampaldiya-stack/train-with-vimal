import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import 'exercise_details.dart' show ExerciseNameLink;
import 'logger_menus.dart';
import 'circuit_log.dart';
import 'train_model.dart';
import 'workout_edit.dart' show showEditWorkout;
import 'workout_model.dart' show SetKind;
import '../progress/progress_parts.dart' show PxBack;
import '../../../app/units.dart';

/// Workout History (Probid 19 Nov, Strong's History): a page, not a sheet. Months with their workouts; each workout a
/// card with its exercises (sets × name) and best set, then time, kg lifted and PRs as coloured pills. Tap a card for
/// the workout. Only looking here: edit and log are for this week's days, from the Train strip.
/// The page frame, the pills and the skeleton are shared with Food → History and Water history.

String _when(DateTime? at, DateTime day) {
  final d = at ?? day;
  return at == null ? DateFormat('EEEE d MMMM, y').format(d) : '${DateFormat('EEEE d MMMM, y').format(d)} at ${DateFormat('h:mm a').format(d).toLowerCase()}';
}

String _hm(int seconds) {
  final m = (seconds / 60).round();
  return m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';
}

String _kgs(double v) => '${NumberFormat.decimalPattern().format(U.wOf(v).round())} ${U.w}';

/// A soft coloured pill with a coloured icon: "⏱ 55m", "🏋 4,352 kg", "🏅 3 PRs" (Probid 19 Nov: icons in colour).
class HistPill extends StatelessWidget {
  const HistPill(this.icon, this.text, {super.key, required this.bg, required this.fg});
  final AppIconData icon;
  final String text;
  final Color bg, fg;

  static HistPill time(String t) => HistPill(AppIcons.clock, t, bg: AppColors.skySoft, fg: AppColors.skyMid);
  static HistPill kg(String t) => HistPill(AppIcons.dumbbell, t, bg: AppColors.accentSoft, fg: AppColors.accentText);
  static HistPill prs(String t) => HistPill(AppIcons.award, t, bg: AppColors.amberBg, fg: AppColors.amberText);

  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
          AppIcon(icon, size: 14, color: fg, stroke: 2.2),
          Text(text, style: AppText.s(13, W.w6, color: fg, tabular: true)),
        ]),
      );
}

Widget _stats(int seconds, double volume, int prs) => Wrap(spacing: 8, runSpacing: 6, children: [
      HistPill.time(_hm(seconds)),
      if (volume > 0) HistPill.kg(_kgs(volume)),
      if (prs > 0) HistPill.prs('$prs ${prs == 1 ? 'PR' : 'PRs'}'),
    ]);

/// A round coloured tile with an icon, at the start of a history card.
Widget histTile(AppIconData icon, {Color? bg, Color? fg, double size = 40}) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg ?? AppColors.tnBlueBg, borderRadius: BorderRadius.circular(size * .3)),
      child: AppIcon(icon, size: size * .45, color: fg ?? AppColors.accent),
    );

/// A phone page with the Strong bar (Back, moving title) or, wider, a plain column with a back link.
Widget histPage(BuildContext context, {Color? bar, required String title, String? sub, required String backTip, required VoidCallback onBack, required List<Widget> children, ScrollController? scroll, Widget? action, bool white = false}) {
  if (white) {
    // a page with no cards on it is white, bar included (Probid 5 Dec, check-in page)
    return ColoredBox(
      color: AppColors.white,
      child: histPage(context, title: title, sub: sub, backTip: backTip, onBack: onBack, children: children, scroll: scroll, action: action, bar: AppColors.white),
    );
  }
  if (context.isPhone) {
    return CaPinned(
      titleTop: 2,
      head: CaTopBar(title: title, onBack: onBack, backTip: backTip, actions: [?action], bg: bar),
      body: ListView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 32),
        children: [
          Padding(padding: const EdgeInsets.only(bottom: 14), child: CaPageTitle(title, sub: sub)),
          ...children,
        ],
      ),
    );
  }
  // Web: the same 760 column and back link as the other pages opened from a main page (Probid 2 Dec); the list
  // scrolls the full width so the scroll bar sits at the page's edge.
  return LayoutBuilder(builder: (_, box) {
    final side = math.max(32.0, (box.maxWidth - caNarrowW) / 2);
    return ListView(
      controller: scroll,
      padding: EdgeInsets.fromLTRB(side, 32, side, 48),
      children: [
        Row(children: [
          Expanded(child: PxBack(backTip, onBack)),
          ?action,
        ]),
        Padding(padding: const EdgeInsets.only(top: 6, bottom: 18), child: CaPageTitle(title, sub: sub)),
        ...children,
      ],
    );
  });
}

/// Loading: [cards] grey cards shaped like the real ones, breathing (Probid 19 Nov: skeleton).
class HistSkeleton extends StatelessWidget {
  const HistSkeleton({super.key, this.cards = 3, this.lines = 3, this.header = true});
  final int cards, lines;
  final bool header;
  @override
  Widget build(BuildContext context) => Skeleton(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          if (header) const Padding(padding: EdgeInsets.only(top: 2, bottom: 2), child: SkelBox(width: 120, height: 18)),
          for (var i = 0; i < cards; i++)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                const Row(spacing: 12, children: [
                  SkelBox(width: 40, height: 40, radius: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 7, children: [
                      SkelBox(width: 130, height: 14),
                      SkelBox(width: 200, height: 11),
                    ]),
                  ),
                ]),
                for (var k = 0; k < lines; k++)
                  Row(children: [
                    Expanded(child: SkelBox(width: 140.0 - k * 18, height: 11)),
                    const SkelBox(width: 70, height: 11),
                  ]),
                const Row(spacing: 8, children: [SkelBox(width: 64, height: 26, radius: 13), SkelBox(width: 84, height: 26, radius: 13)]),
              ]),
            ),
        ]),
      );
}

// ─────────────────────────────── History list

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});
  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  final _rows = <PastRow>[];
  PastPage? _last;
  int _pageNo = 0;
  bool _loading = false;
  String? _error;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // the next page comes in as the list nears its end
      if (_scroll.position.extentAfter < 600) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _more => _last == null || _last!.next != null;

  /// Pull to refresh, like Notifications (Probid 19 Nov): two skeleton cards on top until the new page is in,
  /// for at least half a second so it is seen.
  bool _pulling = false;
  Future<void> _refresh() async {
    setState(() => _pulling = true);
    try {
      await Future.wait([Future.delayed(const Duration(milliseconds: 500)), _load(again: true)]);
    } finally {
      if (mounted) setState(() => _pulling = false);
    }
  }

  Future<void> _load({bool again = false}) async {
    if (_loading || (!again && !_more)) return;
    setState(() => _loading = true);
    try {
      final p = await loadPast(page: again ? 1 : _pageNo + 1);
      if (again) _rows.clear();
      _pageNo = again ? 1 : _pageNo + 1;
      _last = p;
      _rows.addAll(p.rows);
      _error = null;
    } on ApiError catch (e) {
      _error = e.offline ? 'You are offline. Connect to see your workouts.' : 'Could not load your workouts. Try again.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _last?.count ?? 0;
    final months = <(DateTime, List<PastRow>)>[];
    for (final r in _rows) {
      final m = DateTime(r.date.year, r.date.month);
      if (months.isEmpty || months.last.$1 != m) months.add((m, []));
      months.last.$2.add(r);
    }
    final children = <Widget>[
      if (_pulling && _rows.isNotEmpty) const Padding(padding: EdgeInsets.only(bottom: 12), child: HistSkeleton(cards: 2, header: false)),
      if (_rows.isEmpty && _error != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(spacing: 10, children: [
            Text(_error!, textAlign: TextAlign.center, style: AppText.s(13.5, W.w5, color: AppColors.muted)),
            CaButton('Try again', kind: CaBtnKind.out, small: true, expand: false, onPressed: () => _load(again: true)),
          ]),
        )
      else if (_rows.isEmpty && _last == null)
        const HistSkeleton()
      else if (_rows.isEmpty && !_loading)
        const Padding(
          padding: EdgeInsets.only(top: 24),
          child: CaEmpty(icon: AppIcons.dumbbell, title: 'No workouts yet', sub: 'Finished workouts show here, newest first.'),
        ),
      for (final (i, (m, rows)) in months.indexed) ...[
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 2 : 18, bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, spacing: 8, children: [
            Text(DateFormat(m.year == DateTime.now().year ? 'MMMM' : 'MMMM y').format(m), style: AppText.s(19, W.w7, ls: -0.2)),
            // a month still loading more is not counted yet
            if (i < months.length - 1 || !_more)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(10)),
                child: Text('${rows.length} ${rows.length == 1 ? 'workout' : 'workouts'}', style: AppText.s(12, W.w6, color: AppColors.accentText)),
              ),
          ]),
        ),
        for (final r in rows) Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(r)),
      ],
      if (_loading && _rows.isNotEmpty && !_pulling) const HistSkeleton(cards: 1, header: false),
    ];
    return RefreshIndicator(
      color: AppColors.accent,
      onRefresh: _refresh,
      child: histPage(
        context,
        title: 'Workout history',
        sub: _last == null ? 'Your finished workouts' : '$n ${n == 1 ? 'workout' : 'workouts'} done',
        backTip: 'Train',
        onBack: () => context.go('/train'),
        scroll: _scroll,
        children: children,
      ),
    );
  }

  Widget _card(PastRow r) {
    final shown = r.summary.take(6).toList();
    final left = r.summary.length - shown.length;
    return Semantics(
      button: true,
      label: 'Open ${r.name}, ${DateFormat('d MMMM').format(r.date)}',
      child: Hover(
        onTap: () => context.go('/train/history/${r.id}'),
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: h ? AppColors.outlineHover : AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: h ? AppColors.line2 : AppColors.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(spacing: 12, children: [
              histTile(r.pr ? AppIcons.award : AppIcons.dumbbell, bg: r.pr ? AppColors.amberBg : AppColors.tnBlueBg, fg: r.pr ? AppColors.amberText : AppColors.accent),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                  Row(spacing: 8, children: [
                    Flexible(child: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(16.5, W.w7))),
                    if (r.part)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.amberBg, borderRadius: BorderRadius.circular(6)),
                        child: Text('Remaining', style: AppText.s(11, W.w7, color: AppColors.amberText)),
                      ),
                    if (r.edited > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.purpleBg, borderRadius: BorderRadius.circular(6)),
                        child: Text('Edited', style: AppText.s(11, W.w7, color: AppColors.purpleText)),
                      ),
                  ]),
                  Text(_when(r.startedAt, r.date), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                ]),
              ),
              AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.chevron),
            ]),
            if (shown.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(flex: 3, child: Text('SETS', style: AppText.s(11, W.w8, color: AppColors.muted, ls: .8))),
                Expanded(flex: 2, child: Text('BEST SET', style: AppText.s(11, W.w8, color: AppColors.muted, ls: .8))),
              ]),
              const SizedBox(height: 4),
              for (final x in shown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 3,
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: '${x.sets} × ', style: AppText.s(14, W.w7, color: AppColors.accentText, tabular: true)),
                          TextSpan(text: x.name, style: AppText.s(14, W.w5, color: AppColors.text)),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(flex: 2, child: Text(x.best, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(14, W.w5, color: AppColors.text2, tabular: true))),
                  ]),
                ),
              if (left > 0) Text('and $left more', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
            ],
            const SizedBox(height: 12),
            _stats(r.seconds, r.volume, r.prs),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────── One workout

class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({super.key, required this.id, this.from});
  final String id;

  /// Where Back goes ("progress" from Progress → History, else the workout history).
  final String? from;
  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  PastDetail? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await loadPastDetail(widget.id);
      if (mounted) setState(() => _d = d);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.offline ? 'You are offline. Connect to see this workout.' : 'Could not open this workout. Try again.');
    }
  }

  /// Pull to refresh, like Notifications: the exercises turn to skeleton cards until the workout is in again.
  bool _pulling = false;
  Future<void> _refresh() async {
    setState(() => _pulling = true);
    try {
      await Future.wait([Future.delayed(const Duration(milliseconds: 500)), _load()]);
    } finally {
      if (mounted) setState(() => _pulling = false);
    }
  }

  /// A past workout of this week (on a Monday last Sunday too) can still be edited (Probid 5 Dec), so only then the
  /// bar has a ⋯ with "Edit this workout".
  bool get _editable {
    final d = _d;
    if (d == null) return false;
    return editablePastDay(d.row.date);
  }

  Widget _menuBtn() => Builder(
        builder: (anchor) => CaIconBtn(AppIcons.dots, plain: true, tooltip: 'Workout options', onTap: () => loggerPopover(
              anchor,
              width: 220,
              right: true,
              builder: (ctx, close) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                loggerMi('Edit this workout', icon: AppIcons.edit, onTap: () async {
                  close();
                  var gone = false;
                  final changed = await showEditWorkout(context, widget.id, onDeleted: () => gone = true);
                  if (!mounted) return;
                  if (gone) {
                    context.go('/train/history'); // the workout is gone: back to the list
                  } else if (changed) {
                    _load();
                  }
                }),
              ]),
            )),
      );

  // opened from My package (Probid 19 Dec): back goes to that plan page
  bool get _fromPackage => (widget.from ?? '').startsWith('/package');
  void _back() => context.go(_fromPackage ? widget.from! : (widget.from == 'progress' ? '/progress/history' : '/train/history'));
  String get _backTip => _fromPackage ? 'My package' : (widget.from == 'progress' ? 'All history' : 'Workout history');

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return histPage(context, title: 'Workout', backTip: _backTip, onBack: _back, children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(spacing: 10, children: [
              Text(_error!, textAlign: TextAlign.center, style: AppText.s(13.5, W.w5, color: AppColors.muted)),
              CaButton('Try again', kind: CaBtnKind.out, small: true, expand: false, onPressed: () {
                setState(() => _error = null);
                _load();
              }),
            ]),
          )
        else
          const HistSkeleton(cards: 3, lines: 4, header: false),
      ]);
    }
    final r = d.row;
    final started = DateTime.tryParse('${d.j['started_at'] ?? ''}')?.toLocal();
    final end = DateTime.tryParse('${d.j['finished_at'] ?? ''}')?.toLocal();
    final shownStart = end != null ? end.subtract(Duration(seconds: r.seconds)) : started;
    var volume = 0.0, prs = 0;
    for (final g in d.groups) {
      for (final s in g.sets) {
        volume += (s['volume'] as num?)?.toDouble() ?? 0;
        if (s['is_pr'] == true) prs++;
      }
    }
    final edits = (d.j['edits'] as List? ?? const []).length;
    return RefreshIndicator(
      color: AppColors.accent,
      onRefresh: _refresh,
      child: histPage(
      context,
      title: r.name,
      sub: _when(shownStart, r.date),
      backTip: _backTip,
      onBack: _back,
      action: _editable ? _menuBtn() : null,
      children: [
        // time · kg · PRs on top, then effort and edits as small pills
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(spacing: 8, runSpacing: 6, children: [
            HistPill.time(_hm(r.seconds)),
            if (volume > 0) HistPill.kg(_kgs(volume)),
            if (prs > 0) HistPill.prs('$prs ${prs == 1 ? 'PR' : 'PRs'}'),
            if (r.effort != null) HistPill(AppIcons.flame, 'Effort ${r.effort}/10', bg: AppColors.warmBg, fg: AppColors.warm),
            if (edits > 0) HistPill(AppIcons.edit, 'Edited $edits×', bg: AppColors.purpleBg, fg: AppColors.purpleText),
          ]),
        ),
        if (_pulling)
          const Padding(padding: EdgeInsets.only(bottom: 12), child: HistSkeleton(cards: 2, lines: 4, header: false))
        else ...[
          // circuits round by round (tracker P6); their exercises are not listed again below
          for (final ci in (d.j['circuits'] as List? ?? const []))
            if (((ci as Map)['rounds'] as List? ?? const []).isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: CircuitLog(ci, body: d.bodyKg)),
          for (final g in d.groups)
            if (!g.sets.every((s) => circuitExerciseIds(d.j).contains((s['program_exercise'] as num?)?.toInt())))
              Padding(padding: const EdgeInsets.only(bottom: 12), child: _exercise(g, body: d.bodyKg, day: r.date)),
        ],
        if (d.groups.isEmpty && d.skipped.isEmpty) Text('No sets were ticked in this workout.', style: AppText.s(14, W.w4, color: AppColors.muted)),
        for (final x in d.skipped)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${x['name']}', style: AppText.s(14.5, W.w6, color: AppColors.muted).copyWith(decoration: TextDecoration.lineThrough)),
              TextSpan(
                text: '  ${['Skipped', if ('${x['reason'] ?? ''}'.isNotEmpty) '${x['reason']}', if ('${x['replaced_name'] ?? ''}'.isNotEmpty) 'did ${x['replaced_name']} instead'].join(' · ')}',
                style: AppText.s(13, W.w5, color: AppColors.muted),
              ),
            ])),
          ),
        if (r.note.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
              AppIcon(AppIcons.chatBubble, size: 16, color: AppColors.infoText),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                  Text('Your note', style: AppText.s(11.5, W.w7, color: AppColors.infoText)),
                  Text(r.note, style: AppText.s(13.5, W.w4, color: AppColors.text2)),
                ]),
              ),
            ]),
          ),
      ],
      ),
    );
  }

  /// Estimated one-rep max of a weight set (Epley), like Strong's 1RM column.
  static int? _oneRm(String logType, Map<String, dynamic> s) {
    if (logType != 'weight_reps' || s['is_bodyweight'] == true) return null;
    final w = (s['weight_kg'] is num ? s['weight_kg'] as num : num.tryParse('${s['weight_kg'] ?? ''}'))?.toDouble();
    final r = (s['reps'] as num?)?.toInt();
    if (w == null || w <= 0 || r == null || r <= 0) return null;
    return r == 1 ? w.round() : (w * (1 + r / 30)).round();
  }

  Widget _exercise(({String name, String logType, bool pr, List<Map<String, dynamic>> sets}) g, {double? body, DateTime? day}) {
    final rm = g.logType == 'weight_reps';
    final (icon, bg, fg) = switch (g.logType) {
      'distance' => (AppIcons.heartPulse, AppColors.badBg, AppColors.badText),
      'time' => (AppIcons.clock, AppColors.amberBg, AppColors.amberText),
      'bodyweight_reps' => (AppIcons.person, AppColors.okBg, AppColors.okText),
      _ => (AppIcons.dumbbell, AppColors.tnBlueBg, AppColors.accent),
    };
    var n = 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(spacing: 10, children: [
          histTile(icon, bg: bg, fg: fg, size: 32),
          // tap the name: that exercise's Overview / History / Records (tracker I59)
          Expanded(
            child: ExerciseNameLink(
              exerciseId: '${g.sets.isEmpty ? '' : g.sets.first['exercise'] ?? ''}',
              name: g.name,
              child: Text(g.name, style: AppText.s(15.5, W.w7, color: AppColors.accentText)),
            ),
          ),
          if (rm) SizedBox(width: 50, child: Text('1RM', textAlign: TextAlign.right, style: AppText.s(11, W.w8, color: AppColors.muted, ls: .8))),
        ]),
        const SizedBox(height: 8),
        for (final (si, s) in g.sets.indexed) ...[
          () {
            final kind = SetKind.of(s['set_type'] as String?);
            if (kind == SetKind.normal) n++;
            final (lbg, lfg) = switch (kind) {
              SetKind.warmup => (AppColors.amberBg, AppColors.amberText),
              SetKind.drop => (AppColors.purpleBg, AppColors.purpleText),
              SetKind.failure => (AppColors.badBg, AppColors.badText),
              SetKind.normal => (AppColors.sub, AppColors.text2),
            };
            final one = _oneRm(g.logType, s);
            final best = s['is_pr'] == true;
            // rest taken after this set (Probid 19 Nov), a thin line under it like the logger's rest line
            final rest = ((s['rest_actual'] ?? s['rest_seconds']) as num?)?.toInt();
            // the timer it had, when the real rest was different: "1:45 rest · planned 2:00" (tracker I57)
            final planned = (s['rest_planned'] as num?)?.toInt();
            final plan = s['rest_actual'] != null && planned != null && planned > 0 && planned != rest ? ' · planned ${clockText(planned)}' : '';
            final row = Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(spacing: 10, children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: lbg, borderRadius: BorderRadius.circular(7)),
                  child: Text(kind == SetKind.normal ? '$n' : kind.letter, style: AppText.s(12.5, W.w7, color: lfg, tabular: true)),
                ),
                Expanded(
                  child: Row(spacing: 8, children: [
                    Flexible(child: Text(PastDetail.setText(g.logType, s, body: body), style: AppText.s(15, W.w5, color: AppColors.text, tabular: true))),
                    if (day != null) ?loggedLaterTag(s, day),
                    if (best)
                      Container(
                        padding: const EdgeInsets.fromLTRB(6, 2, 8, 2),
                        decoration: BoxDecoration(color: AppColors.amberBg, borderRadius: BorderRadius.circular(10)),
                        child: Row(mainAxisSize: MainAxisSize.min, spacing: 3, children: [
                          AppIcon(AppIcons.award, size: 12, color: AppColors.amberText),
                          Text('PR', style: AppText.s(11.5, W.w7, color: AppColors.amberText)),
                        ]),
                      ),
                  ]),
                ),
                if (rm) SizedBox(width: 50, child: Text(one == null ? '' : '$one', textAlign: TextAlign.right, style: AppText.s(14.5, W.w6, color: AppColors.text2, tabular: true))),
              ]),
            );
            // not after the last set: that is the walk to the next exercise
            if (rest == null || rest <= 0 || si == g.sets.length - 1) return row;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              row,
              Padding(
                padding: const EdgeInsets.only(left: 34, top: 1, bottom: 3),
                child: Row(spacing: 6, children: [
                  AppIcon(AppIcons.clock, size: 12, color: AppColors.accent),
                  Text('${clockText(rest)} rest$plan', style: AppText.s(12, W.w6, color: AppColors.accentText, tabular: true)),
                  Expanded(child: Container(height: 1, color: AppColors.accentSoft)),
                ]),
              ),
            ]);
          }(),
        ],
      ]),
    );
  }
}

/// "Added Thu 4 Dec" on a set typed in on a later day than its workout (Probid 5 Dec: a past day of this week edited
/// or logged later shows the day each set was entered). Client history and the coach's workout log use it.
Widget? loggedLaterTag(Map s, DateTime day) {
  final on = DateTime.tryParse('${s['logged_on'] ?? ''}');
  if (on == null || !on.isAfter(DateUtils.dateOnly(day))) return null;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: AppColors.purpleBg, borderRadius: BorderRadius.circular(10)),
    child: Text('Added ${DateFormat('EEE d MMM').format(on)}', style: AppText.s(11.5, W.w7, color: AppColors.purpleText)),
  );
}

/// One stat in a [HistStats] card.
class HistStat {
  const HistStat(this.icon, this.bg, this.fg, this.value, this.label, {this.unit = '', this.of, this.progress});
  final AppIconData icon;
  final Color bg, fg;
  final String value, unit, label;

  /// "of 1,958" under the label, and a thin bar filled to [progress] (0–1) in [fg].
  final String? of;
  final double? progress;
}

/// The stats on top of a history page (Probid 19 Nov: not plain, not loud): one white card, each stat with a small
/// coloured icon, the number, its label and, when it has a target, a thin bar in the same colour.
class HistStats extends StatelessWidget {
  const HistStats(this.stats, {super.key, this.plain = false});
  final List<HistStat> stats;

  /// No card around it (Food history, Probid 19 Dec: "card type na ho, box type na ho"): the stats sit on the page
  /// side by side, each a coloured label, a big number and a thin bar; a hairline under them ends the block.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    // four stats go 2 × 2, so each has room (Probid 19 Nov: four across looked crowded)
    final cols = stats.length == 4 ? 2 : stats.length;
    final rows = [for (var i = 0; i < stats.length; i += cols) stats.sublist(i, (i + cols).clamp(0, stats.length))];
    // 2 × 2: icon beside the label and value, smaller, so the card is not tall (Probid 19 Nov: "thodi height kam")
    final grid = cols == 2 && stats.length == 4;
    Widget small(HistStat s) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
          Row(spacing: 9, children: [
            histTile(s.icon, bg: s.bg, fg: s.fg, size: 30),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w6, color: AppColors.muted)),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: s.value, style: AppText.s(17, W.w8, ls: -0.2, tabular: true, color: AppColors.text)),
                    if (s.unit.isNotEmpty) TextSpan(text: ' ${s.unit}', style: AppText.s(11.5, W.w6, color: AppColors.muted)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ]),
            ),
          ]),
          if (s.progress != null || s.of != null)
            Row(spacing: 8, children: [
              if (s.progress != null)
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(value: s.progress!.clamp(0.0, 1.0), minHeight: 4, backgroundColor: AppColors.barTrack, color: s.fg),
                  ),
                ),
              if (s.of != null) Text(s.of!, maxLines: 1, style: AppText.s(11, W.w5, color: AppColors.muted, tabular: true)),
            ]),
        ]);
    Widget cell(HistStat s) => grid ? small(s) : Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 7, children: [
          Row(spacing: 8, children: [
            histTile(s.icon, bg: s.bg, fg: s.fg, size: 28),
            Flexible(child: Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w6, color: AppColors.text2))),
          ]),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: s.value, style: AppText.s(21, W.w8, ls: -0.3, tabular: true, color: AppColors.text)),
              if (s.unit.isNotEmpty) TextSpan(text: ' ${s.unit}', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (s.progress != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: s.progress!.clamp(0.0, 1.0), minHeight: 5, backgroundColor: AppColors.barTrack, color: s.fg),
            ),
          if (s.of != null) Text(s.of!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w5, color: AppColors.muted)),
        ]);
    if (plain) {
      Widget flat(HistStat s) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
            Row(spacing: 6, children: [
              AppIcon(s.icon, size: 14, color: s.fg),
              Flexible(child: Text(s.label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11, W.w7, color: s.fg, ls: .5))),
            ]),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: s.value, style: AppText.s(28, W.w8, ls: -0.6, tabular: true, color: AppColors.text)),
                if (s.unit.isNotEmpty) TextSpan(text: ' ${s.unit}', style: AppText.s(13, W.w6, color: AppColors.muted)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (s.progress != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(value: s.progress!.clamp(0.0, 1.0), minHeight: 4, backgroundColor: AppColors.barTrack, color: s.fg),
                ),
              ),
            if (s.of != null) Text(s.of!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w5, color: AppColors.muted)),
          ]);
      return Container(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 18),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 28, children: [for (final s in stats) Expanded(child: flat(s))]),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
      child: Column(children: [
        for (final (r, row) in rows.indexed) ...[
          if (r > 0) Divider(height: 1, thickness: 1, color: AppColors.line),
          Padding(
            padding: EdgeInsets.symmetric(vertical: grid ? 10 : 12),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, s) in row.indexed) ...[
                  if (i > 0) Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: VerticalDivider(width: 1, thickness: 1, color: AppColors.line)),
                  Expanded(child: cell(s)),
                ],
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}
