import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../home/home_model.dart' show inNum;
import '../train/exercise_details.dart';
import '../train/train_history.dart' show HistSkeleton, histPage, histTile;

/// My package (Probid 19 Dec 2026): its own page, not a card on Profile. Current, Upcoming (assigned, not started)
/// and Past packages; a package opens its detail (workout, meal plan, supplements, habits); the workout and the meal
/// plan open week by week: what was planned, what the coach changed from the week before, and what the client did
/// (Done / Missed, meals logged). No money is shown to the client. The admin and the coach open the same plan pages
/// from the client profile → Package ([showPackagePlan]).

DateTime _d(Object? v) => DateTime.tryParse('$v') ?? DateTime.now();
String _range(Object? a, Object? b) {
  final x = _d(a), y = _d(b);
  return x.year == y.year ? '${DateFormat('d MMM').format(x)} – ${DateFormat('d MMM y').format(y)}' : '${DateFormat('d MMM y').format(x)} – ${DateFormat('d MMM y').format(y)}';
}

Widget _pill(String t, Color bg, Color fg) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
  child: Text(t, style: AppText.s(11.5, W.w7, color: fg)),
);

/// The package's status as the client reads it.
Widget packagePill(Map p) => switch ('${p['status']}') {
  'ending_soon' => _pill('Ending soon', AppColors.amberBg, AppColors.amberText),
  'active' => _pill('Active', AppColors.okBg, AppColors.okText),
  'scheduled' => _pill('Starts ${DateFormat('EEE d MMM').format(_d(p['start_date']))}', AppColors.accentSoft, AppColors.accentText),
  'draft' => _pill('Draft', AppColors.sub, AppColors.text2),
  _ => _pill('Completed', AppColors.sub, AppColors.text2),
};

Widget _card({required Widget child, VoidCallback? onTap, EdgeInsets padding = const EdgeInsets.all(14)}) => onTap == null
    ? Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        child: child,
      )
    : Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          padding: padding,
          decoration: BoxDecoration(
            color: h ? AppColors.outlineHover : AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: h ? AppColors.line2 : AppColors.line),
          ),
          child: child,
        ),
      );

Widget _head(String t, {String? sub}) => Padding(
  padding: const EdgeInsets.only(top: 6, bottom: 10),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    spacing: 8,
    children: [
      Text(t, style: AppText.s(17, W.w8, ls: -0.2)),
      if (sub != null)
        Flexible(
          child: Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.s(12.5, W.w6, color: AppColors.muted),
          ),
        ),
    ],
  ),
);

Widget _errorBox(String msg, VoidCallback again) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 24),
  child: Column(
    spacing: 10,
    children: [
      Text(
        msg,
        textAlign: TextAlign.center,
        style: AppText.s(13.5, W.w5, color: AppColors.muted),
      ),
      CaButton('Try again', kind: CaBtnKind.out, small: true, expand: false, onPressed: again),
    ],
  ),
);

String _msg(ApiError e, String what) => e.offline ? 'You are offline. Connect to see $what.' : (e.status == 403 ? e.message : 'Could not load $what. Try again.');

// ─────────────────────────────── My package: current, upcoming, past

class MyPackageScreen extends StatefulWidget {
  const MyPackageScreen({super.key});
  @override
  State<MyPackageScreen> createState() => _MyPackageScreenState();
}

