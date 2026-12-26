import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/live/fresh.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/overlays.dart' show showToast, ToastKind, showAppMenu, MenuEntry;
import 'train_history.dart' show histPage, histTile, HistSkeleton;
import 'train_model.dart' show TrainData;
import 'workout_edit.dart' show showLogPastWorkout;
import 'workout_screen.dart' show openWorkout;

/// Train → Remaining (Probid 9 Dec 2026, D-114): this week's workouts not done yet, Monday to Sunday, each with
/// Start as today. Done today it counts for its own day and today's card shows it; today's own workout then moves
/// here. One workout a day: once one is finished today, nothing here starts until tomorrow. Next week starts fresh.
class RemainingItem {
  RemainingItem(Map<String, dynamic> j)
      : date = DateTime.parse('${j['date']}'),
        dayId = j['program_day'] as int,
        name = '${j['name'] ?? 'Workout'}',
        exercises = (j['exercises'] as num? ?? 0).toInt(),
        sets = (j['sets'] as num? ?? 0).toInt(),
        past = j['past'] == true,
        today = j['today'] == true;
  final DateTime date;
  final int dayId;
  final String name;
  final int exercises, sets;
  final bool past, today;
}

class RemainingScreen extends StatefulWidget {
  const RemainingScreen({super.key});
  @override
  State<RemainingScreen> createState() => _RemainingScreenState();
}

class _RemainingScreenState extends State<RemainingScreen> {
  List<RemainingItem>? _items;
  bool _todayDone = false, _live = false;

  /// Days of this week before today with no workout on them: where a remaining one can be logged afterwards.
  List<DateTime> _logDays = const [];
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
      final j = await Services.api.get<Map<String, dynamic>>('me/train/remaining/');
      if (!mounted) return;
      setState(() {
        _items = [for (final x in (j['items'] as List? ?? const [])) RemainingItem((x as Map).cast<String, dynamic>())];
        _todayDone = j['today_done'] == true;
        _live = j['in_progress'] == true;
        _logDays = [for (final x in (j['log_days'] as List? ?? const [])) DateTime.parse('$x')];
        _error = null;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.offline ? 'You are offline. Connect to see your remaining workouts.' : 'Could not load. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final n = items?.length ?? 0;
    final children = <Widget>[
      if (items == null && _error != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(spacing: 10, children: [
            Text(_error!, textAlign: TextAlign.center, style: AppText.s(13.5, W.w5, color: AppColors.muted)),
            CaButton('Try again', kind: CaBtnKind.out, small: true, expand: false, onPressed: _load),
          ]),
        )
      else if (items == null)
        const HistSkeleton(cards: 3, header: false)
      else if (items.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 24),
          child: CaEmpty(icon: AppIcons.checkCircle, title: 'Nothing remaining', sub: 'Every workout of this week is done or still on its day.'),
        )
      else ...[
        for (final x in items) Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(x)),
      ],
    ];
    return RefreshIndicator(
      color: AppColors.accent,
      onRefresh: _load,
      child: histPage(
        context,
        title: 'Remaining workouts',
        sub: items == null ? 'This week' : (n == 0 ? 'This week' : '$n left this week'),
        backTip: 'Train',
        onBack: () => context.go('/train'),
        children: children,
      ),
    );
  }

  static String _d(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// The dropdown under Start as today (Probid 26 Dec): start it now on today, log it on its own day (done that
  /// day, not logged), or log it on another day of this week before today. Logged on another day it counts for its
  /// own day. Days that already have a workout are not listed (one workout a day).
  void _pickDay(BuildContext anchor, RemainingItem x, bool can, List<DateTime> days) {
    final own = DateFormat('EEEE').format(x.date);
    final others = [for (final d in days) if (!DateUtils.isSameDay(d, x.date)) d];
    final onOwn = x.past && days.any((d) => DateUtils.isSameDay(d, x.date));
    showAppMenu(anchor, width: 260, sheetOnPhone: false, [
      MenuEntry(
        'Start now, as today',
        icon: AppIcons.play,
        sub: can ? 'Log it live, on ${DateFormat('EEE d MMM').format(DateTime.now())}' : (_live ? 'A workout is running' : 'You did today’s workout'),
        onTap: can
            ? () => openWorkout(context, '?start=${x.dayId}&for=${_d(x.date)}')
            : () => showToast(context, _live ? 'A workout is running' : 'You did today’s workout',
                sub: _live ? 'Finish or end it first.' : 'One workout a day. Log it on another day of this week.', kind: ToastKind.info),
      ),
      if (onOwn) MenuEntry('Log for $own', icon: AppIcons.plus, sub: 'Done on $own, not logged', onTap: () => _logOn(x, x.date)),
      if (others.isNotEmpty) ...[
        const MenuEntry.separator(),
        const MenuEntry.header('Done on another day'),
        for (final d in others)
          MenuEntry('Log on ${DateFormat('EEEE').format(d)}', icon: AppIcons.calendar, end: DateFormat('d MMM').format(d),
              sub: 'Counts for $own', onTap: () => _logOn(x, d)),
      ],
    ]);
  }

  /// Opens the Log workout page with the day's own workout, saved on [on].
  Future<void> _logOn(RemainingItem x, DateTime on) async {
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/train/', query: {'date': _d(x.date), 'own': '1'});
      if (!mounted) return;
      final d = TrainData(j);
      if (await showLogPastWorkout(context, d, on: DateUtils.isSameDay(on, x.date) ? null : on)) {
        Fresh.ping('workout'); // this page and Train reload
      }
    } on ApiError catch (e) {
      if (mounted) showToast(context, e.offline ? 'You are offline' : 'Could not open', sub: e.offline ? 'Connect and try again' : e.shown, kind: ToastKind.warn);
    }
  }

  Widget _card(RemainingItem x) {
    final when = x.today ? 'Today’s workout' : (x.past ? '${DateFormat('EEEE').format(x.date)} · missed' : DateFormat('EEEE').format(x.date));
    final can = !_todayDone && !_live;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Row(spacing: 12, children: [
        histTile(AppIcons.dumbbell, bg: x.past ? AppColors.amberBg : AppColors.tnBlueBg, fg: x.past ? AppColors.amberText : AppColors.accent),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Text(when.toUpperCase(), style: AppText.s(11, W.w8, color: x.past ? AppColors.amberText : AppColors.muted, ls: .5)),
            Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(16, W.w7)),
            Text('${x.exercises} ${x.exercises == 1 ? 'exercise' : 'exercises'} · ${x.sets} ${x.sets == 1 ? 'set' : 'sets'}',
                style: AppText.s(12.5, W.w5, color: AppColors.muted)),
          ]),
        ),
        // "Start as ▾" (Probid 26 Dec: new name, was Start as today) opens a dropdown: which day it is logged on. No play icon: the ▾ says it
        // opens a list, and the text fits a phone row. With nothing to pick (today done, no free day before today)
        // it stays disabled and a tap says why in a toast (Probid 9 Dec).
        Builder(builder: (anchor) {
          final days = _live ? const <DateTime>[] : _logDays;
          final any = can || days.isNotEmpty;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: any
                ? null
                : () => showToast(context, _live ? 'A workout is running' : 'You did today’s workout',
                    sub: _live ? 'Finish or end it first.' : 'One workout a day. Start this one on another day of this week.',
                    kind: ToastKind.info),
            child: CaButton('Start as', trailingIcon: AppIcons.chevronDown, small: true, expand: false,
                onPressed: any ? () => _pickDay(anchor, x, can, days) : null),
          );
        }),
      ]),
    );
  }
}
