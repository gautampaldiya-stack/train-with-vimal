import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../home/home_parts.dart';
import 'more_parts.dart';
import 'more_sheets.dart' show moDate, moRange;

/// The client's package (D-97, Probid 1 Dec: "client ki profile me … konsa package hai, us package ki duration"):
/// the running package with its weeks, dates and days left, what it gives (workout, meals, supplements, habits),
/// the next one ("Next package starts on …") and the finished ones. No money is shown to the client.
///
/// [flat] = a section of the phone Profile page (Probid 1 Dec: "card na rakho, section me divide"); otherwise a card
/// (web My account).
class MoPackageCard extends StatelessWidget {
  const MoPackageCard(this.data, {super.key, required this.coachFirst, this.flat = false});

  /// `me/account/` → `package`: {current, next, history}.
  final Map data;
  final String coachFirst;
  final bool flat;

  Map? get _cur => data['current'] as Map?;
  Map? get _next => data['next'] as Map?;
  List get _past => (data['history'] as List?) ?? const [];

  static DateTime _d(Object? v) => DateTime.parse('$v');

  @override
  Widget build(BuildContext context) {
    final cur = _cur, next = _next;
    final kids = <Widget>[
      Row(children: [
        Expanded(child: flat ? moSecTitle('My package') : Text('My package', style: AppText.s(15, W.w8))),
        if (cur != null) _status(cur),
      ]),
      if (cur == null && next == null) moCap('No package yet. $coachFirst sets up your package and your plans come with it.'),
      if (cur != null) ..._current(cur),
      if (next != null) _upNext(next, waiting: cur == null),
      if (next != null && cur == null) ..._gets(next),
      if (_past.isNotEmpty) ...[
        _sub('Past packages'),
        moKvs([for (final p in _past.take(5)) ('${p['name']}', moRange(_d(p['start_date']), _d(p['end_date'])))], size: 12.5, pad: 7),
      ],
    ];
    if (flat) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: kids);
    return ChCard(gap: 12, children: kids);
  }

  Widget _status(Map p) => switch ('${p['status']}') {
        'ending_soon' => const MoPill('Ending soon', tone: ChTone.amber),
        _ => const MoPill('Active', tone: ChTone.green),
      };

  Widget _sub(String t) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(t.toUpperCase(), style: AppText.s(11, W.w7, color: AppColors.muted, ls: 0.55)),
      );

  List<Widget> _current(Map p) {
    final weeks = (p['weeks'] as num?)?.toInt() ?? 0, week = (p['week'] as num?)?.toInt() ?? 1;
    final left = (p['days_left'] as num?)?.toInt() ?? 0;
    final kind = '${p['service_type'] ?? ''}';
    Widget date(String l, String v) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Text(l, style: AppText.s(12, W.w6, color: AppColors.muted)),
            Text(v, style: AppText.s(14, W.w7)),
          ]),
        );
    return [
      Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
        Text('${p['name']}', style: AppText.s(18, W.w8, ls: -0.18)),
        Text([if (kind.isNotEmpty) kind, '$weeks weeks'].join(' · '), style: AppText.s(12.5, W.w5, color: AppColors.muted)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        Row(children: [
          Expanded(child: Text('Week $week of $weeks', style: AppText.s(13, W.w7))),
          Text(left <= 0 ? 'Ends today' : '$left day${left == 1 ? '' : 's'} left',
              style: AppText.s(13, W.w7, color: left <= 15 ? AppColors.amberText : AppColors.muted)),
        ]),
        ChBar(weeks == 0 ? 0 : week / weeks, color: AppColors.accent, height: 8),
      ]),
      Row(spacing: 12, children: [date('Started', moDate(_d(p['start_date']))), date('Ends', moDate(_d(p['end_date'])))]),
      ..._gets(p),
    ];
  }

  /// "What you get": one row per plan in the package, with its icon.
  List<Widget> _gets(Map p) {
    final plans = (p['plans'] as Map?) ?? const {};
    final w = plans['workout'] as Map?, m = plans['meal'] as Map?, s = plans['supplements'] as Map?;
    final h = [for (final x in (plans['habits'] as List?) ?? const []) '$x'];
    final rows = [
      if (w != null) (AppIcons.dumbbell, ChTone.blue, 'Workout plan', '${w['name']}'),
      if (m != null) (AppIcons.food, ChTone.green, 'Meal plan', '${m['name']}'),
      if (s != null) (AppIcons.pill, ChTone.amber, 'Supplements', '${s['name']}'),
      if (h.isNotEmpty) (AppIcons.target, ChTone.gray, 'Habits', h.join(', ')),
    ];
    if (rows.isEmpty) return const [];
    return [
      _sub('What you get'),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, (ic, tone, l, v)) in rows.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.line))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
              MoIc(ic, tone: tone, size: 32),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                  Text(l, style: AppText.s(12, W.w6, color: AppColors.muted)),
                  Text(v, style: AppText.s(14, W.w7)),
                ]),
              ),
            ]),
          ),
      ]),
    ];
  }

  Widget _upNext(Map p, {required bool waiting}) {
    final start = _d(p['start_date']);
    final weeks = (p['weeks'] as num?)?.toInt() ?? 0;
    return ChNote(
      icon: AppIcons.calendar,
      top: true,
      bg: AppColors.infoBg,
      fg: AppColors.infoText,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
        Text(waiting ? 'Your plan starts on ${moDate(start)}' : 'Next package starts on ${moDate(start)}', style: AppText.s(13.5, W.w7, color: AppColors.infoText)),
        Text('${p['name']} · $weeks weeks · ends ${moDate(_d(p['end_date']))}', style: AppText.s(12, W.w4, color: AppColors.text2)),
      ]),
    );
  }
}

/// A section title on a flat page (Profile): bold, a bit larger than `moSec`.
Widget moSecTitle(String t) => Text(t, style: AppText.s(16, W.w8));
