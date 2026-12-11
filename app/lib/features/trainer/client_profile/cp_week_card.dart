import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/live/fresh.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/badge.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/skeleton.dart';

/// Client profile → Plans → Workout → "This week" (Probid 9 Dec 2026, D-114), for Vimal and the coach: how many of
/// this week's workouts are done, which are remaining (the client sees the same list on Train → Remaining), and
/// which were done on another day ("Thursday's Lower A, done on Wednesday"). Kept short: three plain sections.
class CpWeekCard extends StatefulWidget {
  const CpWeekCard({super.key, required this.clientId, required this.first});
  final String clientId, first;
  @override
  State<CpWeekCard> createState() => _CpWeekCardState();
}

class _CpWeekCardState extends State<CpWeekCard> {
  Map<String, dynamic>? _j;

  /// 0 = this week, 1 = last week … (Probid 9 Dec: see what was left undone in earlier weeks)
  int _back = 0;
  String? _error;
  late final StreamSubscription<String> _fresh;

  @override
  void initState() {
    super.initState();
    _fresh = Fresh.on(_load);
    _load();
  }

  @override
  void dispose() {
    _fresh.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final back = _back;
      final j = await Services.api.get<Map<String, dynamic>>('clients/${widget.clientId}/train/week/',
          query: {if (back > 0) 'week': DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(Duration(days: 7 * back)))});
      if (back != _back) return;
      if (mounted) setState(() => (_j = j, _error = null));
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _go(int back) {
    setState(() => (_back = back, _j = null, _error = null));
    _load();
  }

  static String _day(dynamic v) => DateFormat('EEEE').format(DateTime.parse('$v'));

  @override
  Widget build(BuildContext context) {
    final j = _j;
    if (j == null) {
      // loading (first time, or ‹ › to another week): the card keeps its head and arrows, its rows are a
      // skeleton of the week (Probid 11 Dec 2026)
      return AppCard(
        padded: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(spacing: 6, children: [
            Expanded(child: Text(_back == 0 ? 'This week' : (_back == 1 ? 'Last week' : '$_back weeks ago'), style: AppText.h3)),
            if (_error == null)
              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent)),
            const SizedBox(width: 6),
            AppIconButton(AppIcons.chevronLeft, small: true, tooltip: 'Earlier week', onPressed: () => _go(_back + 1)),
            AppIconButton(AppIcons.chevronRight, small: true, tooltip: 'Later week', onPressed: _back == 0 ? null : () => _go(_back - 1)),
          ]),
          const SizedBox(height: 2),
          if (_error != null) ...[
            Text(_error!, style: AppText.cap),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerLeft, child: AppButton('Try again', size: BtnSize.sm, onPressed: () => _go(_back))),
          ] else ...[
            Text('Loading ${widget.first}’s week…', style: AppText.cap),
            const SizedBox(height: 10),
            Skeleton(
              child: Column(children: [
                for (var i = 0; i < 7; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
                    child: Row(spacing: 12, children: [
                      const SizedBox(width: 64, child: Align(alignment: Alignment.centerLeft, child: SkelBox(width: 44, height: 12))),
                      Expanded(child: Align(alignment: Alignment.centerLeft, child: SkelBox(width: i.isEven ? 110 : 70, height: 12))),
                      const SkelBox(width: 62, height: 20, radius: 10),
                    ]),
                  ),
              ]),
            ),
          ],
        ]),
      );
    }
    final planned = (j['planned'] as num? ?? 0).toInt(), done = (j['done'] as num? ?? 0).toInt();
    final past = j['past'] == true;
    final rem = [for (final x in (j['remaining'] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
    final days = [for (final x in (j['days'] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
    Widget head(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Text(t.toUpperCase(), style: AppText.s(11, W.w8, color: AppColors.muted, ls: .6)),
        );
    String short(dynamic v) => DateFormat('EEE').format(DateTime.parse('$v'));
    // one line per date, as the week really went
    Widget dayRow(Map<String, dynamic> x) {
      final st = '${x['status']}';
      final date = DateTime.parse('${x['date']}');
      final planned = '${x['planned']}';
      final (String name, String? sub, AppBadge badge) = switch (st) {
        'done' => ('${x['done_name']}', null, const AppBadge('Done', tone: Tone.ok)),
        'done_for' => ('${x['done_name']}', '${_day(x['done_for'])}’s workout', AppBadge('Done · for ${short(x['done_for'])}', tone: Tone.ok)),
        'moved' => ('No workout', '$planned done on ${_day(x['done_on'])}', AppBadge('Moved to ${short(x['done_on'])}', tone: Tone.info)),
        'missed' => (planned, 'In Remaining until Sunday', const AppBadge('Missed', tone: Tone.bad)),
        'not_done' => (planned, 'Left undone, not carried to next week', const AppBadge('Not done', tone: Tone.bad)),
        'pushed' => (planned, 'Moved to Remaining', const AppBadge('Remaining', tone: Tone.warn)),
        'today' => (planned, null, const AppBadge('Today', tone: Tone.info)),
        'upcoming' => (planned, null, const AppBadge('Upcoming', tone: Tone.neutral)),
        _ => ('Rest', null, const AppBadge('Rest', tone: Tone.neutral)),
      };
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: Row(spacing: 12, children: [
          SizedBox(width: 64, child: Text(DateFormat('EEE d').format(date), style: AppText.s(13, W.w7))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppText.s(13.5, W.w6, color: st == 'rest' || st == 'moved' ? AppColors.muted : AppColors.text)),
              if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.cap),
            ]),
          ),
          badge,
        ]),
      );
    }

    return AppCard(
      padded: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(spacing: 6, children: [
          Expanded(
            child: Text(
                past ? 'Week of ${DateFormat('d MMM').format(DateTime.parse('${j['from']}'))}' : 'This week',
                style: AppText.h3),
          ),
          AppBadge('$done of $planned done', tone: done >= planned && planned > 0 ? Tone.ok : Tone.info),
          AppIconButton(AppIcons.chevronLeft, small: true, tooltip: 'Earlier week', onPressed: () => _go(_back + 1)),
          AppIconButton(AppIcons.chevronRight, small: true, tooltip: 'Later week', onPressed: _back == 0 ? null : () => _go(_back - 1)),
        ]),
        const SizedBox(height: 2),
        Text(past
            ? 'What ${widget.first} did on each day of that week. Workouts left undone were not carried to the next week.'
            : 'What ${widget.first} did on each day. Any workout of this week can be done on another day, one a day.', style: AppText.cap),
        const SizedBox(height: 10),
        for (final x in days) dayRow(x),
        head('${past ? 'Not done that week' : 'Remaining'} · ${rem.length}'),
        if (rem.isEmpty)
          Text(past ? 'Every workout of that week was done.' : 'Nothing remaining this week.', style: AppText.s(13, W.w5, color: AppColors.muted))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in rem)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                    color: x['past'] == true ? AppColors.badBg : AppColors.sub, borderRadius: BorderRadius.circular(8)),
                child: Text('${x['today'] == true ? 'Today' : short(x['date'])} · ${x['name']}',
                    style: AppText.s(12.5, W.w6, color: x['past'] == true ? AppColors.badText : AppColors.text2)),
              ),
          ]),
      ]),
    );
  }
}