class _MyPackageScreenState extends State<MyPackageScreen> {
  Map? _d0;
  String? _error;
  final _past = <Map>[];
  int _pastCount = 0;
  bool _more = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/package/');
      if (!mounted) return;
      setState(() {
        _d0 = j;
        _past
          ..clear()
          ..addAll([for (final x in (j['history'] as List? ?? const [])) x as Map]);
        _pastCount = (j['history_count'] as num?)?.toInt() ?? _past.length;
        _error = null;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = _msg(e, 'your package'));
    }
  }

  Future<void> _morePast() async {
    if (_more) return;
    setState(() => _more = true);
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/package/past/', query: {'offset': _past.length});
      if (mounted) setState(() => _past.addAll([for (final x in (j['results'] as List? ?? const [])) x as Map]));
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not load more', sub: e.message, kind: ToastKind.info);
    } finally {
      if (mounted) setState(() => _more = false);
    }
  }

  void _open(Map p) => context.go('/package/${p['id']}');

  @override
  Widget build(BuildContext context) {
    final d = _d0;
    final cur = d?['current'] as Map?;
    final up = [for (final x in (d?['upcoming'] as List? ?? const [])) x as Map];
    final children = <Widget>[
      if (d == null && _error != null)
        _errorBox(_error!, _load)
      else if (d == null)
        const HistSkeleton(cards: 2, lines: 2)
      else ...[
        if (cur == null && up.isEmpty && _past.isEmpty) const CaEmpty(icon: AppIcons.archive, title: 'No package yet', sub: 'Your coach sets up your package and your plans come with it.'),
        if (cur != null) ...[_head('Current'), _current(cur), const SizedBox(height: 14)],
        if (up.isNotEmpty) ...[
          _head('Upcoming', sub: up.length == 1 ? 'assigned, starts soon' : '${up.length} packages'),
          for (final p in up) Padding(padding: const EdgeInsets.only(bottom: 10), child: _row(p, upcoming: true)),
          const SizedBox(height: 4),
        ],
        if (_past.isNotEmpty) ...[
          _head('Past', sub: '$_pastCount ${_pastCount == 1 ? 'package' : 'packages'}'),
          for (final p in _past) Padding(padding: const EdgeInsets.only(bottom: 10), child: _row(p)),
          if (_past.length < _pastCount)
            Center(
              child: CaButton(_more ? 'Loading…' : 'Show more', kind: CaBtnKind.out, small: true, expand: false, onPressed: _more ? null : _morePast),
            ),
        ],
      ],
    ];
    return RefreshIndicator(
      color: AppColors.accent,
      onRefresh: _load,
      child: histPage(context, title: 'My package', sub: 'Your plans: now, next and before', backTip: context.isPhone ? 'More' : 'My account', onBack: () => context.go('/more'), children: children),
    );
  }

  Widget _current(Map p) {
    final weeks = (p['weeks'] as num?)?.toInt() ?? 1, week = (p['week'] as num?)?.toInt() ?? 1;
    final left = (p['days_left'] as num?)?.toInt() ?? 0;
    return _card(
      onTap: () => _open(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text('${p['name']}', style: AppText.s(18, W.w8, ls: -0.18)),
                    Text(
                      [if ('${p['service_type'] ?? ''}'.isNotEmpty) '${p['service_type']}', _range(p['start_date'], p['end_date'])].join(' · '),
                      style: AppText.s(12.5, W.w5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              packagePill(p),
              AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.chevron),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text('Week $week of $weeks', style: AppText.s(13, W.w7))),
              Text(left <= 0 ? 'Ends today' : '$left day${left == 1 ? '' : 's'} left', style: AppText.s(13, W.w7, color: left <= 15 ? AppColors.amberText : AppColors.muted)),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(value: (week / weeks).clamp(0.0, 1.0), minHeight: 7, backgroundColor: AppColors.barTrack, color: AppColors.accent),
          ),
          _gives(p),
        ],
      ),
    );
  }

  Widget _row(Map p, {bool upcoming = false}) {
    return _card(
      onTap: () => _open(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 12,
            children: [
              histTile(upcoming ? AppIcons.calendar : AppIcons.archive, bg: upcoming ? AppColors.accentSoft : AppColors.sub, fg: upcoming ? AppColors.accentText : AppColors.text2, size: 38),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(15.5, W.w7)),
                    Text(
                      upcoming ? 'Starts ${DateFormat('EEE d MMM').format(_d(p['start_date']))} · ${p['weeks']} weeks' : _range(p['start_date'], p['end_date']),
                      style: AppText.s(12.5, W.w5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              if (!upcoming) packagePill(p),
              AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.chevron),
            ],
          ),
          _gives(p),
        ],
      ),
    );
  }

  /// One line of what the package gives: "Workout · Meal plan · Supplements · 2 habits".
  static Widget _gives(Map p) {
    final pl = (p['plans'] as Map?) ?? const {};
    final h = (pl['habits'] as List?)?.length ?? 0;
    final bits = [
      if (pl['workout'] != null) '${(pl['workout'] as Map)['name']}',
      if (pl['meal'] != null) '${(pl['meal'] as Map)['name']}',
      if (pl['supplements'] != null) 'Supplements',
      if (h > 0) '$h habit${h == 1 ? '' : 's'}',
    ];
    if (bits.isEmpty) return const SizedBox.shrink();
    return Text(
      bits.join(' · '),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppText.s(12.5, W.w6, color: AppColors.text2),
    );
  }
}

