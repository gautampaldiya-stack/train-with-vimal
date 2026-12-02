import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import '../../../app/services.dart';
import '../../../app/units.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart' show CaBackBtn, caNarrowW;
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/media.dart' show YoutubeBox, NetImage, mediaClock, VideoCtl, VideoBox;
import '../../../core/widgets/skeleton.dart';
import 'train_model.dart' show kg, regionsOf;
import 'train_parts.dart' show BodyMap;

/// Exercise details (tracker I59; Strong layout, Probid 27 Nov): About · History · Charts · Records.
/// A tab row under the bar; the pages slide with the finger (a TabBarView), each keeps its scroll, nothing pops.
/// The client opens it from the logger / Train / workout history; staff open the same page from a client's profile
/// with [clientId] (the numbers come from the same backend code, so they always match).
/// [tab]: the page it opens on (0 About, 1 History, 2 Charts, 3 Records).
Future<void> showExerciseDetails(BuildContext context, {required String exerciseId, required String name, String? clientId, int tab = 0}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) => ExerciseDetailsPage(exerciseId: exerciseId, name: name, clientId: clientId, tab: tab),
    ));

/// The guide (Strong's single About page, Probid 30 Nov): opened from the "?" in the start-workout sheet.
/// No tabs; the bar is just ← and the exercise name. Media with play, Instructions, Body part, Category, Rest timer.
Future<void> showExerciseGuide(BuildContext context, {required String exerciseId, required String name}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) => ExerciseDetailsPage(exerciseId: exerciseId, name: name, guide: true),
    ));

class ExerciseDetailsPage extends StatelessWidget {
  const ExerciseDetailsPage({super.key, required this.exerciseId, required this.name, this.clientId, this.guide = false, this.tab = 0});
  final String exerciseId, name;
  final String? clientId;
  final int tab;

  /// The guide: About only, no tabs, no history load.
  final bool guide;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.caBg,
        body: SafeArea(
          bottom: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // bar: ← name (Strong); the tab row sits under it (in the body) with a sliding underline
            Container(
              color: AppColors.white,
              height: 52,
              child: Row(children: [
                const SizedBox(width: 4),
                CaBackBtn(onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 6),
                Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(18, W.w6))),
                const SizedBox(width: 16),
              ]),
            ),
            // web: the 760 column of every page opened from a main page (Probid 2 Dec)
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: context.isPhone ? double.infinity : caNarrowW),
                  child: ExerciseDetailsBody(exerciseId: exerciseId, clientId: clientId, guide: guide, tab: tab),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// The tabs and pages of an exercise (About · History · Charts · Records), without a bar: the client's full page
/// above, and the coach's exercise drawer (client profile plan, workout log, program builder; Probid 1 Dec: "drawer
/// me show karna hai") use the same widget, so both always show the same numbers.
/// - [clientId]: staff looking at a client (`clients/<id>/workouts/…`); null = the signed-in client (`me/workouts/…`).
/// - [library]: staff with no client (program builder): About only, read from `exercises/<id>/`.
/// - [owner]: the client's first name for staff ("Riya's numbers"); null = "Your numbers".
/// - [aboutTop]: shown at the top of About under the media (the plan's sets / reps / rest / notes in a drawer).
/// - [custom]: a client's own how-to / form cues / YouTube link for this exercise, laid over the library's.
class ExerciseDetailsBody extends StatefulWidget {
  const ExerciseDetailsBody({
    super.key,
    required this.exerciseId,
    this.clientId,
    this.guide = false,
    this.library = false,
    this.tab = 0,
    this.owner,
    this.aboutTop,
    this.custom,
  });
  final String exerciseId;
  final String? clientId, owner;
  final bool guide, library;
  final int tab;
  final Widget? aboutTop;
  final Map? custom;
  @override
  State<ExerciseDetailsBody> createState() => _ExerciseDetailsBodyState();
}

