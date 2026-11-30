import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tooltip.dart';
import '../home/home_parts.dart' show ChBar, ChCard, chSm;
import 'progress_model.dart';
import 'progress_parts.dart';
import 'progress_sheets.dart';

/// Progress (boards `ClientProgress` phone and `ClientProgressWeb`): goal weight, Weight / Body / Strength
/// tabs with a First day vs now compare, the latest photo set, three stat tiles and adherence by week.
/// History, Progress photos and Compare are their own pages (`/progress/history`, `/progress/photos`,
/// `/progress/compare`).
class ClientProgressScreen extends StatefulWidget {
  const ClientProgressScreen({super.key});
  @override
  State<ClientProgressScreen> createState() => _ClientProgressScreenState();
}

class _ClientProgressScreenState extends State<ClientProgressScreen> {
  final c = ProgressController();
  String _tab = 'Weight';
  bool _cmp = false;
  int _range = 1; // 4 wk · 12 wk · 6 mo · All
  DateTime? _sel; // the weigh-in dot picked on the chart
  String? _open = 'waist'; // the measurement row that is open
  int? _week; // adherence bar picked (null = this week)

  static const _ranges = [('4 wk', 28), ('12 wk', 84), ('6 mo', 182), ('All', 0)];

  @override
  void initState() {
    super.initState();
    c.start();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final d = c.data;
      if (d == null) return pxLoading(c.error, c.load, 'your progress');
      return context.isPhone ? _phone(d) : _web(d);
    },
  );

  // ─────────────────────────────── Layouts

  Widget _phone(PxData d) => CaPinned(
    // Strong (Probid 18 Nov): past logs icon and "+ Log weight" (with its name) in the bar, the title scrolls with the page
    head: CaTopBar(title: 'Progress', actions: [
      CaIconBtn(AppIcons.clock, plain: true, tooltip: 'View past logs', onTap: () => context.go('/progress/history')),
      CaIconBtn(AppIcons.trendUp, plain: true, tooltip: 'Compare weeks', onTap: () => context.go('/progress/weeks')),
      CaBarText('Log weight', icon: AppIcons.plus, onTap: () => showLogWeight(context, c, onSaved: (day) => setState(() {
        _tab = 'Weight';
        _sel = day;
      }))),
    ]),
    body: RefreshIndicator(
    onRefresh: c.load,
    color: AppColors.accent,
    child: SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Padding(padding: const EdgeInsets.only(bottom: 4), child: CaPageTitle('Progress', sub: 'Weight, body and strength')),
        _goal(d),
        _switch(),
        if (_cmp) _firstVsNow(d),
        // a flick left / right on the card moves Weight ⇄ Body ⇄ Strength (Probid 18 Nov)
        CaSwipe(
          index: const ['Weight', 'Body', 'Strength'].indexOf(_tab),
          count: 3,
          onPick: (i) => setState(() => _tab = const ['Weight', 'Body', 'Strength'][i]),
          page: (i) => _tabCard(d, const ['Weight', 'Body', 'Strength'][i]),
          child: _tabCard(d),
        ),
        _photos(d),
        _stats(d),
        _adherence(d),
      ]),
    ),
    ),
  );

  Widget _web(PxData d) => CaWeb(
    web: true,
    child: CaPinned(
      web: true,
      head: _top(d, web: true),
      body: LayoutBuilder(builder: (context, page) {
      final inner = (page.maxWidth - 64).clamp(0.0, 1080.0);
      final two = inner >= 760;
      final left = [_switch(), if (_cmp) _firstVsNow(d), _tabCard(d), _adherence(d)];
      final right = [_goal(d), _photos(d), _stats(d)];
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 4, 32, 72),
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: inner,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              if (two)
                Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 20, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: left)),
                  SizedBox(width: 340, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: right)),
                ])
              else
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [right[0], ...left, ...right.skip(1)]),
            ]),
          ),
        ),
      );
    }),
    ),
  );

  Widget _top(PxData d, {required bool web}) => PxTop(
    'Progress',
    web ? 'Weight, measurements, strength and adherence' : 'Weight, body and strength',
    actions: [
      if (web)
        chSm('View past logs', () => context.go('/progress/history'), icon: AppIcons.clock)
      else
        CaIconBtn(AppIcons.clock, tooltip: 'View past logs', onTap: () => context.go('/progress/history')),
      if (web)
        chSm('Compare weeks', () => context.go('/progress/weeks'), icon: AppIcons.trendUp)
      else
        CaIconBtn(AppIcons.trendUp, tooltip: 'Compare weeks', onTap: () => context.go('/progress/weeks')),
      chSm('Log weight', () => showLogWeight(context, c, onSaved: (day) => setState(() {
        _tab = 'Weight';
        _sel = day;
      })), icon: AppIcons.plus, kind: CaBtnKind.pri),
    ],
  );

  // ─────────────────────────────── Goal (`px-goal`)

  Widget _goal(PxData d) {
    final start = d.startKg, now = d.last, goal = d.goal;
    final lost = start != null && now != null ? start - now.kg : 0.0;
    final whole = start != null && goal != null ? start - goal : 0.0;
    final pct = whole == 0 ? 0.0 : (lost / whole).clamp(0.0, 1.0);
    final reached = goal != null && now != null && (whole >= 0 ? now.kg <= goal : now.kg >= goal);
    final eta = d.goalEta;
    final tip = 'Set with ${d.coach} when you joined.${eta != null && !reached ? ' At your pace you reach it around ${DateFormatShort.month(eta)}.' : ''}';
    Widget cell(String l, String v, String s, {bool now = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(color: now ? AppColors.accentSoft : AppColors.sub, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
          Text(l, style: AppText.s(11.5, W.w7, color: AppColors.muted)),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: AppText.s(17, W.w8, ls: -.17, color: now ? AppColors.accentText : AppColors.text))),
          CutText(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w4, color: AppColors.muted)),
        ]),
      ),
    );
    return ChCard(children: [
      Row(spacing: 4, children: [
        Text('Goal weight', style: AppText.s(15, W.w8)),
        AppTooltip(message: tip, child: Semantics(label: 'About your goal', child: const AppIcon(AppIcons.info, size: 15, color: AppColors.muted))),
        const Spacer(),
        if (goal != null && now != null)
          pxPill(reached ? 'Goal reached' : '${pxK1((now.kg - goal).abs())} kg to go', reached ? PxTone.green : PxTone.blue),
      ]),
      Row(spacing: 8, children: [
        cell('Start', start == null ? '—' : pxAmt(start, 'kg'), pxDm(d.startDate)),
        cell('Now', now == null ? '—' : pxAmt(now.kg, 'kg'), now == null ? 'Log your weight' : pxDm(now.date), now: true),
        cell('Goal', goal == null ? '—' : pxAmt(goal, 'kg'), goal == null ? 'Ask ${d.coach}' : (eta == null || reached ? 'Your target' : DateFormatShort.month(eta))),
      ]),
      Container(
        height: 8,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(8)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: pct,
            child: Container(decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8))),
          ),
        ),
      ),
      Transform.translate(
        offset: const Offset(0, -6),
        child: Row(spacing: 8, children: [
          Expanded(
            child: Text(
              '${lost >= 0 ? '${pxK1(lost)} kg lost' : '${pxK1(-lost)} kg up'} since ${pxDm(d.startDate)}',
              style: AppText.s(12, W.w6, color: AppColors.muted),
            ),
          ),
          Text('${(pct * 100).round()}% of the way', style: AppText.s(12, W.w6, color: AppColors.muted)),
        ]),
      ),
    ]);
  }

  // ─────────────────────────────── Tabs + Compare chip (`px-sw`)

  Widget _switch() {
    // Tabs as wide as their labels at every width (Gautam 2026-10-16), Compare next to them.
    final tabs = PxTabs(
      labels: const ['Weight', 'Body', 'Strength'],
      index: const ['Weight', 'Body', 'Strength'].indexOf(_tab),
      onPick: (i) => setState(() => _tab = const ['Weight', 'Body', 'Strength'][i]),
    );
    return Row(spacing: 8, children: [
      tabs,
      PxChip('Compare', icon: AppIcons.swapAlt, on: _cmp, onTap: () => setState(() => _cmp = !_cmp)),
    ]);
  }

  Widget _firstVsNow(PxData d) {
    final start = d.startKg, now = d.last;
    final weeks = now == null ? 0 : (now.date.difference(d.startDate).inDays / 7).round();
    // Weight, then every measurement shown under Body (first value vs the latest), so biceps and the rest
    // compare too (Gautam 2026-10-16).
    final rows = <(String, String, String, String, bool?)>[
      if (start != null && now != null) _row('Weight', 'kg', start, now.kg),
      for (final m in d.metrics)
        if ([for (final x in d.measures) if (x.of(m) != null) x.of(m)!] case final pts when pts.length > 1) pxMRow(m, pts.first, pts.last),
    ];
    return ChCard(children: [
      PxHead('First day vs now', '${pxDm(d.startDate)} → ${pxDm(now?.date ?? c.today)} · $weeks ${weeks == 1 ? 'week' : 'weeks'}'),
      if (rows.isEmpty) fdCapPx('Log your weight and measurements to compare them with day one.') else PxTable(heads: (pxDm(d.startDate), 'Now'), rows: rows),
      CaButton('Compare photos side by side', kind: CaBtnKind.out, small: true, icon: AppIcons.photo, onPressed: () => _compare(d)),
    ]);
  }

  (String, String, String, String, bool?) _row(String m, String u, double a, double b) =>
      (m, pxAmt(a, u), pxAmt(b, u), pxChg(b - a, u), b < a ? true : (b > a ? false : null));

  void _compare(PxData d) {
    if (d.sets.length < 2) {
      showPxToast(context, 'Add a second photo set first', 'Then compare it with your first one');
      return;
    }
    context.go('/progress/compare?a=${d.sets.first.id}&b=${d.sets.last.id}');
  }

  Widget _tabCard(PxData d, [String? tab]) => switch (tab ?? _tab) {
    'Body' => _body(d),
    'Strength' => _strength(d),
    _ => _weight(d),
  };

  // ─────────────────────────────── Weight (`px-wc`)

  Widget _weight(PxData d) {
    final all = d.weights;
    if (all.isEmpty) {
      return ChCard(children: [
        PxHead('No weigh-ins yet', 'Log your weight in the morning, before eating'),
        // a small button on the right, not the full width (Probid 2026-11-04)
        Align(
          alignment: Alignment.centerRight,
          child: CaButton('Log weight', icon: AppIcons.plus, small: true, expand: false, onPressed: () => showLogWeight(context, c)),
        ),
      ]);
    }
    final last = all.last;
    final days = _ranges[_range].$2;
    final from = days == 0 ? null : last.date.subtract(Duration(days: days - 1));
    final shown = from == null ? all : all.where((w) => !w.date.isBefore(from)).toList();
    final pts = shown.isEmpty ? [last] : shown;
    final wks = ((pts.last.date.difference(pts.first.date).inDays) / 7).round().clamp(1, 9999);
    final delta = pts.length < 2 ? 'First weigh-in' : '${pxChg(last.kg - pts.first.kg, 'kg')} in $wks ${wks == 1 ? 'wk' : 'wks'}';
    final sel = _sel == null ? null : pts.where((w) => DateUtils.isSameDay(w.date, _sel)).firstOrNull;
    final web = !context.isPhone;
    final mid = pts.first.date.add(Duration(days: pts.last.date.difference(pts.first.date).inDays ~/ 2));
    return ChCard(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 10, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Current', style: AppText.s(12, W.w7, color: AppColors.muted)),
            Text(pxAmt(last.kg, 'kg'), style: AppText.s(30, W.w8, ls: -.6, h: 1.1)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(8)),
          child: Text(delta, style: AppText.s(12.5, W.w7, color: AppColors.accentText)),
        ),
      ]),
      PxWeightChart(
        points: pts,
        goal: d.goal,
        selected: sel?.date,
        height: web ? 220 : 156,
        onPick: (w) => setState(() => _sel = sel != null && DateUtils.isSameDay(sel.date, w.date) ? null : w.date),
      ),
      Transform.translate(
        offset: const Offset(0, -6),
        child: Padding(
          padding: const EdgeInsets.only(left: 32),
          child: Row(children: [
            Text(pxDm(pts.first.date), style: AppText.s(11, W.w6, color: AppColors.muted)),
            const Spacer(),
            if (pts.length > 2) Text(pxDm(mid), style: AppText.s(11, W.w6, color: AppColors.muted)),
            if (pts.length > 2) const Spacer(),
            Text(pxDm(pts.last.date), style: AppText.s(11, W.w6, color: AppColors.muted)),
          ]),
        ),
      ),
      if (sel != null) _selected(d, sel) else fdCapPx('Tap a dot to see that weigh-in.'),
      Row(spacing: 6, children: [
        for (final (i, (n, _)) in _ranges.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == _range,
              child: Hover(
                onTap: () => setState(() => _range = i),
                builder: (_, h, _) => Container(
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == _range ? AppColors.text : (h ? AppColors.outlineHover : AppColors.white),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: i == _range ? AppColors.text : AppColors.line),
                  ),
                  child: Text(n, style: AppText.s(12.5, W.w7, color: i == _range ? AppColors.white : AppColors.text2)),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }

  Widget _selected(PxData d, PxWeight w) {
    final prev = d.weights.where((x) => x.date.isBefore(w.date)).lastOrNull;
    final start = d.startKg ?? d.weights.first.kg, goal = d.goal;
    final latest = DateUtils.isSameDay(w.date, d.last?.date);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Row(spacing: 10, children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.icAmberBg, borderRadius: BorderRadius.circular(10)),
            child: const AppIcon(pxScale, size: 16, color: AppColors.icAmberText),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text(pxWdm(w.date), style: AppText.s(13.5, W.w7)),
              Text('${pxAmt(w.kg, 'kg')}${latest ? ' · latest weigh-in' : ''}', style: AppText.s(12, W.w4, color: AppColors.muted)),
            ]),
          ),
          CaIconBtn(AppIcons.close, size: 30, tooltip: 'Close', onTap: () => setState(() => _sel = null)),
        ]),
        Row(spacing: 6, children: [
          Expanded(
            child: pxStatCell('Vs previous', prev == null ? '—' : pxChg(w.kg - prev.kg, 'kg'),
                prev == null ? 'First weigh-in' : '${pxDm(prev.date)} · ${pxAmt(prev.kg, 'kg')}', down: prev == null ? null : w.kg <= prev.kg),
          ),
          Expanded(child: pxStatCell('Since start', pxChg(w.kg - start, 'kg'), '${pxDm(d.startDate)} · ${pxAmt(start, 'kg')}', down: w.kg <= start)),
          Expanded(
            child: pxStatCell('To goal', goal == null ? '—' : (w.kg <= goal ? 'Reached' : '${pxK1(w.kg - goal)} kg'), goal == null ? 'No goal set' : 'Goal ${pxAmt(goal, 'kg')}'),
          ),
        ]),
      ]),
    );
  }

  // ─────────────────────────────── Body measurements

  Widget _body(PxData d) {
    final ms = d.measures;
    final cap = 'Next measurements are due with your week ${d.nextMeasureWeek} check-in on ${pxWdm(d.nextMeasure)}.';
    final log = CaButton('Log', kind: CaBtnKind.out, small: true, expand: false, icon: AppIcons.plus, onPressed: () => showLogMeasures(context, c));
    if (ms.isEmpty) {
      return ChCard(children: [
        PxHead('Body measurements', d.measureEvery == 1 ? 'Measured every week with your photo check-in' : 'Measured every ${d.measureEvery} weeks with your photo check-in', action: log),
        fdCapPx('No measurements yet. $cap'),
      ]);
    }
    final rows = <Widget>[];
    for (final m in d.metrics) {
      final pts = [for (final x in ms) if (x.of(m) != null) (x.date, x.of(m)!)];
      if (pts.isEmpty) continue;
      final first = pts.first, last = pts.last, diff = m.delta(first.$2, last.$2);
      double avg(List<double> v) => v.reduce((a, b) => a + b) / v.length;
      final top = pts.map((p) => avg(p.$2)).reduce((a, b) => a > b ? a : b);
      final open = _open == m.key;
      rows.add(Container(
        decoration: BoxDecoration(border: rows.isEmpty ? null : const Border(top: BorderSide(color: AppColors.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            button: true,
            expanded: open,
            child: Hover(
              onTap: () => setState(() => _open = open ? null : m.key),
              builder: (_, h, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(spacing: 10, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                      Text(m.label, style: AppText.s(14, W.w7, color: h ? AppColors.accentText : AppColors.text)),
                      Text('From ${m.amt(first.$2)} on ${pxDm(first.$1)}', style: AppText.s(12, W.w4, color: AppColors.muted)),
                    ]),
                  ),
                  Text(m.amt(last.$2), style: AppText.s(15, W.w8)),
                  pxPill(m.chg(first.$2, last.$2), diff < 0 ? PxTone.green : (diff > 0 ? PxTone.amber : PxTone.gray)),
                  AnimatedRotation(turns: open ? .5 : 0, duration: const Duration(milliseconds: 150), child: const AppIcon(AppIcons.chevronDown, size: 15, color: AppColors.muted)),
                ]),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(spacing: 6, children: [
                for (final (i, (dt, v)) in pts.reversed.indexed)
                  Row(spacing: 8, children: [
                    SizedBox(width: 52, child: Text(pxDm(dt), style: AppText.s(12, W.w6, color: AppColors.muted))),
                    Expanded(
                      child: Container(
                        height: 6,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(6)),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: top <= 0 ? 0 : (avg(v) / top).clamp(0.0, 1.0),
                            child: Container(decoration: BoxDecoration(color: i == 0 ? AppColors.accent : AppColors.pxHist, borderRadius: BorderRadius.circular(6))),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: m.pair ? 92 : 52, child: Text(m.amt(v), textAlign: TextAlign.right, style: AppText.s(12, W.w7))),
                  ]),
              ]),
            ),
        ]),
      ));
    }
    return ChCard(children: [
      PxHead('Body measurements', d.measureEvery == 1 ? 'Measured every week with your photo check-in' : 'Measured every ${d.measureEvery} weeks with your photo check-in', action: log),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      fdCapPx(cap),
    ]);
  }

  // ─────────────────────────────── Strength

  Widget _strength(PxData d) => ChCard(children: [
    const PxHead('Strength', 'Your best working set per lift'),
    if (d.lifts.isEmpty)
      fdCapPx('Finish a workout with weights and your best sets show here.')
    else
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, l) in d.lifts.indexed)
          Semantics(
            button: true,
            child: Hover(
              onTap: () => showLiftSheet(context, l),
              builder: (_, h, _) => Container(
                padding: EdgeInsets.only(top: i == 0 ? 2 : 10, bottom: 10),
                decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.line))),
                child: Row(spacing: 10, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                      CutText(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(14, W.w7, color: h ? AppColors.accentText : AppColors.text)),
                      Text('Best set ${l.bestSet}', style: AppText.s(12, W.w4, color: AppColors.muted)),
                    ]),
                  ),
                  PxSpark(l.series),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 76),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(pxAmt(l.series.lastOrNull?.kg ?? l.bestKg, 'kgs'), style: AppText.s(15, W.w8)),
                      Text('${pxChg(l.gain, 'kgs')} in ${l.weeks} ${l.weeks == 1 ? 'wk' : 'wks'}',
                          style: AppText.s(11.5, W.w7, color: l.gain >= 0 ? AppColors.okText : AppColors.amberText)),
                    ]),
                  ),
                  const AppIcon(AppIcons.chevronRight, size: 15, color: AppColors.muted),
                ]),
              ),
            ),
          ),
      ]),
  ]);

  // ─────────────────────────────── Photos

  Widget _photos(PxData d) {
    final latest = d.sets.lastOrNull;
    return ChCard(children: [
      PxHead(
        'Photos',
        latest == null ? 'No photos yet' : 'Latest set · ${pxDm(latest.date)}${latest.kg == null ? '' : ' · ${pxAmt(latest.kg!, 'kg')}'}',
        action: pxLink('All photos', () => context.go('/progress/photos')),
      ),
      Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
        for (final pose in pxPoses)
          Expanded(
            child: Semantics(
              button: true,
              label: '$pose photo',
              child: Hover(
                onTap: () => latest == null ? showAddPhotos(context, c, pose: pose) : showPhotoSheet(context, c, latest, pose),
                builder: (_, h, _) => Column(spacing: 5, children: [
                  PxTile(set: latest, pose: pose, selected: h && latest?.has(pose) == true),
                  Text(pose, style: AppText.s(12, W.w7, color: AppColors.text2)),
                ]),
              ),
            ),
          ),
      ]),
      Row(spacing: 8, children: [
        Expanded(child: CaButton('Add photos', kind: CaBtnKind.out, small: true, icon: AppIcons.camera, onPressed: () => showAddPhotos(context, c))),
        Expanded(child: CaButton('Compare', kind: CaBtnKind.out, small: true, icon: AppIcons.photo, onPressed: () => _compare(d))),
      ]),
    ]);
  }

  // ─────────────────────────────── Stat tiles

  /// Three tiles, each a value and one line that says what it means (Probid D19: "Workouts" alone was not clear).
  Widget _stats(PxData d) {
    final ws = d.measures.where((m) => m.v['waist'] != null).toList();
    final waist = ws.lastOrNull?.v['waist'];
    final waist0 = ws.length > 1 ? ws.first.v['waist'] : null;
    final lift = d.lifts.where((l) => l.name.toLowerCase().contains('bench')).firstOrNull ?? d.lifts.firstOrNull;
    final liftName = lift == null ? 'Best lift' : (lift.name.toLowerCase().contains('bench') ? 'Bench best' : '${lift.name.split(' ').last} best');
    final a = d.adherence, wk = a.weeks.lastOrNull;
    String signed(num v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${pxAmt(v.abs().toDouble(), 'cm')}';
    Widget tile(String l, String v, String sub, VoidCallback onTap, {Color? subInk}) => Expanded(
      child: Semantics(
        button: true,
        child: Hover(
          onTap: onTap,
          builder: (_, h, _) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: h ? AppColors.line2 : AppColors.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              CutText(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w7, color: AppColors.muted)),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: AppText.s(18, W.w8))),
              CutText(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(11, W.w6, color: subInk ?? AppColors.muted, h: 1.3)),
            ]),
          ),
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        tile(
          'Waist',
          waist == null ? '—' : pxAmt(waist, 'cm'),
          waist == null ? 'Not measured yet' : (waist0 == null ? 'First measure' : '${signed(waist - waist0)} since start'),
          () => setState(() {
            _tab = 'Body';
            _open = 'waist';
          }),
          subInk: waist != null && waist0 != null && waist < waist0 ? AppColors.okText : null,
        ),
        tile(
          'Workouts done',
          '${a.done}',
          wk == null ? (a.planned == 0 ? 'No plan yet' : 'of ${a.planned} planned') : 'This week ${wk.done} of ${wk.planned}',
          () => showWorkoutsSheet(context, d),
        ),
        tile(liftName, lift == null ? '—' : pxAmt(lift.bestKg, 'kgs'), lift == null ? 'No weights logged yet' : 'Heaviest set so far', () => setState(() => _tab = 'Strength')),
      ]),
    );
  }

  // ─────────────────────────────── Adherence

  /// Adherence (Probid 2026-11-04): the Home card's calculation (workouts, meals, check-ins, habits), one bar a week
  /// from the week the plans started; tap a bar to see that week below. Nothing assigned: one plain line.
  Widget _adherence(PxData d) {
    final a = d.adherence;
    final wk = a.weeks;
    if (a.planSince == null || wk.isEmpty) {
      return ChCard(children: [
        PxHead('Adherence', 'Shows once ${d.coach} assigns your plan'),
      ]);
    }
    Color tone(double r) => r >= .8 ? AppColors.okSolid : (r >= .5 ? AppColors.amberSolid : AppColors.badText);
    final sel = (_week ?? wk.length - 1).clamp(0, wk.length - 1);
    final w = wk[sel], thisWeek = sel == wk.length - 1;
    final barH = !context.isPhone ? 80.0 : 64.0;
    final end = w.start.add(const Duration(days: 6));
    return ChCard(children: [
      PxHead(
        'Adherence',
        'Your plans since ${pxDm(a.planSince!)}',
        action: a.overallPct == null ? null : pxPill('${a.overallPct}% overall', PxTone.green),
      ),
      Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 6, children: [
        for (final (i, x) in wk.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == sel,
              label: 'Week of ${pxDm(x.start)}${x.pct == null ? '' : ', ${x.pct}%'}',
              child: Hover(
                onTap: () => setState(() => _week = i),
                builder: (_, h, _) {
                  final on = i == sel, lo = (x.pct ?? 0) < 85;
                  final fill = on ? (lo ? AppColors.pxBarLoOn : AppColors.accent) : (lo ? AppColors.pxBarLo : AppColors.pxBar);
                  return Column(spacing: 4, children: [
                    Text(x.pct == null ? '—' : '${x.pct}%', style: AppText.s(11, W.w7, color: on ? AppColors.text : AppColors.muted)),
                    Container(
                      constraints: const BoxConstraints(maxWidth: 40),
                      height: barH,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.sub,
                        borderRadius: BorderRadius.circular(8),
                        border: on ? Border.all(color: AppColors.accent, width: 1.5) : null,
                      ),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: ((x.pct ?? 0) / 100).clamp(0.0, 1.0),
                          widthFactor: 1,
                          child: Container(decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(6))),
                        ),
                      ),
                    ),
                    Text(i == wk.length - 1 ? 'This wk' : pxDm(x.start), maxLines: 1, style: AppText.s(10.5, W.w7, color: on ? AppColors.text : AppColors.muted)),
                  ]);
                },
              ),
            ),
          ),
      ]),
      // The picked week, like the Home card: big %, then one line per part.
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          Text(thisWeek ? 'This week · ${pxDm(w.start)} – ${pxDm(end)}' : 'Week of ${pxDm(w.start)} – ${pxDm(end)}',
              style: AppText.s(12.5, W.w7, color: AppColors.text2)),
          if (w.pct == null)
            Text('Nothing was planned this week.', style: AppText.s(13, W.w5, color: AppColors.muted))
          else ...[
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, spacing: 8, children: [
              Text('${w.pct}%', style: AppText.s(26, W.w8, ls: -0.5, color: tone(w.pct! / 100))),
              Flexible(child: Text('${w.itemsDone} of ${w.itemsPlanned} done${thisWeek ? ' so far' : ''}', style: AppText.s(13, W.w6, color: AppColors.muted))),
            ]),
            for (final p in w.parts.where((p) => p.planned > 0))
              Row(spacing: 10, children: [
                SizedBox(width: 82, child: Text(p.label, style: AppText.s(12.5, W.w6, color: AppColors.text2))),
                Expanded(child: ChBar(p.done / p.planned, color: tone(p.done / p.planned), height: 5)),
                SizedBox(width: 48, child: Text('${p.done}/${p.planned}', textAlign: TextAlign.right, style: AppText.s(12.5, W.w7, tabular: true))),
              ]),
          ],
        ]),
      ),
    ]);
  }
}

