import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart' show CaButton, CaBtnKind;
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/skeleton.dart';
import 'train_history.dart' show histPage, histTile;
import 'train_model.dart' show kg;
import 'train_parts.dart' show TwoTabs;

/// Exercise details (tracker I59, Probid 26 Nov): Overview · History · Records of one exercise.
/// The client opens it from the logger / Train / workout history; staff open the same page from a client's profile
/// with [clientId] (the numbers come from the same backend code, so they always match).
Future<void> showExerciseDetails(BuildContext context, {required String exerciseId, required String name, String? clientId, VoidCallback? onGuide}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) => ExerciseDetailsPage(exerciseId: exerciseId, name: name, clientId: clientId, onGuide: onGuide),
    ));

class ExerciseDetailsPage extends StatefulWidget {
  const ExerciseDetailsPage({super.key, required this.exerciseId, required this.name, this.clientId, this.onGuide});
  final String exerciseId, name;
  final String? clientId;

  /// Opens the exercise guide (video + steps) from Overview's "Watch how to do it".
  final VoidCallback? onGuide;
  @override
  State<ExerciseDetailsPage> createState() => _ExerciseDetailsPageState();
}

class _ExerciseDetailsPageState extends State<ExerciseDetailsPage> {
  int _tab = 0;
  Map<String, dynamic>? _d;
  final _rows = <Map<String, dynamic>>[];
  String? _error, _next;
  bool _loadingMore = false;
  int _page = 0;
  final _scroll = ScrollController();