class _ExerciseDetailsBodyState extends State<ExerciseDetailsBody> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this, initialIndex: widget.tab.clamp(0, 3));
  Map<String, dynamic>? _d;
  final _rows = <Map<String, dynamic>>[];
  String? _error, _next;
  bool _loadingMore = false, _historyLoaded = false;
  int _page = 0;

  bool get _aboutOnly => widget.guide || widget.library;
  String get _base => widget.clientId == null ? 'me/workouts' : 'clients/${widget.clientId}/workouts';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final Map<String, dynamic> d = widget.library
          ? {'exercise': await Services.api.get<Map<String, dynamic>>('exercises/${widget.exerciseId}/')}
          : await Services.api.get<Map<String, dynamic>>('$_base/exercise-details/', query: {'exercise': widget.exerciseId});
      final ov = widget.custom;
      if (ov != null && ov.isNotEmpty) {
        final ex = {...((d['exercise'] as Map?) ?? const {})};
        for (final k in const ['how_to', 'form_cues', 'youtube_url']) {
          final v = ov[k];
          if (v != null && '$v'.isNotEmpty && !(v is List && v.isEmpty)) ex[k] = v;
        }
        if ('${ov['youtube_url'] ?? ''}'.isNotEmpty) ex['media'] = null;
        d['exercise'] = ex;
      }
      if (!mounted) return;
      setState(() {
        _d = d;
        _error = null;
      });
      if (!_aboutOnly) await _more();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.offline ? 'You are offline. Connect to see this exercise.' : 'Could not load this exercise. Try again.');
    }
  }

  Future<void> _more() async {
    if (_loadingMore || (_page > 0 && _next == null)) return;
    setState(() => _loadingMore = true);
    try {
      final j = await Services.api.get<Map<String, dynamic>>('$_base/exercise-history/', query: {'exercise': widget.exerciseId, 'page': _page + 1, 'page_size': 20});
      _page += 1;
      _next = j['next'] as String?;
      _rows.addAll([for (final r in (j['results'] as List? ?? const [])) (r as Map).cast<String, dynamic>()]);
    } on ApiError catch (_) {
      // About / Charts / Records still show
    } finally {
      _historyLoaded = true;
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final owner = widget.owner;
    Widget page(Widget Function(Map<String, dynamic> d) b) {
      if (_error != null) return _Center(title: 'Could not load', sub: _error!, onRetry: _load);
      if (d == null) {
        return ListView(padding: const EdgeInsets.all(16), children: const [
          Skeleton(child: Column(spacing: 12, children: [SkelCard(lines: 4), SkelCard(lines: 3), SkelCard(lines: 2)])),
        ]);
      }
      return b(d);
    }

    Widget about(Map<String, dynamic> d) => _About(d: d, guide: _aboutOnly, owner: owner, top: widget.aboutTop);
    if (_aboutOnly) return page(about);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        color: AppColors.white,
        child: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelPadding: const EdgeInsets.symmetric(horizontal: 14),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          indicatorColor: AppColors.accent,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.label,
          dividerColor: AppColors.line,
          labelColor: AppColors.accent,
          unselectedLabelColor: AppColors.muted,
          labelStyle: AppText.s(13.5, W.w7, ls: .6),
          unselectedLabelStyle: AppText.s(13.5, W.w6, ls: .6),
          overlayColor: WidgetStateProperty.all(AppColors.accentSoft),
          tabs: const [Tab(text: 'ABOUT', height: 44), Tab(text: 'HISTORY', height: 44), Tab(text: 'CHARTS', height: 44), Tab(text: 'RECORDS', height: 44)],
        ),
      ),
      Expanded(
        // swipe follows the finger; each page keeps itself alive so nothing rebuilds or jumps on the way back
        child: TabBarView(controller: _tabs, children: [
          _Keep(child: page(about)),
          _Keep(child: page((d) => _History(rows: _rows, loaded: _historyLoaded, loading: _loadingMore, hasMore: _next != null, onMore: _more))),
          _Keep(child: page((d) => _Charts(kind: '${d['kind'] ?? 'weight'}', owner: owner, series: [for (final x in (d['series'] as List? ?? const [])) x as Map]))),
          _Keep(child: page((d) => _Records(d: d))),
        ]),
      ),
    ]);
  }
}

class _Keep extends StatefulWidget {
  const _Keep({required this.child});
  final Widget child;
  @override
  State<_Keep> createState() => _KeepState();
}