/// "Feb 2027"
abstract final class DateFormatShort {
  static const _m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String month(DateTime d) => '${_m[d.month - 1]} ${d.year}';
}

/// Loading spinner, or the offline / error card with Try again.
Widget pxLoading(Object? error, Future<void> Function() retry, String what) => Center(
  child: error == null
      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.accent))
      : Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
            Text('Could not load $what', style: AppText.s(15, W.w7)),
            Text('Check your internet and try again', textAlign: TextAlign.center, style: AppText.s(13, W.w4, color: AppColors.muted)),
            CaButton('Try again', kind: CaBtnKind.out, expand: false, onPressed: retry),
          ]),
        ),
);

/// A table row for one measurement line (a pair shows "29.5 · 30", no unit, to fit the column).
(String, String, String, String, bool?) pxMRow(PxMetric m, List<double> a, List<double> b) {
  final d = m.delta(a, b);
  return (m.label, m.amt(a, unit: !m.pair), m.amt(b, unit: !m.pair), m.pair ? m.chg(a, b).replaceAll(' ${m.unit}', '') : m.chg(a, b), d < 0 ? true : (d > 0 ? false : null));
}

/// `fd-cap`
Widget fdCapPx(String t) => Text(t, style: AppText.s(12.5, W.w4, color: AppColors.muted, h: 1.45));
