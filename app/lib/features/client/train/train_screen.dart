import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/rest_note.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/week_dial.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../home/home_model.dart' show clock, dayShort;
import '../home/home_parts.dart';
import 'exercise_details.dart' show showExerciseDetails;
import 'train_model.dart';
import 'train_parts.dart';
import 'workout_edit.dart';
import '../../../core/widgets/tooltip.dart';
import 'workout_model.dart' show WorkoutController;
import 'workout_screen.dart' show openWorkout;
import 'train_remaining.dart' show showLogHereMenu;

/// Train tab (boards `ClientTrain` phone and `ClientTrainWeb`): the week, today's workout, the
/// coach's note and the exercise blocks. A running workout shows as a bar (phone) or banner (web).
class ClientTrainScreen extends StatefulWidget {
  const ClientTrainScreen({super.key, this.discarded = 0, this.date});

  /// `/train?date=yyyy-mm-dd` (Home workout card → See all): opens on that day.
  final DateTime? date;

  /// Opened right after "Discard workout": shows the "Workout discarded" toast once
  /// (1 = whole workout, 2 = the sets added with "Log more sets").
  final int discarded;

  @override
  State<ClientTrainScreen> createState() => _ClientTrainScreenState();
}

class _ClientTrainScreenState extends State<ClientTrainScreen> {
  final c = TrainController();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    final d = widget.date;
    if (d != null && !DateUtils.isSameDay(d, DateTime.now())) c.day = d;
    c.start();
    _loadLayout();
    c.addListener(_timer);
    WorkoutController.saved.addListener(_reload);
    if (widget.discarded > 0) {
      final again = widget.discarded == 2;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showToast(context, again ? 'Extra sets discarded' : 'Workout discarded',
              sub: again ? 'Your finished workout is kept as it was' : 'Nothing was saved', kind: ToastKind.del);
        }
      });
    }
  }

  /// A workout finished or rated: the card shows it (and drops "Rate it for …").
  void _reload() {
    if (mounted) c.load();
  }

  /// The running workout's clock counts here too.
  void _timer() {
    final live = c.data?.live;
    if (live != null && live.pausedAt == null) {
      _tick ??= Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    } else {
      _tick?.cancel();
      _tick = null;
    }
  }

  @override
  void dispose() {
    WorkoutController.saved.removeListener(_reload);
    _tick?.cancel();
    _stripCtl?.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final d = c.data;
          if (d == null) {
            final e = c.error;
            return Center(
              child: e == null
                  ? const SingleChildScrollView(
                      physics: NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(16, 60, 16, 20),
                      child: Skeleton(child: Column(spacing: 12, children: [SkelCard(lines: 1), SkelCard(lines: 3), SkelCard(lines: 4)])),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
                        Text(e.offline ? 'You are offline' : 'Could not load this', style: AppText.s(15, W.w7)),
                        Text(e.offline ? 'Connect to the internet to load your plan' : e.message, textAlign: TextAlign.center, style: AppText.s(13, W.w4, color: AppColors.muted)),
                        CaButton('Try again', kind: CaBtnKind.out, expand: false, onPressed: c.load),
                      ]),
                    ),
            );
          }
          return context.isPhone ? _phone(d) : _web(d);
        },
      );

  void _go(TrainData d) {
    if (d.live != null) {
      openWorkout(context);
    } else if (d.finished) {
      openWorkout(context, '?reopen=${d.completed!['id']}');
    } else {
      openWorkout(context, '?start=${d.dayId ?? ''}');
    }
  }

  // ─────────────────────────────── Layouts

  Widget _phone(TrainData d) {
    final live = d.live;
    // no plan: never a list of empty days, one clear message instead (Probid 10 Dec)
    final list = _weekListLayout && d.weekRows.isNotEmpty && d.hasPlan;
    final edge = list && _weekListEdge; // rows and the open card run edge to edge
    final rows = list ? _weekList(d) : const <Widget>[];
    Widget side(Widget w) => edge ? Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w) : w;
    return Stack(children: [
      CaPinned(
        // Strong (Probid 18 Nov): the bar keeps only the History icon, the title scrolls with the page
        head: CaTopBar(title: 'Train', actions: [
          // a named button like Log food / Log weight, not an icon alone (Probid 19 Nov)
          // Remaining workouts of this week (Probid 9 Dec, D-114), next to History
          CaBarText('Remaining', icon: AppIcons.calendarAlt, count: d.hasPlan ? d.weekRemaining : 0, onTap: d.hasPlan ? () => context.go('/train/remaining') : null), // off with no plan (Probid 10 Dec)
          CaBarText('History', icon: AppIcons.clock, onTap: () => context.go('/train/history')),
          _layoutMenu(),
        ]),
        body: RefreshIndicator(
        onRefresh: c.load,
        color: AppColors.accent,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(edge ? 0 : 16, 4, edge ? 0 : 16, live == null ? 20 : 84),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            // the week list: "n of m done" right of the title, the remaining count on the Remaining button (Probid
            // 1 Jan 2027: the "This week" line + bars removed)
            side(Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: CaPageTitle('Train',
                    sub: d.programLine,
                    trailing: list && d.weekPlanned > 0
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
                              AppIcon(AppIcons.checkCircle, size: 15, color: d.weekDone > 0 ? AppColors.okText : AppColors.muted),
                              Text('${d.weekDone} of ${d.weekPlanned} done', style: AppText.s(13, W.w7, color: d.weekDone > 0 ? AppColors.okText : AppColors.text2)),
                            ]),
                          )
                        : null))),
            // D-115 (Probid 9 Dec, design B): the week as a list, the picked day open as one card
            if (edge) ...[
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: rows),
            ] else if (list)
              ...rows
            else if (_weekListLayout && !d.hasPlan)
              _noPlan(d)
            else ...[
              if (d.strip.isNotEmpty) _dial(d),
              _today(d),
              if (!c.switching && !d.moved && d.leftExercises.isEmpty) for (final b in d.blocks) _block(d, b),
              if (!c.switching) ?_leftBlock(d),
            ],
          ]),
        ),
      ),
      ),
      // The app-wide mini bar (F33) shows the running workout once it is loaded; this bar only covers the moment before.
      if (live != null)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ValueListenableBuilder(
            valueListenable: WorkoutController.live,
            builder: (_, c, _) => c != null ? const SizedBox.shrink() : _liveBar(d, live),
          ),
        ),
    ]);
  }

  Widget _web(TrainData d) => CaWeb(
        web: true,
        child: CaPinned(
        web: true,
        head: _top(d),
        body: RefreshIndicator(
          onRefresh: c.load,
          color: AppColors.accent,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(32, 4, 32, 72),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: LayoutBuilder(builder: (context, box) {
                  final two = box.maxWidth >= 680;
                  final left = [
                    if (!c.switching && !d.moved && d.leftExercises.isEmpty) for (final b in d.blocks) _block(d, b),
                    if (!c.switching) ?_leftBlock(d),
                  ];
                  final right = [_today(d), if (!c.switching && !d.moved) ?_note(d)];
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: [
                    if (d.live != null) _liveBanner(d, d.live!),
                    if (d.strip.isNotEmpty) _week(d, web: (box.maxWidth - 10) / 7 >= 92),
                    // A rest day (no exercises) has nothing on the left: the day card takes the full width.
                    if (two && left.isNotEmpty)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
                        Expanded(flex: 6, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: left)),
                        Expanded(flex: 5, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: right)),
                      ])
                    else
                      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [...right, ...left]),
                  ]);
                }),
              ),
            ),
          ),
        ),
      ));

  // ─────────────────────────────── Week list (phone, D-115)

  /// Phone Train page (Probid 9 Dec, design B): this week's progress line, then one row per date. The picked date
  /// (today at first) is open as a dark card with its exercises, the coach's note and its buttons; tapping another
  /// row opens that one. Every date has its own row, rest days too (Probid 10 Dec: not grouped).
  List<Widget> _weekList(TrainData d) {
    final rows = d.weekRows;
    final picked = c.day ?? DateTime.now();
    // a workout was finished or undone: what we remembered of the other days may be old
    final sig = '${d.weekDone}/${d.weekRemaining}/${d.live?.id}';
    if (sig != _seenSig) {
      _seen.clear();
      _seenSig = sig;
    }
    final out = <Widget>[];
    var i = 0;
    while (i < rows.length) {
      final x = rows[i];
      final open = DateUtils.isSameDay(x.date, picked);
      out.add(KeyedSubtree(key: _dayKeys.putIfAbsent(DateUtils.dateOnly(x.date), GlobalKey.new), child: _daySlot(d, x, open)));
      i++;
    }
    return out;
  }

  /// Phone layout (Probid 9 Dec): true = Layout 2, the week list (design B). false = Layout 1, the earlier week
  /// strip + day card + coach note. Picked from ⋮ next to History and kept on this phone only (no database).
  static bool _weekListLayout = true;
  static const _layoutKey = 'train_layout';

  Future<void> _loadLayout() async {
    try {
      final p = await SharedPreferences.getInstance();
      final two = (p.getInt(_layoutKey) ?? 2) != 1;
      if (two != _weekListLayout && mounted) setState(() => _weekListLayout = two);
    } catch (_) {}
  }

  Future<void> _setLayout(bool two) async {
    if (two == _weekListLayout) return;
    setState(() => _weekListLayout = two);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_layoutKey, two ? 2 : 1);
    } catch (_) {}
  }

  /// ⋮ next to History: Layout 1 / Layout 2.
  Widget _layoutMenu() => Builder(
        builder: (ctx) => CaBarIcon(
          tooltip: 'Layout',
          icon: RotatedBox(quarterTurns: 1, child: AppIcon(AppIcons.dots, size: 20, color: AppColors.text2)),
          onTap: () => showAppMenu(ctx, [
            MenuEntry('Layout 1', sub: 'Week strip and cards', selected: !_weekListLayout, onTap: () => _setLayout(false)),
            MenuEntry('Layout 2', sub: 'Week list', selected: _weekListLayout, onTap: () => _setLayout(true)),
          ], width: 210, sheetOnPhone: false),
        ),
      );

  /// true = week list with no left / right margin (tried 9 Dec). Probid 10 Dec: keep the margin and the border,
  /// so false: rounded rows and a bordered card inside the page margin.
  static const _weekListEdge = false;

  final _dayKeys = <DateTime, GlobalKey>{};
  final _seen = <DateTime, TrainData>{};
  String _seenSig = '';
  static const _fold = Duration(milliseconds: 380);
  bool _openWasLoading = false;

  /// A tapped row opens with a soft slide: the card grows in place and the page glides so it sits in view
  /// (Probid 9 Dec: smooth scroll in the week list).
  void _openRow(DateTime day) {
    c.pick(day);
    // once the fold is over, so the page glides to where the card ended up
    Future.delayed(_fold + const Duration(milliseconds: 30), () {
      if (mounted) _reveal();
    });
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _dayKeys[DateUtils.dateOnly(c.day ?? DateTime.now())]?.currentContext;
        if (ctx == null || !mounted) return;
        Scrollable.ensureVisible(ctx, alignment: .12, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      });

  Widget _dayNo(WeekRow x, {required Color fg, required Color sub}) => SizedBox(
        width: 42,
        child: Column(spacing: 0, children: [
          Text((x.isToday ? 'Today' : DateFormat('EEE').format(x.date)).toUpperCase(), style: AppText.s(10.5, W.w7, color: sub, ls: .3)),
          Text('${x.date.day}', style: AppText.s(18, W.w8, color: fg, tabular: true)),
        ]),
      );

  /// Layout 2 with no workout plan (Probid 10 Dec): the week list's own shape as three placeholder rows with
  /// skeleton lines, each a little fainter than the one above. The first carries the words, its skeleton very
  /// faint behind them.
  Widget _noPlan(TrainData d) {
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: AppColors.line2, borderRadius: BorderRadius.circular(h / 2)));
    Widget bones(double w) => Row(spacing: 12, children: [
          SizedBox(width: 42, child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [bar(24, 7), bar(18, 12)])),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, spacing: 7, children: [bar(w, 11), bar(w * .7, 8)])),
          bar(56, 22),
        ]);
    Widget ghost(double o, double w, {String? text}) => Opacity(
          opacity: o,
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(16)),
            child: text == null
                ? bones(w)
                : Stack(alignment: Alignment.center, children: [
                    Opacity(opacity: .3, child: bones(w)),
                    Text(text, textAlign: TextAlign.center, style: AppText.s(14, W.w7, color: AppColors.text)),
                  ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      ghost(1, 130, text: d.planStarts == null ? 'No plan is assigned to you yet' : 'Your plan starts from ${dayShort(d.planStarts!.starts)}'),
      ExcludeSemantics(child: ghost(.8, 110)),
      ExcludeSemantics(child: ghost(.55, 140)),
      ExcludeSemantics(child: ghost(.3, 100)),
    ]);
  }

  /// Layout 1 (week strip) with no workout plan (Probid 10 Dec): no message card. The page's own shape as soft
  /// skeletons (the day card, then exercise rows, each fainter), with the words written on the day card.
  Widget _noPlanCard(TrainData d) {
    final coach = d.coachFirst.trim().isEmpty ? 'Your coach' : d.coachFirst;
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: AppColors.line2, borderRadius: BorderRadius.circular(h / 2)));
    final card = Container(
      decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(16)),
      child: Opacity(
        opacity: .3,
        child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          bar(110, 9),
          bar(150, 18),
          Row(spacing: 8, children: [bar(64, 22), bar(88, 22), bar(56, 22)]),
          bar(200, 9),
          const SizedBox(height: 2),
          Row(children: [Expanded(child: Align(alignment: Alignment.centerLeft, child: bar(130, 9))), bar(104, 34)]),
        ]),
        ),
      ),
    );
    // the words in their own clear place above the skeleton, centred: icon, title, line (Probid 10 Dec)
    final words = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(spacing: 4, children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
          child: AppIcon(AppIcons.dumbbell, size: 21, color: AppColors.accentText),
        ),
        Text(d.planStarts == null ? 'No workout plan yet' : 'Your plan starts from ${dayShort(d.planStarts!.starts)}', textAlign: TextAlign.center, style: AppText.s(16, W.w8)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Text(d.planStarts == null ? '$coach has not given you a workout plan. Your workouts will show here as soon as it is ready.' : 'Your workouts show here from that day.',
              textAlign: TextAlign.center, style: AppText.s(13, W.w5, color: AppColors.muted, h: 1.4)),
        ),
      ]),
    );
    Widget row(double o, double w) => Opacity(
          opacity: o,
          child: Container(
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(16)),
            child: Row(spacing: 12, children: [
              Container(width: 42, height: 42, decoration: BoxDecoration(color: AppColors.line2, borderRadius: BorderRadius.circular(10))),
              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, spacing: 7, children: [bar(w, 11), bar(w * .75, 8)])),
              bar(14, 14),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      words,
      ExcludeSemantics(child: card),
      ExcludeSemantics(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [row(.75, 140), row(.5, 110), row(.28, 130)])),
    ]);
  }

  /// One date of the week list. Closed it is a row; open it is the same row grown into a card: the row keeps its
  /// place, its edge turns to the brand colour and the workout unfolds under it, the whole border around it all the
  /// way (Probid 10 Dec: the row itself expands, nothing cut, no ghost of the other state). The day that was open
  /// folds back the same way at the same time.
  Widget _daySlot(TrainData d, WeekRow x, bool open) {
    final key = DateUtils.dateOnly(x.date);
    if (!c.switching && DateUtils.isSameDay(d.date, x.date)) _seen[key] = d;
    // this day's details: fresh when loaded, else what we saw last (shown at once, replaced when the load is back)
    final dd = open ? _seen[key] : null;
    if (open) {
      if (_openWasLoading && dd != null) _reveal();
      _openWasLoading = dd == null;
    }
    final st = x.status;
    final missed = st == 'missed', moved = st == 'moved';
    final done = st == 'done' || st == 'done_for';
    final day = DateFormat('EEE').format(x.date);
    final soft = AppColors.muted;
    var name = done ? x.doneName : (moved ? 'No workout' : (x.rest ? 'Rest day' : x.planned));
    final plan = '${x.exercises} ${x.exercises == 1 ? 'exercise' : 'exercises'} · ${x.sets} ${x.sets == 1 ? 'set' : 'sets'}';
    final sub = switch (st) {
      'done' => '${x.minutes} min · ${x.setsDone} of ${x.setsPlanned} sets',
      'done_for' => '${DateFormat('EEEE').format(x.doneFor!)}’s workout · ${x.minutes} min',
      'moved' => '${x.planned} done on ${DateFormat('EEEE').format(x.doneOn!)}',
      'missed' => 'Missed · ${x.exercises} ${x.exercises == 1 ? 'exercise' : 'exercises'}',
      'pushed' => 'In Remaining · $plan',
      'rest' => 'Rest',
      _ => plan,
    };
    final subC = missed && !open ? AppColors.warnText : soft;
    final subs = <Widget>[];
    Widget? pill;
    if (dd != null) {
      final n = dd.exercises.length;
      final rest = dd.rest && n == 0;
      name = dd.moved ? 'No workout' : (rest ? 'Rest day' : dd.dayName);
      if (!rest && !dd.moved) {
        subs.add(Text(
            dd.finished
                ? [if (x.minutes > 0) '${x.minutes} min', '${x.setsDone} of ${x.setsPlanned} sets done'].join(' · ')
                : [if (dd.minutes > 0) 'About ${dd.minutes} min', '$n ${n == 1 ? 'exercise' : 'exercises'}', '${dd.totalSets} sets'].join(' · '),
            style: AppText.s(12.5, W.w5, color: soft)));
        if (dd.doneFor != null) {
          subs.add(Text('${DateFormat('EEEE').format(dd.doneFor!)}’s workout, done ${dd.isToday ? 'today' : 'on this day'}', style: AppText.s(12.5, W.w6, color: AppColors.okText)));
        }
        if (dd.finished) pill = CaPill(dd.isToday ? 'Completed today' : 'Done', tone: CaTone.green);
      }
    } else if (!x.rest) {
      subs.add(Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: subC)));
    }
    Widget? right;
    if (!open) {
      if (done) {
        right = CaPill('Done', tone: CaTone.green);
      } else if (moved) {
        right = CaPill('Done on ${DateFormat('EEE').format(x.doneOn!)}', tone: CaTone.blue);
      } else if (x.canStart && x.dayId != null) {
        right = CaButton('Start as today', kind: CaBtnKind.out, small: true, expand: false,
            onPressed: () => openWorkout(context, '?start=${x.dayId}&for=${DateFormat('yyyy-MM-dd').format(x.date)}'));
      }
    }
    final bg = open ? AppColors.white : (missed ? AppColors.warnBg : AppColors.sub);
    final quiet = !open && (moved || x.rest);
    final head = ConstrainedBox(
      constraints: BoxConstraints(minHeight: x.rest && !open ? 38 : 44),
      child: Row(spacing: 12, children: [
        _dayNo(x, fg: AppColors.text, sub: subC),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 1, children: [
            Row(spacing: 8, children: [
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: _fold,
                  curve: Curves.easeInOutCubic,
                  style: open ? AppText.s(22, W.w8, color: AppColors.text, ls: -0.2) : AppText.s(15, x.rest ? W.w6 : W.w7, color: quiet ? soft : AppColors.text),
                  child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              ?pill,
            ]),
            ...subs,
          ]),
        ),
        ?right,
      ]),
    );
    return AnimatedContainer(
      duration: _fold,
      curve: Curves.easeInOutCubic,
      padding: EdgeInsets.symmetric(horizontal: open ? 16 : 14, vertical: open ? 14 : (x.rest ? 6 : 8.5)),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(_weekListEdge ? 0 : (open ? 20 : 16)),
        // the open day lifts with a shadow only, no border (Probid's pick, 11 Dec 2026); the border stays in the
        // row's own colour so the box does not jump when it opens
        border: Border.all(color: bg, width: 1.5),
        boxShadow: open ? AppShadows.dayCard : const [],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        open
            ? head
            : Semantics(button: true, label: 'Open $day, $name', child: Hover(onTap: () => _openRow(x.date), builder: (_, h, _) => head)),
        // the workout unfolds under the row, inside the same border
        AnimatedSize(
          duration: _fold,
          curve: Curves.easeInOutCubic,
          alignment: Alignment.topCenter,
          child: dd == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: _dayBody(dd, x)),
                ),
        ),
      ]),
    );
  }

  /// What is under an open day's row: its exercises, words, coach note, Rate it and the day's button.
  List<Widget> _dayBody(TrainData d, WeekRow x) {
    final on = AppColors.text;
    final soft = AppColors.muted, line = AppColors.line;
    final live = d.live;
    final n = d.exercises.length;
    final rest = d.rest && n == 0;
    final kids = <Widget>[];
    Widget say(String t) => Container(
          padding: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
          child: Text(t, style: AppText.s(13, W.w5, color: soft, h: 1.45)),
        );
    if (d.moved) {
      final onDay = DateFormat('EEEE d MMM').format(d.doneOn!), day = DateFormat('EEEE').format(d.date);
      kids.add(say(d.doneOn!.isBefore(d.date)
          ? '$day’s workout (${d.dayName}) was done early, on $onDay.'
          : 'Missed on $day. Its workout (${d.dayName}) was done on $onDay.'));
    } else if (rest) {
      kids.add(Container(
        padding: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
        child: RestNote(note: d.note),
      ));
      if (d.isToday && live == null && !d.todayDone && d.weekRemaining > 0) {
        kids.add(CaButton('Do a remaining workout', kind: CaBtnKind.out, small: true, onPressed: () => context.go('/train/remaining')));
      }
      // a past rest day of this week: another day's workout was done on it (D-137, Probid 1 Jan 2027)
      if (d.logHere.isNotEmpty) kids.add(Align(alignment: Alignment.centerRight, child: _logHereBtn(d, 'Log a workout')));
    } else {
      kids.add(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final e in d.exercises)
          if (!e.left) _cardEx(d, e),
        // planned, not logged in the finished workout (Probid 23 Dec): a label line, Log now, then those exercises
        if (d.leftExercises.isNotEmpty) ...[
          _leftHead(d),
          for (final e in d.leftExercises) _cardEx(d, e, left: true),
        ],
      ]));
      final words = <String>[
        if (!d.finished && d.isPast) (d.canCatchUp ? 'Missed. Do it today, it counts for ${DateFormat('EEEE').format(d.date)}.' : (d.todayDone ? 'Not done. You did a workout today, do this one another day.' : 'Not done.')),
        if (!d.finished && !d.isPast && !d.isToday && d.canCatchUp) 'You can do it today too, it counts for ${DateFormat('EEEE').format(d.date)}.',
      ];
      if (words.isNotEmpty) kids.add(say(words.join(' ')));
      if (d.note.isNotEmpty) {
        kids.add(Container(
          padding: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '${d.coachFirst}: ', style: TextStyle(fontWeight: W.w7, color: on)),
              TextSpan(text: d.note),
            ]),
            style: AppText.s(13, W.w5, color: soft, h: 1.45),
          ),
        ));
      }
      // not rated yet: one plain line, not a card (Probid 9 Dec)
      final w = d.completed;
      if (live == null && w != null && w['effort'] == null) {
        kids.add(Semantics(
          button: true,
          label: 'Rate it',
          child: Hover(
            onTap: () => openWorkout(context, '?review=${w['id']}'),
            builder: (_, h, _) => Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
              child: Row(spacing: 8, children: [
                Expanded(child: Text('How hard was it? Tell ${d.coachFirst}', style: AppText.s(13, W.w5, color: soft))),
                Text('Rate it', style: AppText.s(13.5, W.w7, color: AppColors.accentText)),
                AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.accentText),
              ]),
            ),
          ),
        ));
      }
      // the day's buttons: same rules as the card on wider screens
      final past = editablePastDay(d.date);
      if (d.isToday) {
        // another day's workout running (catch-up / remaining exercises): today's own one waits, Continue is on the banner
        final mine = live != null && !live.other ? live : null, busy = live != null && mine == null;
        final label = mine != null ? 'Continue workout' : (d.finished ? 'Edit workout' : 'Start today');
        // the day's main button: small, on the right (Probid 9 Dec)
        kids.add(Align(alignment: Alignment.centerRight, child: CaButton(label, small: true, expand: false, icon: d.finished && mine == null ? AppIcons.edit : AppIcons.play, onPressed: n == 0 || busy ? null : () => _go(d))));
      } else if (d.finished && (past || d.doneOn != null)) {
        kids.add(Align(alignment: Alignment.centerRight, child: CaButton('Edit workout', small: true, expand: false, icon: AppIcons.edit, onPressed: () => _edit(d))));
      } else if (d.canCatchUp && n > 0 && live == null) {
        // only Start as today here (Probid 9 Dec: no "Log for Tue" next to it); a missed day can also hold another
        // day's workout done on it (D-137)
        kids.add(Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
          if (d.logHere.isNotEmpty) _logHereBtn(d, 'Log another'),
          _startAsToday(d),
        ]));
      } else if (!d.finished && past && n > 0) {
        kids.add(Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
          if (d.logHere.isNotEmpty) _logHereBtn(d, 'Log another'),
          CaButton('Log this workout', small: true, expand: false, icon: AppIcons.plus, kind: CaBtnKind.out, onPressed: () async {
            if (await showLogPastWorkout(context, d)) c.load();
          }),
        ]));
      }
    }
    return kids;
  }

  // ─────────────────────────────── Header

  Widget _top(TrainData d) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(spacing: 10, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text('Train', style: AppText.s(26, W.w8, ls: -0.26)),
              if (d.programLine.isNotEmpty) Text(d.programLine, style: AppText.s(13, W.w6, color: AppColors.muted)),
            ]),
          ),
          if (d.hasPlan) chSm('Remaining', () => context.go('/train/remaining'), icon: AppIcons.calendarAlt),
          chSm('History', () => context.go('/train/history'), icon: AppIcons.clock),
        ]),
      );

  /// "Tuesday's workout, done today": today's card shows another day's workout done today (D-114, Probid 9 Dec).
  /// Swap day is gone from the client app: Remaining + Start as today do the same, more freely (Probid 9 Dec).
  Widget _doneForNote(DateTime day) => ChNote(
        icon: AppIcons.checkCircle,
        bg: AppColors.okBg,
        fg: AppColors.okText,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        child: Text('${DateFormat('EEEE').format(day)}’s workout, done today', style: AppText.s(13, W.w6, color: AppColors.okText)),
      );

  /// D-137 (Probid 1 Jan 2027): "Log a workout ▾" on a free past day of this week: pick today's, a later or another
  /// missed workout that was done on this day. Opens a dropdown, then the Log workout page.
  Widget _logHereBtn(TrainData d, String label) => Builder(
      builder: (anchor) => CaButton(label, trailingIcon: AppIcons.chevronDown, kind: CaBtnKind.out, small: true, expand: false,
          onPressed: () => showLogHereMenu(anchor, d)));

  /// The right end of a past day's button row: "Log another ▾" (D-137) before the day's own button.
  Widget _endBtns(TrainData d, Widget? own) => d.logHere.isEmpty && own != null
      ? own
      : Flexible(
          child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
            if (d.logHere.isNotEmpty) _logHereBtn(d, 'Log another'),
            ?own,
          ]),
        );

  Widget _startAsToday(TrainData d) => CaButton('Start as today', icon: AppIcons.play, small: true, expand: false,
      onPressed: () => openWorkout(context, '?start=${d.dayId}&for=${DateFormat('yyyy-MM-dd').format(d.date)}'));

  // ─────────────────────────────── Week (`tn-week`)

  Widget _week(TrainData d, {required bool web}) {
    final narrow = MediaQuery.sizeOf(context).width < 1180;
    // the tapped day has loaded: go back to what the data says
    if (_tapped != null && d.strip.any((x) => x.today && DateUtils.isSameDay(x.date, _tapped))) _tapped = null;
    // Same strip as Food (Probid 30 Nov): last week and this week in one row you swipe, opened on this week
    // (on a Monday from last Saturday, so the last days show too).
    final pad = web ? 5.0 : 8.0;
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: LayoutBuilder(builder: (_, b) {
        final w = b.maxWidth / 7;
        final start = d.strip.length <= 7 ? 0 : (DateTime.now().weekday == 1 ? 5 : 7);
        return SizedBox(
          height: web ? 48 : 72,
          child: ListView.builder(
            controller: _stripCtl ??= ScrollController(initialScrollOffset: w * start),
            scrollDirection: Axis.horizontal,
            itemExtent: w,
            itemCount: d.strip.length,
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _weekDay(d.strip[i], web: web, narrow: narrow),
            ),
          ),
        );
      }),
    );
  }

  ScrollController? _stripCtl;

  /// Phone, Layout 1: the strip as a dial, edge to edge, no card (Probid 10 Dec). With no plan it is only this
  /// week: there is nothing in last week to swipe back to.
  Widget _dial(TrainData d) {
    if (_tapped != null && d.strip.any((x) => x.today && DateUtils.isSameDay(x.date, _tapped))) _tapped = null;
    final now = DateTime.now();
    final strip = !d.hasPlan && d.strip.length > 7 ? d.strip.sublist(d.strip.length - 7) : d.strip;
    final days = [
      for (final x in strip)
        DialDay(x.date, done: x.done, dashed: x.rest, today: DateUtils.isSameDay(x.date, now), label: '${DateFormat('EEE d').format(x.date)} ${x.rest ? 'rest' : x.name}${x.done ? ', done' : ''}'),
    ];
    final sel = _tapped != null ? strip.indexWhere((x) => DateUtils.isSameDay(x.date, _tapped)) : strip.indexWhere((x) => x.today);
    return LayoutBuilder(builder: (_, b) {
      final start = strip.length <= 7 ? 0 : (now.weekday == 1 ? 5 : 7);
      return WeekDial(
        days: days,
        selected: sel,
        controller: _stripCtl ??= ScrollController(initialScrollOffset: WeekDial.offsetFor(start, b.maxWidth + 32)),
        onTap: (i) {
          setState(() => _tapped = strip[i].date);
          c.pick(strip[i].date);
        },
      );
    });
  }

  /// The day just tapped: it lights up at once, before the day's data comes back (taps felt missed, Probid 30 Nov).
  DateTime? _tapped;

  Widget _weekDay(TrainDay day, {required bool web, required bool narrow}) => Hover(
        onTap: () {
          setState(() => _tapped = day.date);
          c.pick(day.date);
        },
        builder: (_, h, _) => _weekDayBox(day, web: web, narrow: narrow, hover: h),
      );

  /// [TrainDay.today] is the day shown (picked in the strip); the ring marks the real today.
  Widget _weekDayBox(TrainDay day, {required bool web, required bool narrow, required bool hover}) {
    final today = _tapped != null ? DateUtils.isSameDay(_tapped, day.date) : day.today, rest = day.rest;
    final real = DateUtils.isSameDay(day.date, DateTime.now());
    final wd = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day.date.weekday - 1];
    final ink = today ? AppColors.sessText : AppColors.text;
    final future = day.date.isAfter(DateTime.now());
    final size = web && narrow ? 16.0 : 18.0;
    final Widget mark;
    if (day.done) {
      mark = Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.okSolid, shape: BoxShape.circle),
        child: AppIcon(AppIcons.check, size: size == 18 ? 11 : 10, color: AppColors.onAccent, stroke: 3),
      );
    } else if (real) {
      mark = Container(width: size, height: size, decoration: BoxDecoration(color: AppColors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.accent, width: 2)));
    } else if (rest) {
      mark = DashedCircle(size: size);
    } else {
      mark = Container(width: size, height: size, decoration: BoxDecoration(color: AppColors.sub, shape: BoxShape.circle));
    }
    final wdText = Text(real ? 'Today' : wd, style: AppText.s(11, W.w6, color: today ? AppColors.sessText : AppColors.muted));
    // Weekday and date only (D-87): no workout names in the strip; the mark shows rest / done.
    final dim = (rest || future) && !today;
    final name = Text('${day.date.day}', maxLines: 1, style: AppText.s(web ? (narrow ? 12 : 12.5) : 11.5, dim ? W.w6 : W.w7, color: dim ? AppColors.muted : ink));
    return Semantics(
      button: true,
      selected: today,
      label: '$wd ${rest ? 'rest' : day.name}${day.done ? ', done' : ''}${real ? ', today' : ''}',
      child: Container(
        padding: web ? EdgeInsets.symmetric(horizontal: narrow ? 6 : 10, vertical: 6) : const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
        decoration: BoxDecoration(
          color: today ? AppColors.accentSoft : (hover ? AppColors.outlineHover : null),
          borderRadius: BorderRadius.circular(10),
          border: today && web ? Border.all(color: AppColors.accentRing) : null,
        ),
        child: web
            ? Row(spacing: narrow ? 6 : 8, children: [
                mark,
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [wdText, name])),
              ])
            : Column(spacing: 3, children: [wdText, name, mark]),
      ),
    );
  }

  // ─────────────────────────────── Today card (`tn-sum`)

  Future<void> _edit(TrainData d) async {
    final id = '${d.completed?['id'] ?? ''}';
    if (id.isEmpty) return;
    if (await showEditWorkout(context, id)) c.load();
  }

  /// One exercise on the open day card (Probid 23 Dec): name, target and a ? at the end that opens its detail page
  /// (the row itself does not). Logged in the finished workout = a green tick; logged later = "Done Wed".
  Widget _cardEx(TrainData d, TrainEx e, {bool left = false}) {
    final later = e.doneOn;
    final ticked = d.finished && !left && (e.setsDone > 0 || later != null);
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
      child: Row(spacing: 8, children: [
        if (ticked) AppIcon(AppIcons.check, size: 15, color: AppColors.okText),
        Expanded(
          child: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppText.s(14, W.w6, color: left ? AppColors.muted : AppColors.text)),
        ),
        Text(later != null ? 'Done ${DateFormat('EEE').format(later)}' : e.target.split(' · ').first,
            style: AppText.s(12.5, later != null ? W.w6 : W.w5, color: later != null ? AppColors.okText : AppColors.muted, tabular: true)),
        _help(e),
      ]),
    );
  }

  /// ? at the end of an exercise row: its detail page (how to do it, history, records).
  Widget _help(TrainEx e) => SizedBox(
        width: 36,
        height: 40,
        child: AppTooltip(
          message: 'About ${e.name}',
          child: Semantics(
            button: true,
            label: 'About ${e.name}',
            child: Hover(
              onTap: () => showExerciseDetails(context, exerciseId: e.exId, name: e.name),
              builder: (_, h, _) => Center(child: AppIcon(AppIcons.help, size: 18, color: h ? AppColors.accentText : AppColors.muted)),
            ),
          ),
        ),
      );

  /// "REMAINING · 2" over the exercises the finished workout did not log, with Log now (Probid 23 Dec): they are
  /// logged on the day they are done, as their own log, and count for the same planned day.
  Widget _leftHead(TrainData d) {
    final l = d.left;
    final n = d.leftExercises.length;
    final canLog = l != null && l.canLog && d.live == null;
    return Container(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
      child: Row(spacing: 10, children: [
        Expanded(
          child: Text('REMAINING · $n ${n == 1 ? 'EXERCISE' : 'EXERCISES'}',
              style: AppText.s(11.5, W.w8, color: AppColors.amberText, ls: .5)),
        ),
        if (l != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: canLog
                ? null
                : () => showToast(context, d.live != null ? 'A workout is running' : 'This week is over',
                    sub: d.live != null ? 'Finish or end it first.' : 'Remaining exercises can be logged until Sunday of that week.',
                    kind: ToastKind.info),
            child: CaButton('Log now', kind: CaBtnKind.out, small: true, expand: false, icon: AppIcons.play,
                onPressed: canLog ? () => openWorkout(context, '?part=${l.workout}') : null),
          ),
      ]),
    );
  }

  /// Layout 1 and the web page, a finished workout with exercises left (Probid 23 Dec: the done ones look the same as
  /// the remaining ones): "DONE · n EXERCISES" with plain ✓ rows, then "REMAINING" with Log now and its rows.
  Widget? _leftBlock(TrainData d) {
    if (d.leftExercises.isEmpty || d.moved) return null;
    final done = [for (final e in d.exercises) if (!e.left) e];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (done.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Text('DONE · ${done.length} ${done.length == 1 ? 'EXERCISE' : 'EXERCISES'}',
              style: AppText.s(11.5, W.w8, color: AppColors.okText, ls: .5)),
        ),
        for (final e in done) _cardEx(d, e),
      ],
      _leftHead(d),
      for (final e in d.leftExercises) _cardEx(d, e, left: true),
      Container(height: 1, color: AppColors.line),
    ]);
  }

  /// A day whose own workout was done on another day (Probid 9 Dec): empty, one line where it went.
  /// Tuesday done on Wednesday: "Missed on Tuesday, done on Wednesday". Thursday done on Wednesday: "Done early".
  Widget _movedCard(TrainData d) {
    final on = d.doneOn!;
    final day = DateFormat('EEEE').format(d.date), onDay = DateFormat('EEEE d MMM').format(on);
    final early = on.isBefore(d.date);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
        Text(dayUpper(d.date).toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.text2, ls: .575)),
        Text('Done on ${DateFormat('EEEE').format(on)}', style: AppText.s(20, W.w8, ls: -0.2)),
        ChNote(
          icon: AppIcons.checkCircle,
          bg: AppColors.okBg,
          fg: AppColors.okText,
          child: Text(
              early
                  ? '$day’s workout (${d.dayName}) was done early, on $onDay.'
                  : 'Missed on $day. Its workout (${d.dayName}) was done on $onDay.',
              style: AppText.s(13, W.w6, color: AppColors.okText)),
        ),
        // no Edit here (Probid 9 Dec): the workout is edited on the day it was done
        CaButton('Back to today', kind: CaBtnKind.out, small: true, expand: false, onPressed: () => c.pick(DateTime.now())),
      ]),
    );
  }

  Widget _today(TrainData d) {
    if (d.moved) return _movedCard(d);
    // a strip day not loaded yet: its shape while it comes (Probid 30 Nov)
    if (c.switching) return const Skeleton(child: Column(spacing: 12, children: [SkelCard(lines: 3), SkelCard(lines: 4)]));
    if (!d.hasPlan) return _noPlanCard(d);
    final live = d.live;
    final n = d.exercises.length;
    // a rest day with the coach's exercises (cardio, mobility) is a normal workout day (Probid 1 Dec)
    final rest = d.rest && n == 0, light = d.rest && n > 0;
    final doneN = d.exercisesDone;
    final s = d.session;
    final swapped = d.strip.where((x) => x.today).firstOrNull?.swappedWith;
    final hero = Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: d.rest ? AppColors.heroRest : AppColors.heroBlue),
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
        Row(children: [
          AppIcon(d.rest ? AppIcons.moon : (d.exercises.any((e) => e.kind == ExKind.cardio) ? AppIcons.run : AppIcons.dumbbell), size: 15, color: AppColors.text2),
          const SizedBox(width: 6),
          Expanded(child: Text('${d.isToday ? 'Today · ' : ''}${dayUpper(d.date)}'.toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.text2, ls: .575))),
          if (d.finished)
            CaPill(d.isToday ? 'Completed today' : 'Done', tone: CaTone.green)
          else if (swapped != null)
            CaPill('Swapped with ${DateFormat('EEE').format(swapped)}', tone: CaTone.blue),
        ]),
        Text(rest ? 'Rest day' : (light ? 'Rest day · ${d.dayName}' : d.dayName), style: AppText.s(24, W.w8, ls: -0.3)),
        // the numbers as small white tags, like Home's workout card; what to have ready in one quiet line under
        // them (Probid 10 Dec: make this card nicer)
        if (!rest)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              if (d.minutes > 0) _tag(AppIcons.clock, '${d.minutes} min'),
              _tag(AppIcons.dumbbell, '$n ${n == 1 ? 'exercise' : 'exercises'}'),
              _tag(null, '${d.totalSets} ${d.totalSets == 1 ? 'set' : 'sets'}'),
            ]),
          ),
        if (!rest && d.kit.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: 'You need  ', style: TextStyle(fontWeight: W.w7, color: AppColors.text2)),
                TextSpan(text: d.kit),
              ]),
              style: AppText.s(12.5, W.w5, color: AppColors.muted, h: 1.35),
            ),
          ),
      ]),
    );
    final body = <Widget>[
      if (light)
        RestNote(note: d.note, title: 'Rest day workout from ${d.coachFirst}', sub: 'Keep it light today.'),
    ];
    // a booked session sits with the day's news, above the buttons (Probid 11 Dec)
    var sessAt = body.length;
    if (rest) {
      body.add(RestNote(note: d.note));
      sessAt = body.length;
      // a rest day today: a remaining workout of this week can be done instead (Probid 9 Dec)
      if (d.isToday && live == null && !d.todayDone) {
        body.add(Align(
          alignment: Alignment.centerRight,
          child: CaButton('Remaining workouts', icon: AppIcons.calendarAlt, kind: CaBtnKind.out, small: true, expand: false,
              onPressed: () => context.go('/train/remaining')),
        ));
      }
      // a past rest day of this week: another day's workout was done on it (D-137, Probid 1 Jan 2027)
      if (!d.isToday) {
        body.add(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          CaButton('Back to today', kind: CaBtnKind.out, small: true, expand: false, onPressed: () => c.pick(DateTime.now())),
          if (d.logHere.isNotEmpty) _logHereBtn(d, 'Log a workout'),
        ]));
      }
    } else if (!d.isToday) {
      // Another day picked in the strip: what was done, or what is planned. Only today starts.
      final c = d.completed;
      // no "N of M exercises done" bar on another day: the note below says it (Probid 9 Dec: less clutter)
      // the day's state as a plain line with a round icon, no box behind it (Probid 11 Dec)
      final dayName = DateFormat('EEEE').format(d.date);
      body.add(d.finished
          ? CardLine(
              icon: AppIcons.checkCircle,
              bg: AppColors.okBg,
              fg: AppColors.okText,
              title: 'Done${d.doneOn != null ? ' on ${DateFormat('EEE d MMM').format(d.doneOn!)}' : ''}',
              sub: '${((c!['duration_seconds'] as num? ?? 0) / 60).round()} min · ${c['sets_done'] ?? 0} ${c['sets_done'] == 1 ? 'set' : 'sets'}')
          : d.isPast
              ? CardLine(
                  icon: AppIcons.alert,
                  bg: AppColors.amberBg,
                  fg: AppColors.amberText,
                  title: d.canCatchUp ? 'Missed on $dayName' : 'Not done',
                  sub: d.canCatchUp
                      ? 'Do it today, it counts for $dayName.'
                      : (d.todayDone && n > 0 ? 'You did a workout today, do this one another day.' : ''))
              : CardLine(
                  icon: AppIcons.calendarAlt,
                  title: 'Planned for ${d.canCatchUp ? dayName : dayUpper(d.date)}',
                  sub: d.canCatchUp ? 'You can do it today too, it counts for $dayName.' : ''));
      sessAt = body.length;
      final r = _rate(d);
      if (r != null) body.add(r);
      // H51a / Probid 5 Dec: a past day of this week (on a Monday last Sunday too): a missed workout can be logged
      // afterwards, a done one edited. Older days only show.
      final yesterday = editablePastDay(d.date);
      // small buttons like Start workout: Back to today on the left, Edit / Log on the right (Probid 18 Nov)
      final back = CaButton('Back to today', kind: CaBtnKind.out, small: true, expand: false, onPressed: () => this.c.pick(DateTime.now()));
      // a later day of this week done today (D-114) can be edited too
      final Widget? act = d.finished && (yesterday || d.doneOn != null)
          ? CaButton('Edit workout', icon: AppIcons.edit, small: true, expand: false, onPressed: () => _edit(d))
          : (yesterday && n > 0
              ? CaButton('Log this workout', icon: AppIcons.plus, small: true, expand: false, onPressed: () async {
                  if (await showLogPastWorkout(context, d)) this.c.load();
                })
              : null);
      if (d.canCatchUp && !d.finished && n > 0 && live == null) {
        // D-113 / D-114 (Vimal, Probid 9 Dec): another day of this week, done today. Start as today is the main
        // button, with Back to today. "Log for <day>" is gone (Probid 9 Dec).
        body.add(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [back, _endBtns(d, _startAsToday(d))]));
      } else {
        body.add(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [back, if (act != null || d.logHere.isNotEmpty) _endBtns(d, act)]));
      }
    } else {
      // another day's workout running (catch-up / remaining exercises): today's own one waits (Probid 25 Dec)
      final mine = live != null && !live.other ? live : null, busy = live != null && mine == null;
      final label = mine != null ? 'Continue workout' : (d.finished ? 'Log more sets' : 'Start today');
      final doneFor = d.doneFor;
      body.addAll([
        // Probid 9 Dec: another day's workout done today shows on today's card, done
        if (doneFor != null) _doneForNote(doneFor),
        if (mine == null && _rate(d) != null) _rate(d)!,
        // today's finished workout: Edit workout (the Strong edit page) on the left, Log more sets on the right, small,
        // one row (Probid 19 Nov); else the progress on the left of the button (Probid 18 Nov)
        if (mine == null && d.finished) ...[
          Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
            Text('$doneN of $n exercises done', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
            ChBar(n == 0 ? 0 : doneN / n, color: AppColors.okSolid),
          ]),
          // one button (Probid 9 Dec): today Edit workout opens the logger again (add / change sets); a past day's
          // Edit workout opens the edit page
          Align(
            alignment: Alignment.centerRight,
            child: CaButton('Edit workout', icon: AppIcons.edit, small: true, expand: false, onPressed: n == 0 || busy ? null : () => _go(d)),
          ),
        ] else
          Row(spacing: 14, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
                Text('$doneN of $n exercises done', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
                ChBar(n == 0 ? 0 : doneN / n, color: AppColors.okSolid),
              ]),
            ),
            CaButton(label, icon: AppIcons.play, small: true, expand: false, onPressed: n == 0 || busy ? null : () => _go(d)),
          ]),
      ]);
    }
    if (s != null) {
      body.insert(
        sessAt,
        CardLine(icon: AppIcons.calendarAlt, title: 'Session with ${s.coach}', sub: '${clock(s.start)} · ${s.isCall ? 'Video call' : s.place}'),
      );
    }
    // phone: the coach's note sits at the bottom of this card, under the buttons, not in a card of its own
    // (Probid's pick, 11 Dec 2026); the web layout keeps its own note card in the right column
    if (context.isPhone && !d.rest && d.note.isNotEmpty) {
      body.add(Container(
        padding: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: _noteBody(d),
      ));
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      // lifted by a shadow only, no border, like the open day of the week list (Probid's pick, 11 Dec 2026)
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(18), boxShadow: AppShadows.dayCard),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        hero,
        Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: body)),
      ]),
    );
  }

  /// A finished workout not rated yet: "How did it go? Tell Aman" opens its Congratulations page again, where the
  /// effort and note are sent (Probid 17 Nov: rate it later).
  Widget? _rate(TrainData d) {
    final w = d.completed;
    if (w == null || w['effort'] != null) return null;
    return ChNote(
      icon: AppIcons.send,
      bg: AppColors.accentSoft,
      fg: AppColors.sessText,
      padding: const EdgeInsets.fromLTRB(11, 6, 6, 6),
      child: Row(spacing: 8, children: [
        Expanded(child: Text('Tell ${d.coachFirst} how hard it was', style: AppText.s(13, W.w6, color: AppColors.sessText))),
        CaButton('Rate it', small: true, expand: false, onPressed: () => openWorkout(context, '?review=${w['id']}')),
      ]),
    );
  }

  /// A small white tag in the day card's head ("25 min", "4 exercises").
  Widget _tag(AppIconData? icon, String t) => Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: AppColors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.line)),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
          if (icon != null) AppIcon(icon, size: 13, color: AppColors.muted),
          Text(t, style: AppText.s(12, W.w7, color: AppColors.text2)),
        ]),
      );

  // ─────────────────────────────── Coach note (`ch-coach`)

  /// The coach's note for this workout, as a message from them (Probid 17 Nov: make it look good): their avatar
  /// and name, a "For this workout" tag, and the note in a chat bubble.
  /// Web only: on the phone the note is inside the day card.
  Widget? _note(TrainData d) {
    if (d.rest || d.note.isEmpty) return null;
    return ChCard(padding: const EdgeInsets.fromLTRB(14, 12, 14, 14), gap: 0, children: [_noteBody(d)]);
  }

  /// Who it is from, then the note in plain dark words: no pill, no tinted bubble (Probid 11 Dec 2026).
  Widget _noteBody(TrainData d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(spacing: 10, children: [
          ChAvatar(d.coachInitials, green: true),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text(d.coachFirst, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w8)),
              Text('Coach note for this workout', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w5, color: AppColors.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Text(d.note, style: AppText.s(14.5, W.w5, color: AppColors.text, h: 1.45)),
      ]);

  // ─────────────────────────────── Blocks (`tn-blk`)

  Widget _block(TrainData d, TrainBlock b) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, spacing: 8, children: [
            Expanded(child: Text(b.name, style: AppText.s(15, W.w8))),
            Flexible(fit: FlexFit.tight, child: Text(b.sub, textAlign: TextAlign.right, style: AppText.s(12.5, W.w6, color: AppColors.muted))),
          ]),
        ),
        // phone: no card box, the list runs edge to edge with a line above, below and between (Strong, Probid 18 Nov)
        _exBox(
          phone: context.isPhone,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, e) in b.items.indexed)
              Hover(
                onTap: () => showExerciseDetails(context, exerciseId: e.exId, name: e.name),
                builder: (_, h, _) => Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
                  child: Row(spacing: 12, children: [
                    ExThumb(e.kind, thumb: e.thumb, video: e.hasVideo && e.mediaKind != 'image'),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                        Text(e.name, style: AppText.s(14.5, W.w7, color: h ? AppColors.accentText : AppColors.text)),
                        Text(e.target, style: AppText.s(12.5, W.w4, color: AppColors.muted)),
                      ]),
                    ),
                    if (e.done) const ChOk('Done', icon: true),
                    AppIcon(AppIcons.chevronRight, size: 17, color: AppColors.muted),
                  ]),
                ),
              ),
          ]),
        ),
      ]);

  Widget _exBox({required bool phone, required Widget child}) => phone
      ? CaBleed(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            decoration: BoxDecoration(color: AppColors.white, border: Border.symmetric(horizontal: BorderSide(color: AppColors.line))),
            child: child,
          ),
        )
      : Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
          child: child,
        );

  // ─────────────────────────────── Running workout

  /// Phone: white bar over the tabs (`cl-wbar`), opens the logger.
  Widget _liveBar(TrainData d, LiveWorkout live) => Hover(
        onTap: () => openWorkout(context),
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 18, 10),
          decoration: BoxDecoration(
            color: h ? AppColors.outlineHover : AppColors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(top: BorderSide(color: AppColors.line), left: BorderSide(color: AppColors.line), right: BorderSide(color: AppColors.line)),
            boxShadow: AppShadows.barUp,
          ),
          child: Row(spacing: 10, children: [
            _wic(paused: live.pausedAt != null),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(live.pausedAt != null ? 'TIMER PAUSED' : 'WORKOUT IN PROGRESS', style: AppText.s(11, W.w7, color: AppColors.muted, ls: .55)),
                Text(clockText(live.elapsed), style: AppText.s(18, W.w8, tabular: true)),
              ]),
            ),
            Text('${live.setsDone} of ${live.setsTotal} sets', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
            _more(live, size: 34),
          ]),
        ),
      );

  Widget _wic({required bool paused, double size = 34, double radius = 10}) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: paused ? AppColors.amberBg : AppColors.accentSoft, borderRadius: BorderRadius.circular(radius)),
        child: AppIcon(paused ? AppIcons.pause : AppIcons.clock, size: 17, color: paused ? AppColors.amberText : AppColors.accent),
      );

  /// Web: banner card under the title (`tn-live`).
  Widget _liveBanner(TrainData d, LiveWorkout live) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
        child: Row(spacing: 14, children: [
          _wic(paused: live.pausedAt != null),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(live.pausedAt != null ? 'TIMER PAUSED' : 'WORKOUT IN PROGRESS', style: AppText.s(11, W.w7, color: AppColors.muted, ls: .55)),
              CutText(live.name, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w8)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(clockText(live.elapsed), style: AppText.s(17, W.w8, tabular: true)),
            Text('${live.setsDone} of ${live.setsTotal} sets', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
          ]),
          CaButton('Continue workout', icon: AppIcons.play, expand: false, onPressed: () => openWorkout(context)),
          _more(live, size: 40, outline: true),
        ]),
      );

  /// ⋯ on the running workout: Pause / Resume timer, Finish, Restart, Discard.
  Widget _more(LiveWorkout live, {required double size, bool outline = false}) => Builder(
        builder: (bc) => Semantics(
          button: true,
          label: 'Workout options',
          child: Hover(
            onTap: () => _liveMenu(bc, live),
            builder: (_, h, _) => Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: h ? AppColors.sub : AppColors.white,
                borderRadius: BorderRadius.circular(10),
                border: outline ? Border.all(color: AppColors.line) : null,
              ),
              child: AppIcon(AppIcons.dots, size: 18, fill: true, color: AppColors.text2),
            ),
          ),
        ),
      );

  void _liveMenu(BuildContext anchor, LiveWorkout live) {
    final paused = live.pausedAt != null;
    final entries = [
      MenuEntry(paused ? 'Resume timer' : 'Pause timer', icon: paused ? AppIcons.play : AppIcons.pause, onTap: () => _pause(live, !paused)),
      MenuEntry('Finish workout', icon: AppIcons.check, onTap: () => openWorkout(context, '?then=finish')),
      MenuEntry('Restart workout', icon: AppIcons.restart, onTap: () => openWorkout(context, '?then=restart')),
      const MenuEntry('', separator: true),
      MenuEntry('Discard workout', icon: AppIcons.trash, danger: true, onTap: () => _askDiscard(live)),
    ];
    if (context.isPhone) {
      showActionSheet(context, entries, title: live.name);
    } else {
      showAppMenu(anchor, entries, width: 210);
    }
  }

  Future<void> _pause(LiveWorkout live, bool pause) async {
    await WorkoutController.setPaused(live.id, pause: pause);
    await WorkoutController.drain();
    await c.load();
    final now = c.data?.live;
    if (mounted) showToast(context, pause ? 'Timer paused' : 'Timer running', sub: '${live.name} · ${clockText((now ?? live).elapsed)}', kind: ToastKind.info);
  }

  void _askDiscard(LiveWorkout live) => showAppSheet(
        context,
        title: 'Discard workout?',
        sub: '${live.name} · ${clockText(live.elapsed)} so far',
        webWidth: 440,
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: [
          Text(
            live.setsDone == 0
                ? 'Nothing is saved and the timer stops.'
                : 'Your ${live.setsDone} ticked ${live.setsDone == 1 ? 'set is' : 'sets are'} removed. Nothing is saved and the timer stops.',
            style: AppText.s(14, W.w4, color: AppColors.text2, h: 1.5),
          ),
          Row(spacing: 8, children: [
            Expanded(child: CaButton('Keep it', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop())),
            Expanded(
              child: Hover(
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await WorkoutController.discardLive(live.id);
                  await c.load();
                  if (mounted) showToast(context, 'Workout discarded', sub: 'Nothing was saved', kind: ToastKind.del);
                },
                builder: (bc, h, _) {
                  final web = CaWeb.of(bc);
                  return Container(
                    height: web ? 40 : 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: h ? AppColors.badText : AppColors.red, borderRadius: BorderRadius.circular(web ? 10 : 12)),
                    child: CutText('Discard workout', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(web ? 14 : 14.5, W.w7, color: AppColors.onAccent)),
                  );
                },
              ),
            ),
          ]),
        ]),
      );
}