class _KeepState extends State<_Keep> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

// ─────────────────────────────── helpers

String _date(Object? v, {String f = 'd MMM y'}) {
  final d = DateTime.tryParse('${v ?? ''}');
  return d == null ? '' : DateFormat(f).format(d);
}

double _n(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

String _kgs(Object? v) => '${NumberFormat.decimalPattern().format(U.wOf(_n(v)).round())} ${U.w}';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');

/// "60 kg × 8", "BW (72 kg) × 12", "BW (72 kg) +10 × 8", "45 s", "20 min".
String _setText(Map s, {double? body}) {
  final w = s['weight_kg'] == null ? null : _n(s['weight_kg']);
  final reps = s['reps'];
  if (s['is_bodyweight'] == true) {
    final b = body == null ? 'BW' : 'BW (${U.wt(body)})';
    final load = w != null && w > 0 ? '$b +${U.wNum(w)}' : b;
    return reps == null ? load : '$load × $reps';
  }
  if (reps != null && w != null) return '${U.wt(w)} × $reps';
  if (reps != null) return '$reps reps';
  final secs = s['seconds'];
  if (secs is num) return secs >= 120 ? '${(secs / 60).round()} min' : '$secs s';
  return '—';
}

Widget _section(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Text(t.toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.muted, ls: 1)),
    );

Widget _card(List<Widget> kids, {EdgeInsets pad = const EdgeInsets.all(14), double gap = 10}) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: pad,
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: kids),
    );

class _Center extends StatelessWidget {
  const _Center({required this.title, required this.sub, this.onRetry});
  final String title, sub;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            Text(title, textAlign: TextAlign.center, style: AppText.s(17, W.w7)),
            Text(sub, textAlign: TextAlign.center, style: AppText.s(13.5, W.w5, color: AppColors.text2, h: 1.4)),
            if (onRetry != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton(onPressed: onRetry, child: Text('Try again', style: AppText.s(14, W.w7, color: AppColors.accent))),
              ),
          ]),
        ),
      );
}

// ─────────────────────────────── About

class _About extends StatefulWidget {
  const _About({required this.d, this.guide = false, this.owner, this.top});
  final Map<String, dynamic> d;
  final bool guide;
  final String? owner;

  /// Under the media, before the facts (the plan's numbers in the coach's drawer).
  final Widget? top;
  @override
  State<_About> createState() => _AboutState();
}

/// Category like Strong: the equipment for lifts, "Duration" / "Distance" for timed and cardio work.
String _category(Map ex) => switch ('${ex['log_type'] ?? ''}') {
      'time' => 'Duration',
      'distance' => 'Distance',
      'bodyweight_reps' => 'Bodyweight reps',
      _ => _cap('${ex['equipment'] ?? ''}'),
    };

class _AboutState extends State<_About> {
  bool _all = false;