  String get _base => widget.clientId == null ? 'me/workouts' : 'clients/${widget.clientId}/workouts';

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_tab == 1 && _next != null && _scroll.position.extentAfter < 400) _more();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await Services.api.get<Map<String, dynamic>>('$_base/exercise-details/', query: {'exercise': widget.exerciseId});
      if (!mounted) return;
      setState(() {
        _d = d;
        _error = null;
      });
      await _more();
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
      // the Overview / Records still show; History says it could not load below
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  static String _date(Object? v, {bool year = true}) {
    final d = DateTime.tryParse('${v ?? ''}');
    if (d == null) return '';
    return DateFormat(year ? 'd MMM y' : 'EEE, d MMM').format(d);
  }

  static double _n(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

  static String _kg(Object? v) => '${NumberFormat.decimalPattern().format(_n(v).round())} kg';

  /// "60 kg × 8", "BW (72 kg) × 12", "BW+10 × 8", "45 s", "20 min".
  static String _set(Map s, {double? body}) {
    final w = s['weight_kg'] == null ? null : _n(s['weight_kg']);
    final reps = s['reps'];
    if (s['is_bodyweight'] == true) {
      final b = body == null ? 'BW' : 'BW (${kg(body)} kg)';
      final load = w != null && w > 0 ? '$b +${kg(w)}' : b;
      return reps == null ? load : '$load × $reps';
    }
    if (reps != null && w != null) return '${kg(w)} kg × $reps';
    if (reps != null) return '$reps reps';
    final secs = s['seconds'];
    if (secs is num) return secs >= 120 ? '${(secs / 60).round()} min' : '$secs s';
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final body = <Widget>[
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TwoTabs(labels: const ['Overview', 'History', 'Records'], index: _tab, fit: false, onPick: (i) => setState(() => _tab = i)),
      ),
      if (_error != null)
        _note(_error!)
      else if (d == null)
        const Skeleton(child: Column(spacing: 12, children: [SkelCard(lines: 3), SkelCard(lines: 2), SkelCard(lines: 2)]))
      else
        ...switch (_tab) { 0 => _overview(d), 1 => _history(), _ => _records(d) },
    ];
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: histPage(
          context,
          title: widget.name,
          sub: d == null ? null : _subLine(d),
          backTip: 'Back',
          onBack: () => Navigator.of(context).pop(),
          scroll: _scroll,
          children: body,
        ),
      ),
    );
  }

  String _subLine(Map<String, dynamic> d) {
    final ex = (d['exercise'] as Map?) ?? const {};
    final parts = [ex['muscle_group_display'] ?? _cap('${ex['muscle_group'] ?? ''}'), _cap('${ex['equipment'] ?? ''}')].where((x) => '$x'.isNotEmpty);
    return parts.join(' · ');
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Widget _card(List<Widget> kids, {double gap = 10}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: kids),
      );

  Widget _note(String t) => _card([Text(t, style: AppText.s(13.5, W.w5, color: AppColors.text2))]);

  Widget _title(String t) => Text(t, style: AppText.s(15, W.w8));

  // ─────────────────────────────── Overview

  List<Widget> _overview(Map<String, dynamic> d) {
    final ex = (d['exercise'] as Map?) ?? const {};
    final times = (d['times'] as num?)?.toInt() ?? 0;
    final last = d['last'] as Map?;
    final how = [for (final x in (ex['how_to'] as List? ?? const [])) '$x'].where((x) => x.trim().isNotEmpty).toList();
    final cues = [for (final x in (ex['form_cues'] as List? ?? const [])) '$x'].where((x) => x.trim().isNotEmpty).toList();
    Widget stat(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Text(value, style: AppText.s(18, W.w8, tabular: true)),
            Text(label, style: AppText.s(12, W.w5, color: AppColors.muted)),
          ]),
        );
    return [
      _card([
        Row(children: [
          stat('Times done', '$times'),
          stat('Total reps', '${d['total_reps'] ?? 0}'),
          stat('Total volume', _kg(d['total_volume'])),
        ]),
      ]),
      _card([
        Row(spacing: 10, children: [
          histTile(AppIcons.clock, size: 34),
          Expanded(child: _title('Last time')),
          if (last != null) Text(_date(last['date']), style: AppText.s(12.5, W.w6, color: AppColors.muted)),
        ]),
        if (last == null)
          Text(times == 0 ? 'Not done yet. Your sets show here after your first workout with it.' : '—', style: AppText.s(13.5, W.w5, color: AppColors.text2))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in (last['sets'] as List? ?? const []))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(8)),
                child: Text(_set(s as Map), style: AppText.s(13, W.w6, tabular: true)),
              ),
          ]),
      ]),
      if (widget.onGuide != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: CaButton('Watch how to do it', kind: CaBtnKind.out, icon: AppIcons.play, onPressed: widget.onGuide),
        ),
      if (how.isNotEmpty)
        _card([
          _title('How to do it'),
          for (final (i, t) in how.indexed)
            Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
                child: Text('${i + 1}', style: AppText.s(11.5, W.w8, color: AppColors.accentText)),
              ),
              Expanded(child: Text(t, style: AppText.s(13.5, W.w5, h: 1.4))),
            ]),
        ]),
      if (cues.isNotEmpty)
        _card([
          _title('Form cues'),
          for (final t in cues)
            Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
              const Padding(padding: EdgeInsets.only(top: 3), child: AppIcon(AppIcons.check, size: 14, color: AppColors.okSolid, stroke: 2.6)),
              Expanded(child: Text(t, style: AppText.s(13.5, W.w5, h: 1.4))),
            ]),
        ]),
    ];
  }

  // ─────────────────────────────── History

  List<Widget> _history() {
    if (_rows.isEmpty) {
      return [_loadingMore ? const Skeleton(child: Column(spacing: 12, children: [SkelCard(lines: 3), SkelCard(lines: 3)])) : _note('No sessions yet. Every workout with this exercise shows here.')];
    }
    return [
      for (final r in _rows)
        _card(gap: 8, [
          Row(spacing: 10, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_date(r['date'], year: false), style: AppText.s(14.5, W.w8)),
                Text('${r['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
              ]),
            ),
            if (_n(r['volume']) > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                child: Text(_kg(r['volume']), style: AppText.s(12.5, W.w7, color: AppColors.accentText, tabular: true)),
              ),
          ]),
          const Divider(height: 1, color: AppColors.line),
          for (final (i, s) in (r['sets'] as List? ?? const []).indexed) _setRow(i, s as Map, body: r['body_kg'] == null ? null : _n(r['body_kg'])),
        ]),
      if (_loadingMore) const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)))),
    ];
  }

  Widget _setRow(int i, Map s, {double? body}) {
    final type = '${s['set_type'] ?? 'normal'}';
    final (label, color) = switch (type) {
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
      Expanded(child: Text(_set(s, body: body), style: AppText.s(13.5, W.w6, tabular: true))),
      if (actual != null || planned != null)
        Text('Rest ${actual != null ? clock(actual) : '—'}${planned != null ? ' / ${clock(planned)}' : ''}', style: AppText.s(12, W.w5, color: AppColors.muted, tabular: true)),
    ]);
  }

  // ─────────────────────────────── Records

  List<Widget> _records(Map<String, dynamic> d) {
    final r = (d['records'] as Map?) ?? const {};
    final heavy = r['heaviest'] as Map?, vol = r['best_volume'] as Map?, e1 = r['best_e1rm'] as Map?;
    final reps = [for (final x in (r['best_reps'] as List? ?? const [])) x as Map];
    if (heavy == null && vol == null && reps.isEmpty) return [_note('No records yet. Log this exercise with a weight to set your first ones.')];
    Widget big(AppIconData icon, Color bg, Color fg, String label, String value, Object? date) => _card(gap: 0, [
          Row(spacing: 12, children: [
            histTile(icon, bg: bg, fg: fg),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Text(label, style: AppText.s(12.5, W.w6, color: AppColors.muted)),
                Text(value, style: AppText.s(18, W.w8, tabular: true)),
              ]),
            ),
            Text(_date(date), style: AppText.s(12, W.w5, color: AppColors.muted)),
          ]),
        ]);
    return [
      if (heavy != null) big(AppIcons.dumbbell, AppColors.accentSoft, AppColors.accent, 'Heaviest weight', '${kg(_n(heavy['weight_kg']))} kg × ${heavy['reps']}', heavy['date']),
      if (e1 != null) big(AppIcons.award, AppColors.amberBg, AppColors.amberText, 'Best estimated 1 rep max', '${kg(_n(e1['e1rm']))} kg', e1['date']),
      if (vol != null) big(AppIcons.trendUp, AppColors.okBg, AppColors.okText, 'Best session volume', _kg(vol['volume']), vol['date']),
      if (reps.isNotEmpty)
        _card(gap: 0, [
          Padding(padding: const EdgeInsets.only(bottom: 8), child: _title('Most reps at each weight')),
          for (final (i, x) in reps.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: i == 0 ? null : const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
              child: Row(children: [
                Expanded(child: Text('${kg(_n(x['weight_kg']))} kg', style: AppText.s(14, W.w7, tabular: true))),
                Expanded(child: Text('${x['reps']} reps', style: AppText.s(14, W.w6, tabular: true))),
                Text(_date(x['date']), style: AppText.s(12, W.w5, color: AppColors.muted)),
              ]),
            ),
        ]),
    ];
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