// ─────────────────────────────── One package

class PackageDetailScreen extends StatefulWidget {
  const PackageDetailScreen({super.key, required this.id});
  final String id;
  @override
  State<PackageDetailScreen> createState() => _PackageDetailScreenState();
}

class _PackageDetailScreenState extends State<PackageDetailScreen> {
  Map? _p;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/package/${widget.id}/');
      if (mounted) setState(() => (_p = j, _error = null));
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = _msg(e, 'this package'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return histPage(
      context,
      title: p == null ? 'Package' : '${p['name']}',
      sub: p == null ? null : _range(p['start_date'], p['end_date']),
      backTip: 'My package',
      onBack: () => context.go('/package'),
      children: [
        if (p == null && _error != null)
          _errorBox(_error!, _load)
        else if (p == null)
          const HistSkeleton(cards: 3, lines: 1)
        else
          ...PackageDetailBody.of(context, p, onOpen: (kind) => context.go('/package/${widget.id}/$kind')),
      ],
    );
  }
}

/// The detail's body: status, the plans (each opens week by week), supplements, habits, plan changes.
class PackageDetailBody {
  static List<Widget> of(BuildContext context, Map p, {required void Function(String kind) onOpen}) {
    final pl = (p['plans'] as Map?) ?? const {};
    final w = pl['workout'] as Map?, m = pl['meal'] as Map?;
    final supps = [for (final x in (p['supplements'] as List? ?? const [])) x as Map];
    final habits = [for (final x in (p['habits'] as List? ?? const [])) x as Map];
    final changes = [for (final x in (p['changes'] as List? ?? const [])) x as Map];
    final status = '${p['status']}';
    final weeks = (p['weeks'] as num?)?.toInt() ?? 0;
    Widget plan(AppIconData ic, Color bg, Color fg, String label, String name, String kind) => _card(
      onTap: () => onOpen(kind),
      child: Row(
        spacing: 12,
        children: [
          histTile(ic, bg: bg, fg: fg, size: 38),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                Text(label, style: AppText.s(12, W.w6, color: AppColors.muted)),
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w7)),
                Text('See week by week', style: AppText.s(12, W.w6, color: AppColors.accentText)),
              ],
            ),
          ),
          AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.chevron),
        ],
      ),
    );
    return [
      Row(
        spacing: 8,
        children: [
          packagePill(p),
          Flexible(
            child: Text(
              [if ('${p['service_type'] ?? ''}'.isNotEmpty) '${p['service_type']}', '$weeks weeks', if (p['week'] != null && status != 'completed') 'week ${p['week']} now'].join(' · '),
              style: AppText.s(12.5, W.w6, color: AppColors.muted),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      _head('What\'s in this package'),
      if (w != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: plan(AppIcons.dumbbell, AppColors.accentSoft, AppColors.accentText, 'Workout plan', '${w['name']}', 'workout')),
      if (m != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: plan(AppIcons.food, AppColors.okBg, AppColors.okText, 'Meal plan', '${m['name']}', 'meals')),
      if (supps.isNotEmpty) ...[
        const SizedBox(height: 4),
        _head('Supplements', sub: (pl['supplements'] as Map?)?['name'] as String?),
        _card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [for (final s in supps) _line(AppIcons.pill, '${s['name']}', '${s['line']}')]),
        ),
        const SizedBox(height: 10),
      ],
      if (habits.isNotEmpty) ...[
        _head('Habits'),
        _card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [for (final h in habits) _line(AppIcons.checkCircle, '${h['name']}', '${h['line']}')]),
        ),
        const SizedBox(height: 10),
      ],
      if (w == null && m == null && supps.isEmpty && habits.isEmpty) const CaEmpty(icon: AppIcons.archive, title: 'No plans in this package', sub: 'Plans your coach adds show here.'),
      if (changes.isNotEmpty) ...[
        _head('Plan changes'),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (final ch in changes.reversed)
                _line(AppIcons.swap, '${ch['label']}: ${ch['from']} → ${ch['to']}', ch['on'] == null ? '' : 'Changed on ${DateFormat('d MMM y').format(_d(ch['on']))}'),
            ],
          ),
        ),
      ],
    ];
  }

  static Widget _line(AppIconData ic, String a, String b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: AppIcon(ic, size: 16, color: AppColors.text2),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 1,
          children: [
            Text(a, style: AppText.s(14, W.w6)),
            if (b.isNotEmpty) Text(b, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
          ],
        ),
      ),
    ],
  );
}