  Map<String, String> _map(Map ex) {
    final out = <String, String>{};
    void put(String m, String lv) {
      for (final r in regionsOf(m)) {
        final have = out[r];
        if (have == null || 'psl'.indexOf(lv) < 'psl'.indexOf(have)) out[r] = lv;
      }
    }

    final primary = '${ex['primary_muscle'] ?? ''}';
    put(primary.isEmpty ? '${ex['muscle_group'] ?? ''}' : primary, 'p');
    for (final a in (ex['also_works'] as List? ?? const [])) {
      if (a is Map) put('${a['muscle'] ?? ''}', '${a['level']}' == 'strong' ? 's' : 'l');
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final guide = widget.guide;
    final ex = (d['exercise'] as Map?) ?? const {};
    final how = [for (final x in (ex['how_to'] as List? ?? const [])) '$x'].where((x) => x.trim().isNotEmpty).toList();
    final cues = [for (final x in (ex['form_cues'] as List? ?? const [])) '$x'].where((x) => x.trim().isNotEmpty).toList();
    final shown = _all ? how : how.take(2).toList();
    final primary = '${ex['primary_muscle'] ?? ''}';
    final also = [for (final a in (ex['also_works'] as List? ?? const [])) if (a is Map) '${a['muscle']}'];
    final last = d['last'] as Map?;
    final times = (d['times'] as num?)?.toInt() ?? 0;
    final cardio = const {'time', 'distance'}.contains('${ex['log_type']}');
    final rest = (ex['default_rest_seconds'] as num?)?.toInt() ?? 0;

    final equip = _cap('${ex['equipment'] ?? ''}');
    final level = _cap('${ex['level'] ?? ''}');
    final body = cardio ? 'Cardio' : (primary.isEmpty ? _cap('${ex['muscle_group'] ?? ''}') : primary);
    final map = _map(ex);
    final secs = (d['total_seconds'] as num?)?.toInt() ?? 0;

    // a soft tile: small grey label over the value (Body part, Category, … and Your numbers)
    Widget tile(String k, String v, {AppIconData? icon}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 2, children: [
            Text(k.toUpperCase(), style: AppText.s(10.5, W.w7, color: AppColors.muted, ls: .6)),
            Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
              if (icon != null) AppIcon(icon, size: 14, color: AppColors.text2),
              Flexible(child: Text(v, style: AppText.s(14.5, W.w7, tabular: true))),
            ]),
          ]),
        );
    Widget head(String t) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text(t, style: AppText.s(17, W.w7)));

    return ListView(
      // a plain clamping scroll: the picture and the text move together, no stretch that pulls them apart
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        _Media(ex: ex),
        const Divider(height: 1, color: AppColors.line),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.top != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: widget.top!),
            // the facts as tiles (Probid 30 Nov: badges, not plain lines)
            Wrap(spacing: 8, runSpacing: 8, children: [
              tile('Body part', body),
              tile('Category', _category(ex)),
              if (!cardio && equip.isNotEmpty && _category(ex) != equip) tile('Equipment', equip),
              if (level.isNotEmpty) tile('Level', level),
              if (rest > 0) tile('Rest timer', mediaClock(rest), icon: AppIcons.clock),
            ]),
            if (how.isNotEmpty) ...[
              head('Instructions'),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  for (final (i, t) in shown.indexed)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
                        child: Text('${i + 1}', style: AppText.s(12.5, W.w8, color: AppColors.accentText)),
                      ),
                      Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: Text(t, style: AppText.s(14.5, W.w5, h: 1.45)))),
                    ]),
                ]),
              ),
              if (how.length > 2)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Hover(
                    onTap: () => setState(() => _all = !_all),
                    builder: (_, h, _) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                        AnimatedRotation(
                          turns: _all ? .5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: const AppIcon(AppIcons.chevronDown, size: 16, color: AppColors.accent, stroke: 2.4),
                        ),
                        Text(_all ? 'LESS' : 'MORE', style: AppText.s(13.5, W.w7, color: h ? AppColors.accentText : AppColors.accent, ls: .6)),
                      ]),
                    ),
                  ),
                ),
            ],
            // the muscle figure sits down here, never in the media slot (Probid 30 Nov)
            if (!cardio && map.isNotEmpty) ...[
              head('Muscles worked'),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(14)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.center, spacing: 16, children: [
                  BodyMap(map, figWidth: 92),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                      _muscleLine('Main', [body], AppColors.accent),
                      if (also.isNotEmpty) _muscleLine('Also works', also, AppColors.amberSolid),
                    ]),
                  ),
                ]),
              ),
            ],
            if (cues.isNotEmpty) ...[
              head('Form cues'),
              for (final t in cues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
                    const Padding(padding: EdgeInsets.only(top: 3), child: AppIcon(AppIcons.check, size: 14, color: AppColors.okSolid, stroke: 2.6)),
                    Expanded(child: Text(t, style: AppText.s(14.5, W.w5, h: 1.4))),
                  ]),
                ),
            ],
            if (!guide) ...[
              head(widget.owner == null ? 'Your numbers' : '${widget.owner}\'s numbers'),
              if (times == 0)
                Text(widget.owner == null ? 'Not done yet. Your numbers show here after your first workout with it.' : '${widget.owner} has not done it yet. The numbers show here after the first workout with it.', style: AppText.s(14, W.w5, color: AppColors.muted, h: 1.4))
              else ...[
                Row(spacing: 8, children: [
                  Expanded(child: tile('Done', '$times ${times == 1 ? 'time' : 'times'}')),
                  if (cardio)
                    Expanded(child: tile('Total time', secs >= 3600 ? '${secs ~/ 3600}h ${(secs % 3600) ~/ 60}m' : '${(secs / 60).round()} min'))
                  else ...[
                    Expanded(child: tile('Total reps', NumberFormat.decimalPattern().format(d['total_reps'] ?? 0))),
                    Expanded(child: tile('Volume', _kgs(d['total_volume']))),
                  ],
                ]),
                if (last != null) ...[
                  const SizedBox(height: 14),
                  Text('Last time · ${_date(last['date'], f: 'EEE, d MMM')}', style: AppText.s(13, W.w7, color: AppColors.text2)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final s in (last['sets'] as List? ?? const []))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(8)),
                        child: Text(_setText(s as Map), style: AppText.s(13, W.w7, color: AppColors.accentText, tabular: true)),
                      ),
                  ]),
                ],
              ],
            ],
            if ('${ex['dataset_id'] ?? ''}'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: Text('Exercise info: open exercises dataset (github.com/hasaneyldrm/exercises-dataset, MIT)',
                    style: AppText.s(11.5, W.w5, color: AppColors.muted)),
              ),
          ]),
        ),
      ],
    );
  }

  Widget _muscleLine(String k, List<String> v, Color dot) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
        Text(k.toUpperCase(), style: AppText.s(10.5, W.w7, color: AppColors.muted, ls: .6)),
        for (final m in v)
          Row(spacing: 6, children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            Flexible(child: Text(m, style: AppText.s(14, W.w6))),
          ]),
      ]);
}

