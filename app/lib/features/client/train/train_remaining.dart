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
import '../home/home_parts.dart' show ChNote;
import 'train_history.dart' show histPage, histTile, HistSkeleton;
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
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ChNote(
            icon: _todayDone ? AppIcons.checkCircle : AppIcons.calendarAlt,
            bg: _todayDone ? AppColors.okBg : AppColors.accentSoft,
            fg: _todayDone ? AppColors.okText : AppColors.sessText,
            child: Text(
              _todayDone
                  ? 'You did today’s workout. One workout a day: start these on another day of this week.'
                  : 'Do any of these today. It counts for its own day and shows on today. Only this week.',
              style: AppText.s(13, W.w6, color: _todayDone ? AppColors.okText : AppColors.sessText),
            ),
          ),
        ),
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
        CaButton('Start as today', icon: AppIcons.play, small: true, expand: false,
            onPressed: can ? () => openWorkout(context, '?start=${x.dayId}&for=${DateFormat('yyyy-MM-dd').format(x.date)}') : null),
      ]),
    );
  }
}