// ─────────────────────────────── Workout / meal plan, week by week

class PackagePlanScreen extends StatelessWidget {
  const PackagePlanScreen({super.key, required this.id, required this.kind});
  final String id, kind;

  @override
  Widget build(BuildContext context) => PackagePlanView(
    base: 'me/package/$id/',
    kind: kind,
    page: (title, sub, children) => histPage(context, title: title, sub: sub, backTip: 'Package', onBack: () => context.go('/package/$id'), children: children),
    openLog: (wid) => context.go('/train/history/$wid?from=${Uri.encodeComponent('/package/$id/$kind')}'),
  );
}

/// Staff: the same plan pages from the client profile → Package, in a wide drawer (a sheet on a phone).
Future<void> showPackagePlan(BuildContext context, {required String base, required String kind, required String title}) => showAppDrawer(
  context,
  title: title,
  sub: kind == 'meals' ? 'Meal plan · week by week' : 'Workout plan · week by week',
  wide: true,
  builder: (_) => PackagePlanView(
    base: base,
    kind: kind,
    page: (_, _, children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  ),
);

class PackagePlanView extends StatefulWidget {
  const PackagePlanView({super.key, required this.base, required this.kind, required this.page, this.openLog});

  /// `me/package/<id>/` (client) or `clients/<cid>/packages/<id>/` (staff).
  final String base;

  /// workout | meals
  final String kind;
  final Widget Function(String title, String? sub, List<Widget> children) page;

  /// Client: a done workout opens its page; staff: null (no tap).
  final void Function(String id)? openLog;
  @override
  State<PackagePlanView> createState() => _PackagePlanViewState();
}

class _PackagePlanViewState extends State<PackagePlanView> {
  Map? _j;
  String? _error;
  int _week = -1;
  int? _open;
  int _day = -1;

  bool get _meals => widget.kind == 'meals';
  final _chipScroll = ScrollController();
  final _chipKeys = <int, GlobalKey>{};

  /// Scroll the week chips so chip [i] starts at the left edge ([animate]: on a tap, the tapped one to the middle).
  void _showChip(int i, {bool animate = false}) {
    final ctx = _chipKeys[i]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, alignment: animate ? .5 : 0, duration: animate ? const Duration(milliseconds: 250) : Duration.zero, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _chipScroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final j = await Services.api.get<Map<String, dynamic>>('${widget.base}${_meals ? 'meals' : 'workout'}/');
      if (!mounted) return;
      final weeks = (j['weeks'] as List? ?? const []);
      setState(() {
        _j = j;
        _error = null;
        if (_week < 0) {
          final i = weeks.indexWhere((w) => (w as Map)['state'] == 'this');
          _week = i >= 0 ? i : (weeks.every((w) => (w as Map)['state'] == 'done') ? weeks.length - 1 : 0);
          if (_week < 0) _week = 0;
          // this week: today's day is open; the chips scroll to the week shown
          final days = i >= 0 ? ((weeks[i] as Map)['days'] as List? ?? const []) : const [];
          final t = days.indexWhere((d) => DateUtils.isSameDay(_d((d as Map)['date']), DateTime.now()));
          _open = t >= 0 ? t : null;
          // the week shown starts the row, with the whole week before it in front (never a cut chip, Probid 19 Dec)
          WidgetsBinding.instance.addPostFrameCallback((_) => _showChip(_week > 0 ? _week - 1 : 0));
        }
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = _msg(e, 'this plan'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = _j;
    final title = j == null ? (_meals ? 'Meal plan' : 'Workout plan') : (_meals ? '${(j['plan'] as Map?)?['name'] ?? 'Meal plan'}' : '${j['plan'] ?? 'Workout plan'}');
    final pk = (j?['package'] as Map?) ?? const {};
    final children = <Widget>[if (j == null && _error != null) _errorBox(_error!, _load) else if (j == null) const HistSkeleton(cards: 3, lines: 2) else ..._body(j)];
    return widget.page(title, pk['weeks'] == null ? null : packageLength((pk['weeks'] as num).toInt()), children);
  }

  List<Widget> _body(Map j) {
    final weeks = [for (final x in (j['weeks'] as List? ?? const [])) x as Map];
    if (weeks.isEmpty || (_meals && j['plan'] == null)) {
      return [const CaEmpty(icon: AppIcons.archive, title: 'No plan here', sub: 'This package has no plan of this kind.')];
    }
    final w = weeks[_week.clamp(0, weeks.length - 1)];
    return [_chips(weeks), const SizedBox(height: 14), _weekHead(w), const SizedBox(height: 12), if (_meals) ..._mealWeek(j, w) else ..._workoutWeek(w)];
  }

  Widget _chips(List<Map> weeks) => SizedBox(
    height: 36,
    // all chips built (a package is at most 52 weeks), so any chip can be scrolled to
    child: SingleChildScrollView(
      controller: _chipScroll,
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 8, children: [for (var i = 0; i < weeks.length; i++) _chip(weeks, i)]),
    ),
  );

  Widget _chip(List<Map> weeks, int i) {
    final w = weeks[i], on = i == _week;
    final st = '${w['state']}';
    return Semantics(
      key: _chipKeys.putIfAbsent(i, GlobalKey.new),
      button: true,
      selected: on,
      label: 'Week ${w['number']}',
      child: Hover(
        onTap: () {
          setState(() => (_week = i, _open = null, _day = -1));
          _showChip(i, animate: true);
        },
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.accent : (h ? AppColors.outlineHover : AppColors.white),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? AppColors.accent : AppColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              if (st == 'done') AppIcon(AppIcons.check, size: 13, color: on ? AppColors.white : AppColors.okText, stroke: 2.4),
              if (st == 'this')
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: on ? AppColors.white : AppColors.accent, shape: BoxShape.circle),
                ),
              Text('Week ${w['number']}', style: AppText.s(13, W.w7, color: on ? AppColors.white : AppColors.text)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _weekHead(Map w) {
    final st = '${w['state']}';
    final (label, bg, fg) = switch (st) {
      'done' => ('Done', AppColors.sub, AppColors.text2),
      'this' => ('This week', AppColors.accentSoft, AppColors.accentText),
      _ => ('Coming', AppColors.purpleBg, AppColors.purpleText),
    };
    final changes = [for (final c in (w['changes'] as List? ?? const [])) '$c'];
    final n = (w['number'] as num?)?.toInt() ?? 1;
    final String compare;
    if (_meals) {
      // only real changes are named (Probid 19 Dec: no "Same as week 4" / "No change" lines)
      compare = changes.isEmpty ? '' : '${changes.length} ${changes.length == 1 ? 'change' : 'changes'} this week';
    } else {
      compare = n == 1 || changes.isEmpty ? '' : '${changes.length} ${changes.length == 1 ? 'change' : 'changes'} from week ${n - 1}';
    }
    final did = _meals
        ? ((w['planned'] as num? ?? 0) > 0 ? '${w['logged']} of ${w['planned']} meals logged' : '')
        : ((w['planned'] as num? ?? 0) > 0 && st != 'later' ? '${w['done']} of ${w['planned']} workouts done' : ((w['planned'] as num? ?? 0) > 0 ? '${w['planned']} workouts planned' : ''));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          spacing: 8,
          children: [
            Text('Week $n', style: AppText.s(18, W.w8, ls: -0.2)),
            _pill(label, bg, fg),
            const Spacer(),
            Text('${w['label']}', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
          ],
        ),
        if (compare.isNotEmpty || did.isNotEmpty) Text([if (did.isNotEmpty) did, if (compare.isNotEmpty) compare].join(' · '), style: AppText.s(13, W.w6, color: AppColors.text2)),
        if (changes.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.amberBg, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    AppIcon(AppIcons.swap, size: 16, color: AppColors.amberText),
                    Text(_meals ? 'What changed this week' : 'What changed from week ${n - 1}', style: AppText.s(14, W.w8)),
                  ],
                ),
                for (final c in changes)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(color: AppColors.amberSolid, shape: BoxShape.circle),
                        ),
                      ),
                      Expanded(
                        child: Text(c, style: AppText.s(13.5, W.w5, color: AppColors.text)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // ── workout

  List<Widget> _workoutWeek(Map w) {
    final days = [for (final x in (w['days'] as List? ?? const [])) x as Map];
    if (days.isEmpty) return [const CaEmpty(icon: AppIcons.dumbbell, title: 'No workout plan this week', sub: 'Your coach had no workout plan in this week.')];
    final changes = [for (final c in (w['changes'] as List? ?? const [])) '$c'];
    return [for (final (i, d) in days.indexed) Padding(padding: const EdgeInsets.only(bottom: 10), child: _dayCard(i, d, changes))];
  }

  Widget _dayCard(int i, Map d, List<String> changes) {
    final date = _d(d['date']);
    final st = '${d['status']}';
    final ex = [for (final x in (d['exercises'] as List? ?? const [])) x as Map];
    final done = [for (final x in (d['done'] as List? ?? const [])) x as Map];
    // sets done per exercise over the day's workouts; exercises done that were not in the plan go under "Added"
    final didBy = <String, List<String>>{};
    final extraMap = <String, Map>{};
    final planned = {for (final e in ex) '${e['id']}'};
    for (final x in done) {
      for (final e in (x['exercises'] as List? ?? const [])) {
        final m = e as Map, id = '${m['id']}';
        didBy.putIfAbsent(id, () => []).addAll([for (final t in (m['sets'] as List? ?? const [])) '$t']);
        if (!planned.contains(id)) extraMap[id] = {'id': m['id'], 'name': m['name'], 'sets': didBy[id]};
      }
    }
    final extra = extraMap.values.toList();
    final open = _open == i;
    final wd = DateFormat('E').format(date);
    final changed = changes.any((c) => c.startsWith('$wd:'));
    final (icon, bg, fg) = switch (st) {
      'done' => (AppIcons.checkCircle, AppColors.okBg, AppColors.okText),
      'missed' => (AppIcons.missed, AppColors.amberBg, AppColors.amberText),
      'rest' => (AppIcons.moon, AppColors.purpleBg, AppColors.purpleText),
      'today' => (AppIcons.dumbbell, AppColors.accentSoft, AppColors.accentText),
      _ => (AppIcons.dumbbell, AppColors.tnBlueBg, AppColors.accent),
    };
    final pill = switch (st) {
      'done' => _pill('Done', AppColors.okBg, AppColors.okText),
      'missed' => _pill('Missed', AppColors.amberBg, AppColors.amberText),
      'today' => _pill('Today', AppColors.accentSoft, AppColors.accentText),
      _ => null,
    };
    final canOpen = ex.isNotEmpty || done.isNotEmpty || '${d['rest_note'] ?? ''}'.isNotEmpty;
    return _card(
      onTap: canOpen ? () => setState(() => _open = open ? null : i) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 0,
        children: [
          Row(
            spacing: 12,
            children: [
              histTile(icon, bg: bg, fg: fg, size: 36),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text('${d['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w7)),
                    Text(
                      [DateFormat('EEEE d MMM').format(date), if (ex.isNotEmpty) '${ex.length} exercise${ex.length == 1 ? '' : 's'}', if (changed) 'changed'].join(' · '),
                      style: AppText.s(12.5, W.w5, color: changed ? AppColors.amberText : AppColors.muted),
                    ),
                  ],
                ),
              ),
              ?pill,
              if (canOpen)
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOutCubic,
                  child: AppIcon(AppIcons.chevronDown, size: 16, color: AppColors.chevron),
                ),
            ],
          ),
          // the accordion opens and closes smoothly: the height grows while the rows fade in (Probid 19 Dec)
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 300),
            sizeCurve: Curves.easeInOutCubic,
            firstCurve: Curves.easeOut,
            secondCurve: Curves.easeIn,
            crossFadeState: open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Container(height: 1, color: AppColors.line),
                  if ('${d['rest_note'] ?? ''}'.isNotEmpty) _restNote('${d['rest_note']}'),
                  for (final e in ex)
                    _exTap(
                      e,
                      (h) => Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: changes.any((c) => c.startsWith('$wd:') && c.contains('${e['name']}')) ? AppColors.amberSolid : AppColors.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 1,
                              children: [
                                Text(
                                  [if ('${e['circuit'] ?? ''}'.isNotEmpty) '${e['circuit']} ·', if ('${e['group'] ?? ''}'.isNotEmpty) '${e['group']} ·', '${e['name']}'].join(' '),
                                  style: AppText.s(14, W.w6, color: h ? AppColors.accentText : AppColors.text),
                                ),
                                Text(
                                  ['${e['line']}', if ((e['rest'] as num? ?? 0) > 0) 'rest ${e['rest']} s', if ('${e['note'] ?? ''}'.isNotEmpty) '${e['note']}'].join(' · '),
                                  style: AppText.s(12.5, W.w5, color: AppColors.muted),
                                ),
                                // what was really done, right under the plan (Probid 19 Dec: one list, not two)
                                if (didBy['${e['id']}'] != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      spacing: 6,
                                      children: [
                                        Padding(padding: const EdgeInsets.only(top: 2), child: AppIcon(AppIcons.check, size: 12, color: AppColors.okText, stroke: 2.4)),
                                        Expanded(child: Text(didBy['${e['id']}']!.join(', '), style: AppText.s(12.5, W.w6, color: AppColors.okText))),
                                      ],
                                    ),
                                  )
                                else if (done.isNotEmpty)
                                  Text('Not done', style: AppText.s(12.5, W.w6, color: AppColors.amberText)),
                              ],
                            ),
                          ),
                          AppIcon(AppIcons.chevronRight, size: 14, color: AppColors.chevron),
                        ],
                      ),
                    ),
                  if (extra.isNotEmpty) _didList(extra),
                  for (final x in done) _doneRow(x),
                  if (st == 'missed') Text('Not logged', style: AppText.s(13, W.w6, color: AppColors.amberText)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A rest day's coach note, written plainly: a small steps icon, "REST DAY" and the note (no box).
  Widget _restNote(String note) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: AppIcon(AppIcons.steps, size: 17, color: AppColors.purpleText),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text('ON THIS REST DAY', style: AppText.s(11, W.w7, color: AppColors.purpleText, ls: .5)),
            Text(note, style: AppText.s(14, W.w6, color: AppColors.text, h: 1.4)),
          ],
        ),
      ),
    ],
  );

  /// Staff open the client's numbers on the exercise page; the client opens their own.
  String? get _clientId => widget.base.startsWith('clients/') ? widget.base.split('/')[1] : null;

  /// An exercise row: tap opens the exercise page (About, History, Charts, Records), Probid 19 Dec.
  Widget _exTap(Map e, Widget Function(bool hover) child) => '${e['id'] ?? ''}'.isEmpty
      ? child(false)
      : Hover(
          onTap: () => showExerciseDetails(context, exerciseId: '${e['id']}', name: '${e['name']}', clientId: _clientId),
          builder: (_, h, _) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: child(h)),
        );

  /// What the client did in a done workout: each exercise and its sets ("60 kg × 8, 60 kg × 6").
  /// Exercises done that were not in the plan ("Added"), each with its sets.
  Widget _didList(List<Map> list) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text('ADDED', style: AppText.over),
        for (final e in list)
          _exTap(
            e,
            (h) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: AppIcon(AppIcons.check, size: 13, color: AppColors.okText, stroke: 2.4),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      Text('${e['name']}', style: AppText.s(14, W.w6, color: h ? AppColors.accentText : AppColors.text)),
                      Text([for (final t in (e['sets'] as List? ?? const [])) '$t'].join(', '), style: AppText.s(12.5, W.w5, color: AppColors.text2)),
                    ],
                  ),
                ),
                AppIcon(AppIcons.chevronRight, size: 14, color: AppColors.chevron),
              ],
            ),
          ),
      ],
    );
  }

  /// The whole workout in one quiet line under the exercises (no name again): "Full workout · 55 min · 16 sets".
  Widget _doneRow(Map x) {
    final on = x['on'] == null ? null : _d(x['on']);
    final line = ['Full workout', if (x['minutes'] != null) '${x['minutes']} min', '${x['sets']} sets', if (on != null) 'done ${DateFormat('EEE d MMM').format(on)}'].join(' · ');
    Widget row(bool h) => Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
      child: Row(
        spacing: 8,
        children: [
          AppIcon(AppIcons.checkCircle, size: 15, color: AppColors.okText),
          Expanded(child: Text(line, style: AppText.s(13, W.w6, color: h ? AppColors.accentText : AppColors.text2))),
          if (widget.openLog != null) AppIcon(AppIcons.chevronRight, size: 14, color: AppColors.chevron),
        ],
      ),
    );
    return widget.openLog == null ? row(false) : Hover(onTap: () => widget.openLog!('${x['id']}'), builder: (_, h, _) => row(h));
  }


  // ── meals

  List<Widget> _mealWeek(Map j, Map w) {
    // a finished week shows the plan as it was that week; this week and later: the plan now
    final plan = (w['plan'] as Map?) ?? (j['plan'] as Map);
    final meals = [for (final x in (plan['meals'] as List? ?? const [])) x as Map];
    final ownDays = {
      for (final m in meals)
        if (m['weekday'] != null) (m['weekday'] as num).toInt(),
    };
    final kids = <Widget>[];
    if (ownDays.isNotEmpty) {
      kids.add(
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, l) in ['Every day', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].indexed)
                if (i == 0 || ownDays.contains(i - 1))
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Hover(
                      onTap: () => setState(() => _day = i - 1),
                      builder: (_, h, _) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _day == i - 1 ? AppColors.text : (h ? AppColors.outlineHover : AppColors.white),
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(color: _day == i - 1 ? AppColors.text : AppColors.line),
                        ),
                        child: Text(l, style: AppText.s(12.5, W.w7, color: _day == i - 1 ? AppColors.white : AppColors.text)),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
      kids.add(const SizedBox(height: 12));
    }
    final shown = [
      for (final m in meals)
        if ((m['weekday'] == null && (_day < 0 || !ownDays.contains(_day))) || (m['weekday'] != null && (m['weekday'] as num).toInt() == _day)) m,
    ];
    var total = 0;
    for (final m in shown) {
      final opts = [for (final o in (m['options'] as List? ?? const [])) o as Map];
      final o = opts.firstWhere((o) => o['default'] == true, orElse: () => opts.isEmpty ? const {} : opts.first);
      for (final it in (o['items'] as List? ?? const [])) {
        total += ((it as Map)['kcal'] as num? ?? 0).round();
      }
    }
    kids.add(
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text('${shown.length} meals · about ${inNum(total)} kcal a day', style: AppText.s(13, W.w6, color: AppColors.text2)),
      ),
    );
    for (final m in shown) {
      kids.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: _meal(m)));
    }
    if (shown.isEmpty) kids.add(const CaEmpty(icon: AppIcons.food, title: 'No meals', sub: 'No meals are planned on this day.'));
    return kids;
  }

  Widget _meal(Map m) {
    final opts = [for (final o in (m['options'] as List? ?? const [])) o as Map];
    final t = TimeOfDay(hour: int.tryParse('${m['time']}'.split(':').first) ?? 0, minute: int.tryParse('${m['time']}'.split(':').last) ?? 0);
    var kcal = 0;
    final first = opts.firstWhere((o) => o['default'] == true, orElse: () => opts.isEmpty ? const {} : opts.first);
    for (final it in (first['items'] as List? ?? const [])) {
      kcal += ((it as Map)['kcal'] as num? ?? 0).round();
    }
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 12,
            children: [
              histTile(AppIcons.food, bg: AppColors.okBg, fg: AppColors.okText, size: 36),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text('${m['name']}', style: AppText.s(15, W.w7)),
                    Text('${t.format(context)} · ${inNum(kcal)} kcal', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          Container(height: 1, color: AppColors.line),
          for (final o in opts) ...[
            if (opts.length > 1) Text('${o['name']}${o['default'] == true ? ' · usual' : ''}'.toUpperCase(), style: AppText.s(11, W.w7, color: AppColors.muted, ls: .5)),
            for (final it in (o['items'] as List? ?? const []))
              Row(
                spacing: 10,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: AppColors.okSolid, shape: BoxShape.circle),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${(it as Map)['name']}',
                            style: AppText.s(14, W.w6, color: AppColors.text),
                          ),
                          TextSpan(
                            text: '  ${it['amount']}',
                            style: AppText.s(12.5, W.w5, color: AppColors.muted),
                          ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text('${inNum((it['kcal'] as num? ?? 0).round())} kcal', style: AppText.s(13, W.w6, color: AppColors.text2, tabular: true)),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

/// "3 months (13 weeks)", "1 month (4 weeks)", "2 weeks" (Probid 19 Dec: only the length under a plan's title).
String packageLength(int weeks) {
  final months = (weeks / 4.33).round();
  if (weeks < 4 || months < 1) return '$weeks week${weeks == 1 ? '' : 's'}';
  return '$months month${months == 1 ? '' : 's'} ($weeks weeks)';
}