/// Top of About / the guide (Probid 30 Nov): the exercise's own media plays by itself, no play button. An uploaded
/// clip loops muted from the start (tap pauses / plays); a YouTube video sits in its player; a picture or GIF shows
/// as is. Nothing uploaded: a plain exercise icon (the muscle figure is lower on the page, never here).
class _Media extends StatefulWidget {
  const _Media({required this.ex});
  final Map ex;
  @override
  State<_Media> createState() => _MediaState();
}

class _MediaState extends State<_Media> {
  Map get _m => (widget.ex['media'] as Map?) ?? const {};
  String get _kind => '${_m['kind'] ?? ''}';
  String get _yt => _kind == 'youtube' ? '${_m['url'] ?? ''}' : (_kind.isEmpty ? '${widget.ex['youtube_url'] ?? ''}' : '');

  /// Uploaded video: loads and waits with the normal player controls (play, seek bar, full screen); it never
  /// starts by itself (Probid 30 Nov).
  late final VideoCtl? _v = _kind == 'video' && '${_m['url'] ?? ''}'.isNotEmpty ? VideoCtl('${_m['url']}') : null;

  @override
  void dispose() {
    _v?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const h = 240.0;
    final kind = _kind;
    final cover = '${(_m['cover'] ?? '').toString().isNotEmpty ? _m['cover'] : widget.ex['thumb'] ?? ''}';
    final pic = kind == 'image' ? '${_m['url']}' : cover;
    final v = _v;
    final Widget face;
    if (_yt.isNotEmpty) {
      face = YoutubeBox(url: _yt, openLink: false);
    } else if (v != null && !v.failed) {
      face = VideoBox(ctl: v, label: () => '', bg: AppColors.videoDark.first, fg: AppColors.white, height: h, radius: 0, poster: cover.isEmpty ? null : cover);
    } else if (pic.isNotEmpty) {
      // the cover while the clip loads (or when it can't play), or the picture / GIF itself
      face = SizedBox(height: h, width: double.infinity, child: NetImage(pic, fit: BoxFit.contain, height: h));
    } else {
      face = Container(
        height: 150,
        color: AppColors.sub,
        alignment: Alignment.center,
        child: AppIcon('${widget.ex['muscle_group']}' == 'cardio' ? AppIcons.run : AppIcons.dumbbell, size: 48, color: AppColors.muted),
      );
    }
    return Container(
      color: AppColors.white,
      child: Stack(children: [
        face,
        // Gym visual's media must always carry its credit (dataset NOTICE)
        if ('${widget.ex['credit'] ?? ''}'.isNotEmpty && pic.isNotEmpty)
          Positioned(left: 10, top: 8, child: Text('${widget.ex['credit']}', style: AppText.s(10.5, W.w5, color: AppColors.muted))),
      ]),
    );
  }
}

// ─────────────────────────────── History

class _History extends StatelessWidget {
  const _History({required this.rows, required this.loaded, required this.loading, required this.hasMore, required this.onMore});
  final List<Map<String, dynamic>> rows;
  final bool loaded, loading, hasMore;
  final Future<void> Function() onMore;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty && loaded) {
      return const _Center(title: 'Not done yet', sub: 'Every workout with this exercise will show here.');
    }
    if (rows.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: const [
        Skeleton(child: Column(spacing: 12, children: [SkelCard(lines: 3), SkelCard(lines: 3)])),
      ]);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (hasMore && !loading && n.metrics.extentAfter < 400) onMore();
        return false;
      },
      child: ListView.builder(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: rows.length + (loading ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= rows.length) {
            return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))));
          }
          final r = rows[i];
          final body = r['body_kg'] == null ? null : _n(r['body_kg']);
          return _card(gap: 8, [
            Row(spacing: 10, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_date(r['date'], f: 'EEEE, d MMM y'), style: AppText.s(14.5, W.w8)),
                  Text('${r['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                ]),
              ),
              if (_n(r['volume']) > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                  child: Text(_kgs(r['volume']), style: AppText.s(12.5, W.w7, color: AppColors.accentText, tabular: true)),
                ),
            ]),
            const Divider(height: 1, color: AppColors.line),
            for (final (k, s) in (r['sets'] as List? ?? const []).indexed) _setRow(k, s as Map, body),
          ]);
        },
      ),
    );
  }

  Widget _setRow(int i, Map s, double? body) {
    final (label, color) = switch ('${s['set_type'] ?? 'normal'}') {
      'warmup' => ('W', AppColors.amberText),
      'drop' => ('D', AppColors.purpleText),
      'failure' => ('F', AppColors.badText),
      _ => ('${s['set_number'] ?? i + 1}', AppColors.text2),
    };
    final planned = s['rest_planned'], actual = s['rest_actual'];
    String clock(Object? v) {
      final n = _n(v).round();
      return '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';
    }

    return Row(spacing: 10, children: [
      SizedBox(width: 22, child: Text(label, textAlign: TextAlign.center, style: AppText.s(13, W.w8, color: color))),
      Expanded(child: Text(_setText(s, body: body), style: AppText.s(14, W.w6, tabular: true))),
      if (actual != null || planned != null)
        Text('Rest ${actual != null ? clock(actual) : '—'}${planned != null ? ' / ${clock(planned)}' : ''}', style: AppText.s(12, W.w5, color: AppColors.muted, tabular: true)),
    ]);
  }
}

// ─────────────────────────────── Charts

class _Charts extends StatelessWidget {
  const _Charts({required this.series, required this.kind, this.owner});
  final List<Map> series;
  final String? owner;

  /// weight / bodyweight / duration (Strong shows different charts for each)
  final String kind;

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) return _Center(title: 'No charts yet', sub: '${owner == null ? 'Your' : '$owner\'s'} progress shows here after the first workout with this exercise.');
    // [div] turns seconds into minutes; zero points (nothing of that kind that day) are left out
    // [w]: a weight series (kg) is drawn in the client's unit (D-105)
    List<(DateTime, double)> pts(String k, {double div = 1, bool skipZero = false, bool w = false}) => [
          for (final x in series)
            if (x[k] != null && DateTime.tryParse('${x['date']}') != null && !(skipZero && _n(x[k]) == 0))
              (DateTime.parse('${x['date']}'), (w ? U.wOf(_n(x[k])) : _n(x[k])) / div),
        ];
    final charts = switch (kind) {
      'bodyweight' => [
          ('Total volume added', U.w, pts('added_volume', skipZero: true, w: true)),
          ('Best set (reps)', 'reps', pts('best_reps')),
          ('Total reps', 'reps', pts('total_reps', skipZero: true)),
        ],
      'duration' => [
          ('Total duration', 'min', pts('duration', div: 60, skipZero: true)),
          ('Best set (duration)', 'min', pts('max_duration', div: 60, skipZero: true)),
        ],
      _ => [
          ('Best set (est. 1RM)', U.w, pts('e1rm', w: true)),
          ('Best set (max weight)', U.w, pts('max_weight', w: true)),
          ('Total volume', U.w, pts('volume', w: true)),
          ('Best set (reps)', 'reps', pts('best_reps')),
        ],
    }.where((c) => c.$3.isNotEmpty);
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        for (final (title, unit, p) in charts)
          _card(gap: 12, [
            Row(children: [
              Expanded(child: Text(title, style: AppText.s(15.5, W.w7))),
              Text('${kg((p.last.$2 * 10).round() / 10)} $unit', style: AppText.s(13.5, W.w7, color: AppColors.accentText, tabular: true)),
            ]),
            SizedBox(height: 150, child: CustomPaint(painter: _Line(p))),
            Row(children: [
              Text(DateFormat('d MMM').format(p.first.$1), style: AppText.s(11.5, W.w6, color: AppColors.muted)),
              const Spacer(),
              if (p.length > 1) Text(DateFormat('d MMM').format(p.last.$1), style: AppText.s(11.5, W.w6, color: AppColors.muted)),
            ]),
          ]),
      ],
    );
  }
}

/// One line chart: points by date, light grid with the top / bottom values on the right.
class _Line extends CustomPainter {
  _Line(this.p);
  final List<(DateTime, double)> p;

  @override
  void paint(Canvas canvas, Size size) {
    const right = 34.0;
    final w = size.width - right, h = size.height - 8;
    var lo = p.map((x) => x.$2).reduce(math.min), hi = p.map((x) => x.$2).reduce(math.max);
    if (hi == lo) {
      hi += 1;
      lo = math.max(0, lo - 1);
    }
    final pad = (hi - lo) * .15;
    hi += pad;
    lo = math.max(0, lo - pad);
    final t0 = p.first.$1.millisecondsSinceEpoch.toDouble(), t1 = p.last.$1.millisecondsSinceEpoch.toDouble();
    Offset at((DateTime, double) x) => Offset(
          p.length == 1 || t1 == t0 ? w / 2 : (x.$1.millisecondsSinceEpoch - t0) / (t1 - t0) * (w - 12) + 6,
          4 + h - (x.$2 - lo) / (hi - lo) * h,
        );
    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i <= 3; i++) {
      final y = 4 + h * i / 3;
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
      tp.text = TextSpan(text: kg(((hi - (hi - lo) * i / 3) * 10).round() / 10), style: AppText.s(10.5, W.w6, color: AppColors.muted));
      tp.layout();
      tp.paint(canvas, Offset(w + 6, y - tp.height / 2));
    }
    final line = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    for (final (i, x) in p.indexed) {
      final o = at(x);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, line);
    final dot = Paint()..color = AppColors.white;
    final ring = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final x in p) {
      final o = at(x);
      canvas.drawCircle(o, 3.6, dot);
      canvas.drawCircle(o, 3.6, ring);
    }
  }

  @override
  bool shouldRepaint(_Line old) => old.p != p;
}

// ─────────────────────────────── Records

class _Records extends StatelessWidget {
  const _Records({required this.d});
  final Map d;

  @override
  Widget build(BuildContext context) {
    final r = (d['records'] as Map?) ?? const {};
    final kind = '${d['kind'] ?? 'weight'}';
    final heavy = r['heaviest'] as Map?, vol = r['best_volume'] as Map?, e1 = r['best_e1rm'] as Map?;
    final byReps = {for (final x in (r['by_reps'] as List? ?? const [])) (x as Map)['reps'] as int: x};
    final oneRm = e1 == null ? null : _n(e1['e1rm']);
    Widget rec(String k, String? v, Object? date) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Expanded(child: Text(k, style: AppText.s(16, W.w6))),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(v ?? '—', style: AppText.s(16, W.w7, tabular: true)),
              if (v != null && date != null) Text(_date(date), style: AppText.s(11.5, W.w5, color: AppColors.muted)),
            ]),
          ]),
        );
    String plus(Object? v) => '+${U.wt(_n(v))}';
    String dur(Object? v) {
      final t = _n(v).round();
      return t >= 3600 ? '${t ~/ 3600}h ${(t % 3600) ~/ 60}m' : mediaClock(t);
    }

    Map? m(String k) => r[k] as Map?;
    final reps = (d['total_reps'] as num?)?.toInt() ?? 0;
    final lifetime = [const SizedBox(height: 18), _section('Lifetime stats')];
    if (kind != 'weight') {
      return ListView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
        children: [
          _section('Personal records'),
          if (kind == 'duration') ...[
            rec('Max duration', m('max_duration') == null ? null : dur(m('max_duration')!['value']), m('max_duration')?['date']),
            ...lifetime,
            rec('Total duration', dur(d['total_seconds']), null),
          ] else ...[
            rec('Max volume added', m('max_added_volume') == null ? null : plus(m('max_added_volume')!['value']), m('max_added_volume')?['date']),
            rec('Max reps', m('max_reps') == null ? null : '${m('max_reps')!['value']}', m('max_reps')?['date']),
            rec('Max weight added', m('max_added') == null ? null : plus(m('max_added')!['value']), m('max_added')?['date']),
            ...lifetime,
            rec('Total reps', '$reps', null),
            rec('Total weight added', plus(d['total_added']), null),
          ],
        ],
      );
    }
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
      children: [
        _section('Personal records'),
        rec('Estimated 1RM', oneRm == null ? null : U.wt(oneRm, places: 1), e1?['date']),
        rec('Max weight', heavy == null ? null : '${U.wt(_n(heavy['weight_kg']))} × ${heavy['reps']}', heavy?['date']),
        rec('Max volume', vol == null ? null : _kgs(vol['volume']), vol?['date']),
        const SizedBox(height: 14),
        Row(children: [
          SizedBox(width: 56, child: _section('Reps')),
          Expanded(child: Center(child: _section('Best performance'))),
          SizedBox(width: 84, child: Align(alignment: Alignment.centerRight, child: _section('Estimated'))),
        ]),
        for (var n = 1; n <= 12; n++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
            child: Row(children: [
              SizedBox(width: 56, child: Text('$n', style: AppText.s(16, W.w6, tabular: true))),
              Expanded(
                child: Column(children: [
                  Text(byReps[n] == null ? '—' : U.wt(_n(byReps[n]!['weight_kg'])), style: AppText.s(14.5, W.w6, tabular: true)),
                  if (byReps[n] != null) Text(_date(byReps[n]!['date']), style: AppText.s(11.5, W.w5, color: AppColors.muted)),
                ]),
              ),
              SizedBox(
                width: 84,
                child: Text(
                  // Brzycki: the weight for n reps from the 1RM = 1RM × (37 − n) / 36
                  oneRm == null ? '—' : U.wt(oneRm * (37 - n) / 36, places: 1),
                  textAlign: TextAlign.right,
                  style: AppText.s(14.5, W.w5, color: AppColors.text2, tabular: true),
                ),
              ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text('Estimated weights for each rep count use Brzycki\'s formula from the estimated 1RM.', style: AppText.s(12.5, W.w5, color: AppColors.muted, h: 1.4)),
        ),
        ...lifetime,
        rec('Total reps', '$reps', null),
        rec('Total volume', _kgs(d['total_volume']), null),
      ],
    );
  }
}

/// The exercise name as a link: tap opens [showExerciseDetails] (logger, Train, workout history, staff).
class ExerciseNameLink extends StatelessWidget {
  const ExerciseNameLink({super.key, required this.exerciseId, required this.name, required this.child, this.clientId});
  final String exerciseId, name;
  final String? clientId;
  final Widget child;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: exerciseId.isEmpty ? null : () => showExerciseDetails(context, exerciseId: exerciseId, name: name, clientId: clientId),
        builder: (_, _, _) => child,
      );
}
