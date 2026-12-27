import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../app/units.dart';
import '../../../app/shell/back_nav.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tooltip.dart';
import '../home/home_parts.dart';
import 'train_model.dart';
import 'exercise_details.dart' show showExerciseDetails, showExerciseGuide;
import 'exercise_picker.dart';
import 'logger_menus.dart';
import 'train_parts.dart';
import 'workout_model.dart';

/// Workout logger, Strong-style (tracker F, Probid 2026-11-16, built new from his screenshots): every exercise on
/// one page with SET · PREVIOUS · KG · REPS · ✓ rows, number boxes with placeholders, a phone keypad, set types
/// (W / D / F), focus metric, ⌄ to the mini bar, Cancel workout at the end and the Congratulations page.
/// [start] = program day to start (the Start sheet shows first), [reopen] = finished workout to log more sets on.
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key, this.start, this.reopen, this.review, this.then, this.forDate, this.part});
  final int? start;

  /// Probid 23 Dec: a finished workout whose left exercises are logged now, as their own log (`?part=<id>`).
  final String? part;

  /// D-113: start the planned workout of this earlier day of the week today (a catch-up, `?for=yyyy-mm-dd`).
  final DateTime? forDate;
  final String? reopen;

  /// A finished workout whose effort / note for the coach is not sent yet: opens its Congratulations page
  /// (Train → Rate it for the coach, Probid 17 Nov).
  final String? review;

  /// Opened from the Train banner ⋯: `finish` or `restart` opens that question at once.
  final String? then;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

/// Phone: the logger lives in one panel of the app shell (Strong, Probid 17 Nov). Down, its top bar sits on the tab
/// bar; the finger drags it up to full screen and back down. The shell (WorkoutPanelHost) fills in these hooks.
abstract final class WorkoutPanel {
  /// An open asked for before the shell was there (app start from the notification, a /train/workout link).
  static String? pending;
  static void Function(String query)? show;
  static VoidCallback? collapse;
  static VoidCallback? close;
  static void Function(double dy)? dragBy;
  static void Function(double velocity)? dragEnd;
  static bool Function()? isOpen;
  static bool get here => show != null;

  /// How high toasts sit while the panel is open (just above Cancel workout, or above the keypad). The shell uses it
  /// only while the panel is up; its own value (above the tabs / mini bar) kept winning before (Probid 18 Nov).
  static final lift = ValueNotifier<double?>(null);
}

/// Opens the logger: the panel on a phone, the logger page in the panel on wider screens.
void openWorkout(BuildContext context, [String query = '']) {
  if (context.isPhone && WorkoutPanel.here) {
    WorkoutPanel.show!(query);
  } else {
    context.go('/train/workout$query');
  }
}

/// The box being typed in with the phone keypad: (exercise, set, column).
typedef _Cell = (int, int, int);

class _WorkoutScreenState extends State<WorkoutScreen> {
  final train = TrainController();
  WorkoutController? w;
  String? _err;

  /// Start sheet (before the workout exists, so its clock has not started).
  TrainData? _preview;
  bool _starting = false;

  /// Phone keypad: the active box and what was typed since it opened (the first key replaces the value).
  _Cell? act;

  /// The set whose rest editor is open under its rest line (Probid 5 Dec: inline, no sheet) and its value.
  String? _restKey;

  /// Reorder by drag (Probid 5 Dec, no sheet): the groups while the exercises are being moved, and the exercise whose
  /// sets are being moved.
  List<({String name, List<String> ids})>? _order;

  /// Long-press an exercise name (Strong, Probid 5 Dec): the logger folds to the exercise names, the pressed one
  /// follows the finger up / down inside its group, and letting go keeps the order. [_pressIds] = the names in
  /// order, [_pressRange] = where the pressed one may go, [_pressDy] = finger minus row centre at the start.
  String? _pressId;
  List<String> _pressIds = const [];
  (int, int) _pressRange = (0, 0);
  double? _pressDy;
  final _pressKey = GlobalKey();
  static const _pressRowH = 56.0;
  bool _restKeyRunning = false;
  int _restV = 0;

  /// The set whose tick shakes (empty box), and a counter so each refused tap shakes again.
  (String, int)? _shake;

  /// The row whose Previous shakes (nothing to fill: no previous set, already used, or the set is ticked).
  (String, int)? _prevShake;

  /// A short sideways shake for a refused tap, played again each time [n] goes up.
  Widget _shaking(Widget child, String tag, int n) => TweenAnimationBuilder<double>(
        key: ValueKey('$tag:$n'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (_, v, child) => Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 6 * (1 - v), 0), child: child),
        child: child,
      );

  /// A tap with a visible splash (Probid 17 Nov: set number and Previous).
  Widget _splash({required VoidCallback onTap, required Widget child}) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          splashColor: AppColors.line2,
          highlightColor: AppColors.logField,
          hoverColor: AppColors.logFieldHover,
          child: child,
        ),
      );

  void _tryTick(WorkoutController c, int i, int k) {
    if (c.canTick(i, k)) return c.tick(i, k);
    WorkoutFeel.refused();
    setState(() => _shake = (c.sets[i][k].key, (_shake?.$2 ?? 0) + 1));
  }
  String _buf = '';
  bool _fresh = true;
  DateTime? _lastTap;

  RawDialogRoute? _restRoute;
  double? _lifted;
  bool _idleUp = false;
  final _note = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final have = WorkoutController.current;
    // the running workout, or the one just finished whose Congratulations page is still open (not sent yet)
    if (have != null && have.ready && (!have.finished || (!have.sent && (widget.review == null || widget.review == have.id))) && widget.reopen == null) {
      _attach(have);
      return;
    }
    if (widget.part != null) {
      train.part = widget.part; // only the exercises left in that workout
      await train.loadNow();
    } else if (widget.reopen != null) {
      train.workout = widget.reopen; // that workout's own exercises, whatever day it was for
      await train.loadNow();
    } else if (widget.forDate != null) {
      train
        ..day = widget.forDate // that day's plan, not today's
        ..own = true; // its own workout, even when another day's was done on it (Probid 23 Dec)
      await train.loadNow();
    } else {
      await train.start();
    }
    var d = train.data;
    // a running catch-up or the rest of a workout: the logger shows its own exercises, not today's plan
    final lv = d?.live;
    if (lv != null && (lv.forDate != null || lv.partOf != null) && train.workout != lv.id) {
      train
        ..day = null
        ..part = null
        ..own = false
        ..workout = lv.id;
      await train.loadNow();
      d = train.data;
    }
    if (!mounted) return;
    if (d == null) {
      final e = train.error;
      setState(() => _err = e == null ? 'Could not load your plan.' : (e.offline ? 'You are offline. Connect to open your workout.' : e.message));
      return;
    }
    if ((widget.start != null || widget.part != null) && widget.reopen == null && d.live == null && WorkoutController.current == null) {
      setState(() => _preview = d);
      return;
    }
    await _open(d);
  }

  void _attach(WorkoutController c) {
    c.toast = _toast;
    c.addListener(_onW);
    setState(() => w = c);
    _then(c);
  }

  Future<void> _open(TrainData d) async {
    final c = WorkoutController(d)..toast = _toast;
    c.addListener(_onW);
    setState(() => w = c);
    await c.open(start: widget.start, reopen: widget.reopen, review: widget.review, forDate: widget.forDate, part: widget.part);
    if (!mounted) return;
    setState(() {});
    _then(c);
  }

  void _then(WorkoutController c) {
    if (!c.ready || c.finished) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.then == 'finish') _askFinish(c);
      if (widget.then == 'restart') _askRestart(c);
    });
  }

  /// Where the last lift went (the panel or the page), kept for dispose(), where context may not be used.
  bool _liftPanel = false;

  void _lift(double? v) {
    if (_lifted == v) return;
    _lifted = v;
    _liftPanel = _inPanel;
    Timer.run(() {
      if (!mounted) return;
      if (_inPanel) {
        WorkoutPanel.lift.value = v;
      } else {
        ToastHost.bottomOffset.value = v ?? (context.isPhone ? 75 : 20);
      }
    });
  }

  @override
  void dispose() {
    if (_lifted != null) {
      final panel = _liftPanel; // no context in dispose (debug: null check in MediaQuery, Probid 18 Nov)
      Timer.run(() => panel ? WorkoutPanel.lift.value = null : ToastHost.bottomOffset.value = 75);
    }
    final c = w;
    if (c != null) {
      c.removeListener(_onW);
      c.detach(); // the workout goes on: mini bar, notification (F33)
    }
    train.dispose();
    _note.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String title, {String? sub, ToastKind kind = ToastKind.info, VoidCallback? undo}) {
    if (!mounted) return;
    showToast(context, title, sub: sub, kind: kind, action: undo == null ? null : 'Undo', onAction: undo);
  }

  /// Opens and closes the rest dialog and the "Still working out?" sheet as the workout changes.
  void _onW() {
    final c = w;
    if (c == null || !mounted || !c.ready) return;
    final a = act;
    if (a != null && (a.$1 >= c.sets.length || a.$2 >= c.sets[a.$1].length || c.sets[a.$1][a.$2].done)) {
      setState(() => act = null);
    }
    final restUp = _restRoute != null;
    if (c.restOpen && c.rest > 0 && !restUp && !c.finished) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openRest());
    } else if (restUp && (!c.restOpen || c.rest == 0)) {
      final r = _restRoute!;
      _restRoute = null;
      if (r.isActive) r.navigator?.removeRoute(r);
    }
    // notification → Finish workout / Open (Probid 17 Nov)
    if (c.askFinish) {
      c.askFinish = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !c.finished) _askFinish(c);
      });
    }
    final si = c.showEx;
    if (si != null) {
      c.showEx = null;
      final k = si < c.sets.length ? c.sets[si].indexWhere((s) => !s.done) : -1;
      if (k >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _rowKeys[c.sets[si][k].key]?.currentContext;
          if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .35, duration: const Duration(milliseconds: 260));
        });
      }
    }
    if (!c.finished && !c.paused && c.elapsed - c.lastActive >= 3 * 3600) {
      // no answer for 3 hours: saved at the last set
      final at = c.lastTickAt;
      _finish(c, at: at ?? c.elapsed);
    } else if (c.idle && !_idleUp) {
      _idleUp = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _askIdle());
    }
  }

  /// ⌄, back or a swipe down: the logger goes down to the mini bar; the workout keeps running (F33).
  bool get _inPanel => context.isPhone && WorkoutPanel.here;

  void _collapse() {
    if (_inPanel) {
      WorkoutPanel.collapse!();
      return;
    }
    final to = WorkoutController.backTo;
    context.go(to.startsWith('/train/workout') ? '/train' : to);
  }

  /// Leaves the logger for another page (finished, discarded, could not open): the phone panel closes first.
  void _leave(String to) {
    if (_inPanel) WorkoutPanel.close!();
    context.go(to);
  }

  // ─────────────────────────────── Page

  @override
  Widget build(BuildContext context) => BackIntercept(
        onBack: () {
          // the panel is down: back is for the page under it
          if (_inPanel && !WorkoutPanel.isOpen!()) return false;
          if (act != null) {
            setState(() => act = null);
            return true;
          }
          final c = w;
          if (c != null && c.restOpen) {
            c.restShow(false);
            return true;
          }
          if (c != null && c.ready && (!c.finished || _inPanel)) {
            _collapse();
            return true;
          }
          return false;
        },
        child: Builder(builder: _page),
      );

  Widget _page(BuildContext context) {
    final p = _preview;
    if (p != null) return _startSheet(p);
    final c = w;
    if (_err != null || (c != null && c.failed != null)) return _problem(_err ?? c!.failed!);
    if (c == null || !c.ready) {
      // Start on a phone: Train stays seen while the day loads, then its sheet comes up (no spinner over Train)
      if (c == null && widget.start != null && _inPanel) return const SizedBox.expand();
      return Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.accent)));
    }
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final phone = context.isPhone;
        _lift(phone && !c.finished ? (act != null ? 300 : _cancelH + 10) : null);
        if (c.finished) return _doneView(c, phone);
        return _logger(c, phone);
      },
    );
  }

  Widget _problem(String msg) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
            Text('Could not open the workout', style: AppText.s(15, W.w7)),
            Text(msg, textAlign: TextAlign.center, style: AppText.s(13, W.w4, color: AppColors.muted)),
            CaButton('Back to Train', kind: CaBtnKind.out, expand: false, onPressed: () => _leave('/train')),
          ]),
        ),
      );

  // ─────────────────────────────── Start sheet

  /// Before the clock starts: the day, when it was last done and its exercises; Start workout starts it (F34).
  Widget _startSheet(TrainData d) {
    final web = !context.isPhone;
    final last = d.lastPerformed;
    final card = Container(
      width: web ? 460 : double.infinity,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: web ? BorderRadius.circular(18) : const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: AppShadows.dialogBig,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Row(spacing: 10, children: [
          CaIconBtn(AppIcons.close, tooltip: 'Close', onTap: () => _inPanel ? WorkoutPanel.close!() : context.go(WorkoutController.backTo.startsWith('/train/workout') ? '/train' : WorkoutController.backTo)),
          Expanded(child: CutText(d.dayName.isEmpty ? 'Workout' : d.dayName, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(16, W.w8))),
          const SizedBox(width: 36),
        ]),
        Text(last == null ? 'First time doing this workout' : 'Last performed: ${DateFormat('d MMMM y').format(last)}',
            style: AppText.s(13, W.w5, color: AppColors.muted)),
        if (widget.part != null)
          ChNote(
            icon: AppIcons.calendarAlt,
            bg: AppColors.accentSoft,
            fg: AppColors.sessText,
            child: Text('The remaining exercises of this workout. They are logged on today, ${DateFormat('EEE d MMM').format(DateTime.now())}, as their own log.',
                style: AppText.s(13, W.w6, color: AppColors.sessText)),
          )
        else if (widget.forDate != null)
          ChNote(
            icon: AppIcons.calendarAlt,
            bg: AppColors.accentSoft,
            fg: AppColors.sessText,
            child: Text('${DateFormat('EEEE').format(widget.forDate!)}’s workout. It counts for ${DateFormat('EEEE').format(widget.forDate!)} and is logged on today, ${DateFormat('EEE d MMM').format(DateTime.now())}.',
                style: AppText.s(13, W.w6, color: AppColors.sessText)),
          ),
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (xi, x) in d.exercises.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(spacing: 12, children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(10)),
                      // the exercise's place in the workout (Probid 19 Nov: numbers, not the first letter)
                      child: Text('${xi + 1}', style: AppText.s(16, W.w8, color: AppColors.text2, tabular: true)),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                        Text(x.kind == ExKind.cardio ? x.name : '${x.sets} × ${x.name}', style: AppText.s(14, W.w7)),
                        Text(x.muscleLabel, style: AppText.s(12.5, W.w4, color: AppColors.muted)),
                      ]),
                    ),
                    CaIconBtn(AppIcons.help, tooltip: 'How to do it', onTap: () => showExerciseGuide(context, exerciseId: x.exId, name: x.name)),
                  ]),
                ),
            ]),
          ),
        ),
        CaButton('Start workout', icon: AppIcons.play, loading: _starting, onPressed: _starting
            ? null
            : () async {
                setState(() => _starting = true);
                final data = _preview!;
                setState(() => _preview = null);
                await _open(data);
                if (mounted) setState(() => _starting = false);
              }),
      ]),
    );
    // the page behind stays (Train, dimmed); the sheet slides up and the dim fades in like any other sheet
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => ColoredBox(
        color: AppColors.scrimSheet.withValues(alpha: AppColors.scrimSheet.a * v),
        child: web
            ? Center(child: Opacity(opacity: v, child: Padding(padding: const EdgeInsets.all(24), child: child)))
            : Align(alignment: Alignment.bottomCenter, child: FractionalTranslation(translation: Offset(0, 1 - v), child: child)),
      ),
      child: card,
    );
  }

  // ─────────────────────────────── Logger

  Widget _logger(WorkoutController c, bool phone) {
    final keypad = phone && act != null;
    final list = _pressId != null ? _pressView(c, phone) : _order != null ? _reorderView(c, phone) : CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(top: 10),
          sliver: SliverList.list(children: [
        Padding(padding: EdgeInsets.symmetric(horizontal: phone ? 14 : 28), child: _title(c)),
        // a line between exercises (Probid 30 Nov); a circuit's exercises are one card, round by round (tracker P)
        for (final (n, i) in [
          for (var i = 0; i < c.ex.length; i++)
            if (!c.ex[i].inCircuit || c.isSkipped(i) || c.members(i).first == i) i,
        ].indexed) ...[
          if (n > 0) Padding(padding: EdgeInsets.only(top: 18), child: Divider(height: 1, thickness: 1, color: AppColors.line)),
          // no "STRENGTH · 1 exercise  ⠿ Reorder" line over a group any more (Probid 26 Dec): long-press an exercise
          // name to move it, or ⋯ > Reorder exercises
          if (c.ex[i].inCircuit && !c.isSkipped(i)) _circuit(c, i, web: !phone) else _exercise(c, i, web: !phone),
        ],
          ]),
        ),
        // ADD EXERCISES at the bottom of the page, with room above it and no line under the last exercise
        // (Probid 5 Dec); on a long workout it comes after the last exercise
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            const SizedBox(height: 40),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: phone ? 14 : 28),
              child: addExercisesBtn(() => _addExercises(c)),
            ),
            SizedBox(height: keypad ? 300 : 24),
          ]),
        ),
      ],
    );
    final body = phone
        ? list
        : Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: list));
    final page = CaWeb(
      web: !phone,
      child: ColoredBox(color: AppColors.white, child: Stack(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _top(c, phone),
          Expanded(
            child: Listener(
              // the long-press reorder keeps following the same finger after the list has folded
              onPointerMove: (e) => _pressMove(e.position.dy),
              onPointerUp: (_) => _pressEnd(c),
              onPointerCancel: (_) => _pressEnd(c),
              child: GestureDetector(onTap: act == null ? null : () => setState(() => act = null), behavior: HitTestBehavior.translucent, child: body),
            ),
          ),
          _cancelLink(c, phone),
        ]),
        if (keypad) Positioned(left: 0, right: 0, bottom: 0, child: _keypad(c)),
      ])),
    );
    return page;
  }

  /// ⌄ · rest timer · clock · FINISH. A swipe down on it collapses too.
  Widget _top(WorkoutController c, bool phone) {
    final resting = c.rest > 0;
    final p = c.restMax == 0 ? 0.0 : (c.rest / c.restMax).clamp(0.0, 1.0);
    return GestureDetector(
      // phone: the panel follows the finger (Strong); wider screens: a quick swipe down minimises
      onVerticalDragUpdate: _inPanel ? (d) => WorkoutPanel.dragBy!(d.delta.dy) : null,
      onVerticalDragCancel: _inPanel ? () => WorkoutPanel.dragEnd!(0) : null,
      onVerticalDragEnd: (d) {
        if (_inPanel) {
          WorkoutPanel.dragEnd!(d.primaryVelocity ?? 0);
        } else if ((d.primaryVelocity ?? 0) > 250) {
          _collapse();
        }
      },
      child: Container(
        padding: EdgeInsets.fromLTRB(phone ? 8 : 20, phone ? 6 : 14, phone ? 8 : 20, 8),
        decoration: BoxDecoration(color: AppColors.white, boxShadow: AppShadows.barDown),
        child: Row(spacing: 8, children: [
          // plain arrow like Strong, no box (Probid 17 Nov)
          AppTooltip(
            message: 'Minimise (the workout keeps running)',
            child: Semantics(
              button: true,
              label: 'Minimise (the workout keeps running)',
              child: Hover(
                onTap: _collapse,
                builder: (_, h, _) => Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: h ? AppColors.hover : null, shape: BoxShape.circle),
                  child: AppIcon(AppIcons.chevronDown, size: 24, color: AppColors.text, stroke: 2.2),
                ),
              ),
            ),
          ),
          AppTooltip(
            message: resting ? 'Rest timer' : 'Start a rest timer',
            child: Semantics(
              button: true,
              label: resting ? 'Rest ${clockText(c.rest)}' : 'Rest timer',
              child: Hover(
                onTap: () => resting ? c.restShow(true) : _restIdle(c),
                // resting: only the rest time next to the clock, a thin progress line under it (Probid 17 Nov)
                builder: (_, h, _) => resting
                    ? Container(
                        height: 38,
                        constraints: const BoxConstraints(minWidth: 56),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(color: h ? AppColors.accentSoft : null, borderRadius: BorderRadius.circular(10)),
                        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, spacing: 3, children: [
                          Text(clockText(c.rest), style: AppText.s(15, W.w7, color: AppColors.accentText, tabular: true, h: 1)),
                          SizedBox(
                            width: 40,
                            height: 3,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: Stack(children: [
                                Container(color: AppColors.accentSoft),
                                FractionallySizedBox(widthFactor: p, child: Container(color: AppColors.accent)),
                              ]),
                            ),
                          ),
                        ]),
                      )
                    : Container(
                        height: 38,
                        width: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: h ? AppColors.logFieldHover : AppColors.logField, borderRadius: BorderRadius.circular(10)),
                        child: AppIcon(AppIcons.clockAlt, size: 20, color: AppColors.text),
                      ),
              ),
            ),
          ),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(clockText(c.elapsed), textAlign: TextAlign.center, style: AppText.s(15, W.w5, color: c.paused ? AppColors.amberText : AppColors.text2, tabular: true)),
              // the circuit round going on, with its time (tracker P5)
              if (c.roundNow case final r?)
                CutText('Round ${r.round} · ${clockText(r.secs)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.s(11.5, W.w7, color: AppColors.ciText, tabular: true)),
            ]),
          ),
          Semantics(
            button: true,
            label: 'Finish workout',
            child: Hover(
              onTap: () => _askFinish(c),
              builder: (_, h, _) => Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: h ? AppColors.accentSoft : null, borderRadius: BorderRadius.circular(10)),
                child: Text('FINISH', style: AppText.s(15, W.w6, color: AppColors.accentText, ls: .8)),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _title(WorkoutController c) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
          Row(spacing: 8, children: [
            Flexible(child: CutText(c.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(20, W.w7))),
            Builder(builder: (bc) => _dotsBtn(() => _workoutMenu(bc, c), 'Workout options')),
          ]),
          // no clock under the name (it is in the bar), only the state when it matters (Probid 17 Nov)
          if (c.reopened || c.paused)
            Text(
              [if (c.reopened) 'Adding sets', if (c.paused) 'Paused'].join(' · '),
              style: AppText.s(13, W.w5, color: c.paused ? AppColors.amberText : AppColors.muted),
            ),
        ]),
      );

  /// Reorder (Probid 2 Dec; 5 Dec: no sheet). "Reorder" turns the logger into a short list of the groups and their
  /// exercises; drag ≡ (or long-press a row on a phone) to move a group, or an exercise inside its group (a circuit's
  /// exercises change the round order). Done keeps it for this workout and history.
  void _reorder(WorkoutController c) => setState(() {
        act = null;
        _restKey = null;
        _order = [
          for (final b in c.blocks) (name: b.name, ids: [for (final i in b.idx) c.ex[i].exId]),
        ];
      });

  Widget _dragHandle(int index, String label) => ReorderableDragStartListener(
        index: index,
        child: Semantics(
          label: label,
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              child: AppIcon(AppIcons.drag, size: 18, color: AppColors.text2),
            ),
          ),
        ),
      );

  Widget _dragProxy(Widget child, int index, Animation<double> a) => AnimatedBuilder(
        animation: a,
        builder: (_, ch) => Material(
          color: AppColors.white,
          elevation: 0,
          borderRadius: BorderRadius.circular(10),
          child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), boxShadow: AppShadows.dialogBig), child: ch),
        ),
        child: child,
      );

  Widget _reorderView(WorkoutController c, bool phone) {
    final groups = _order!;
    final names = {for (final x in c.ex) x.exId: x.name};
    final hp = phone ? 14.0 : 28.0;
    Widget group(int g, ({String name, List<String> ids}) b) => Column(
          key: ValueKey('g:${b.name}:${b.ids.first}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: AppColors.white,
              padding: EdgeInsets.only(left: hp, right: hp - 8, top: 10),
              child: Row(children: [
                Expanded(
                  child: Text('${b.name.toUpperCase()}  ·  ${b.ids.length}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w8, color: AppColors.accentText, ls: .6)),
                ),
                if (groups.length > 1) _dragHandle(g, 'Drag to move the ${b.name} group'),
              ]),
            ),
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: b.ids.length,
              proxyDecorator: _dragProxy,
              onReorderItem: (from, to) => setState(() => b.ids.insert(to, b.ids.removeAt(from))),
              itemBuilder: (_, k) {
                final id = b.ids[k];
                final row = Container(
                  color: AppColors.white,
                  padding: EdgeInsets.only(left: hp, right: hp - 8),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
                    child: Row(spacing: 10, children: [
                      SizedBox(width: 18, child: Text('${k + 1}', style: AppText.s(12.5, W.w7, color: AppColors.muted, tabular: true))),
                      Expanded(child: Text(names[id] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(14.5, W.w6))),
                      if (b.ids.length > 1) _dragHandle(k, 'Drag to move ${names[id]}'),
                    ]),
                  ),
                );
                return KeyedSubtree(
                  key: ValueKey('x:$id'),
                  child: b.ids.length > 1 ? ReorderableDelayedDragStartListener(index: k, child: row) : row,
                );
              },
            ),
          ],
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(hp, 14, hp, 6),
        child: Row(spacing: 8, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text('Reorder exercises', style: AppText.s(17, W.w8)),
              Text('Drag ≡ to move · for today', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
            ]),
          ),
          CaButton('Cancel', kind: CaBtnKind.out, small: true, expand: false, onPressed: () => setState(() => _order = null)),
          CaButton('Done', small: true, expand: false, icon: AppIcons.check, onPressed: () {
            final ids = [for (final b in groups) ...b.ids];
            setState(() => _order = null);
            c.reorderTo(ids);
            _toast('Order saved', sub: 'Your coach sees the order you did them in', kind: ToastKind.ok);
          }),
        ]),
      ),
      Expanded(
        child: ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: groups.length,
          proxyDecorator: _dragProxy,
          onReorderItem: (from, to) => setState(() => groups.insert(to, groups.removeAt(from))),
          itemBuilder: (_, g) => group(g, groups[g]),
        ),
      ),
    ]);
  }

  void _pressStart(WorkoutController c, int i) {
    if (c.ex.length < 2) return;
    final b = c.blocks.firstWhere((b) => b.idx.contains(i));
    HapticFeedback.mediumImpact();
    setState(() {
      act = null;
      _restKey = null;
      _pressIds = [for (final x in c.ex) x.exId];
      _pressRange = (b.idx.first, b.idx.last);
      _pressId = c.ex[i].exId;
      _pressDy = null;
    });
  }

  void _pressMove(double y) {
    final id = _pressId;
    final box = _pressKey.currentContext?.findRenderObject() as RenderBox?;
    if (id == null || box == null || !box.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final at = _pressIds.indexOf(id);
    _pressDy ??= y - (top + at * _pressRowH + _pressRowH / 2);
    final to = ((y - _pressDy! - top - _pressRowH / 2) / _pressRowH).round().clamp(_pressRange.$1, _pressRange.$2);
    if (to == at) return;
    HapticFeedback.selectionClick();
    final ids = [..._pressIds];
    ids.insert(to, ids.removeAt(at));
    setState(() => _pressIds = ids);
  }

  void _pressEnd(WorkoutController c) {
    if (_pressId == null) return;
    final ids = _pressIds;
    final moved = ids.indexed.any((e) => c.ex[e.$1].exId != e.$2);
    setState(() => _pressId = null);
    if (moved) {
      c.reorderTo(ids);
      _toast('Order saved', sub: 'Your coach sees the order you did them in', kind: ToastKind.ok);
    }
  }

  /// The folded logger while an exercise is long-pressed: only the names, the pressed one lifted (Strong).
  Widget _pressView(WorkoutController c, bool phone) {
    final names = {for (final x in c.ex) x.exId: x.name};
    final hp = phone ? 14.0 : 28.0;
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 90, bottom: 24),
      child: Column(key: _pressKey, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final id in _pressIds)
          AnimatedContainer(
            key: ValueKey('p:$id'),
            duration: const Duration(milliseconds: 120),
            height: _pressRowH,
            padding: EdgeInsets.symmetric(horizontal: hp),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: id == _pressId ? AppColors.accentSoft : AppColors.white,
              boxShadow: id == _pressId ? AppShadows.dialogBig : null,
            ),
            child: Row(children: [
              Expanded(child: Text(names[id] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(17, W.w7, color: AppColors.accentText))),
              AppIcon(AppIcons.dots, size: 18, color: AppColors.accentText),
            ]),
          ),
      ]),
    );
  }

  Widget _dotsBtn(VoidCallback onTap, String label) => Semantics(
        button: true,
        label: label,
        child: Hover(
          onTap: onTap,
          builder: (_, h, _) => Container(
            width: 36,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: h ? AppColors.accentSoft : AppColors.hover, borderRadius: BorderRadius.circular(8)),
            child: AppIcon(AppIcons.dots, size: 18, color: AppColors.accent),
          ),
        ),
      );

  static const double _cancelH = 56;

  /// "Cancel workout" pinned at the bottom of the logger (Probid 2026-11-16: bottom of the screen, not in the page).
  /// Red text on a plain bar, asks first. After "Log more sets" it discards only the added sets.
  Widget _cancelLink(WorkoutController c, bool phone) => Container(
        padding: EdgeInsets.only(bottom: phone ? MediaQuery.paddingOf(context).bottom : 0),
        decoration: BoxDecoration(color: AppColors.white, border: Border(top: BorderSide(color: AppColors.line))),
        child: SizedBox(
          height: _cancelH,
          child: Center(
            child: Semantics(
              button: true,
              label: c.reopened ? 'Discard the added sets' : 'Cancel workout',
              child: Hover(
                onTap: () => _askCancel(c),
                builder: (_, h, _) => Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: h ? AppColors.badBg : null, borderRadius: BorderRadius.circular(10)),
                  child: Text(c.reopened ? 'DISCARD ADDED SETS' : 'CANCEL WORKOUT', style: AppText.s(14, W.w8, color: AppColors.badText, ls: 1)),
                ),
              ),
            ),
          ),
        ),
      );

  // ─────────────────────────────── One exercise

  Future<void> _addExercises(WorkoutController c) async {
    setState(() => act = null);
    final picked = await pickExercises(context, added: {for (final x in c.ex) x.exId});
    if (picked != null && picked.isNotEmpty) c.addExercises(picked);
  }

  Future<void> _skip(WorkoutController c, int i) async {
    final x = c.ex[i];
    final r = await askSkip(context, x.name, exclude: {for (final e in c.ex) e.exId}, alternatives: x.alternatives);
    if (r != null) c.skip(i, r.reason, r.replace);
  }

  /// An exercise the client added can go again (asks first when sets are ticked).
  Future<void> _removeAdded(WorkoutController c, int i) async {
    final x = c.ex[i];
    final done = c.sets[i].where((s) => s.done).length;
    final ok = await confirmAction(context,
        title: 'Remove ${x.name}?',
        body: done > 0 ? '$done ticked ${done == 1 ? 'set goes' : 'sets go'} with it.' : 'You added it today; it leaves this workout.',
        confirm: 'Remove',
        danger: true,
        icon: AppIcons.trash,
        center: true);
    if (ok && mounted) c.removeAdded(i);
  }

  /// UNDO on a skip. Replaced: keep the exercise done instead, or remove it too.
  Future<void> _undoSkip(WorkoutController c, int i) async {
    final r = c.replacementOf(i);
    if (r < 0) {
      final ok = await confirmAction(context, title: 'Undo skip?', body: '${c.ex[i].name} comes back with its sets.', confirm: 'Undo skip', icon: AppIcons.restart, center: true);
      if (ok && mounted) c.unskip(i);
      return;
    }
    final other = c.ex[r].name;
    final pick = await showAppSheet<String>(
      context,
      title: 'Undo skip of ${c.ex[i].name}?',
      sub: 'You did $other instead. Keep it or remove it?',
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          CaButton('Undo skip, keep $other', onPressed: () => Navigator.of(ctx).pop('keep')),
          CaButton('Undo skip, remove $other', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop('drop')),
        ]),
      ),
    );
    if (pick != null && mounted) c.unskip(i, dropReplacement: pick == 'drop');
  }

  Widget _exercise(WorkoutController c, int i, {required bool web}) {
    final x = c.ex[i];
    if (c.isSkipped(i)) return _skippedEx(c, i, web: web);
    final cols = c.cols(x);
    final f = c.focus[i];
    final sub = [
      if (x.kind == ExKind.cardio && x.bpmText.isNotEmpty) 'Target ${x.bpmText}',
      if (x.kind != ExKind.cardio) x.target,
      if (x.kind == ExKind.cardio && x.reps.isNotEmpty) x.reps,
    ].join(' · ');
    final pad = EdgeInsets.symmetric(horizontal: web ? 28 : 14);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: pad, child: Row(spacing: 8, children: [
          Expanded(
            child: Semantics(
              button: true,
              label: '${x.name}: history and records, long-press to move',
              child: GestureDetector(
                onLongPressStart: (_) => _pressStart(c, i),
                child: Hover(
                // the name opens Exercise details like Strong; "How to do it" is in ⋯ and on Overview (Probid 26 Nov)
                onTap: () => showExerciseDetails(context, exerciseId: x.exId, name: x.name),
                builder: (_, h, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(x.name, style: AppText.s(17, W.w7, color: AppColors.accentText).copyWith(decoration: h ? TextDecoration.underline : null)),
                    if (x.isAdded) addedChip(),
                  ]),
                  if (sub.isNotEmpty && !x.isAdded) Text(sub, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                ]),
              ),
              ),
            ),
          ),
          if (x.kind == ExKind.weight)
            Builder(
              builder: (bc) => Semantics(
                button: true,
                label: 'Focus metric ${f.label}',
                child: Hover(
                  onTap: () => _focusMenu(bc, c, i),
                  builder: (_, h, _) => Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: h ? AppColors.accentRing : AppColors.accentSoft, borderRadius: BorderRadius.circular(8)),
                    child: Text(c.focusText(i, f), style: AppText.s(14, W.w6, color: AppColors.accentText, tabular: true)),
                  ),
                ),
              ),
            ),
          Builder(builder: (bc) => _dotsBtn(() => _exMenu(bc, c, i), '${x.name} options')),
        ])),
        const SizedBox(height: 10),
        Padding(padding: pad, child: _gridRow(c, x, cells: [
          _th('SET'),
          _th('PREVIOUS'),
          for (final h in cols) _th(h),
          if (x.kind == ExKind.time) const SizedBox(),
          Center(child: AppIcon(AppIcons.check, size: 16, color: AppColors.text2, stroke: 2.4)),
        ])),
        const SizedBox(height: 4),
        for (var k = 0; k < c.sets[i].length; k++)
          KeyedSubtree(
            key: ValueKey(c.sets[i][k].key),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _row(c, i, k, web: web),
              if (_restRow(c, i, k) case final r?)
                // a done set's rest line sits inside its green row, edge to edge (Strong); a running rest is its own
                // blue bar on white under the row (Strong, Probid 17 Nov)
                Container(
                  color: c.sets[i][k].done && !(c.rest > 0 && c.restAt == (i, k)) ? AppColors.logDoneRow : AppColors.white,
                  padding: pad,
                  child: r,
                ),
            ]),
          ),
        const SizedBox(height: 4),
        Center(
          child: Semantics(
            button: true,
            label: 'Add set to ${x.name}',
            child: Hover(
              onTap: () {
                setState(() => act = null);
                c.addSet(i);
              },
              builder: (_, h, _) => Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: h ? AppColors.accentSoft : null, borderRadius: BorderRadius.circular(10)),
                child: Text('ADD SET', style: AppText.s(14, W.w6, color: AppColors.accentText, ls: 1)),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// A circuit (tracker P, Probid 1 Dec): one card with its name and rests, then round by round each exercise's set
  /// row (the same row as any set: Previous, boxes, ✓). A round is done on its own when its last exercise is ticked;
  /// the rest timer starts between exercises (if the coach set one) and between rounds. "+ ADD ROUND" adds a set to
  /// every exercise.
  Widget _circuit(WorkoutController c, int i, {required bool web}) {
    final ms = c.members(i);
    final x0 = c.ex[i];
    final pad = EdgeInsets.symmetric(horizontal: web ? 28 : 14);
    final n = c.rounds(i);
    // one header for the circuit when its exercises log the same boxes (KG and +KG count as the same)
    final xh = c.ex[ms.firstWhere((m) => !c.ex[m].bodyweight, orElse: () => i)];
    final same = ms.every((m) => c.ex[m].kind == xh.kind && c.cols(c.ex[m]).length == c.cols(xh).length);
    final line = [
      '${x0.circuit['rounds'] ?? n} ${(x0.circuit['rounds'] ?? n) == 1 ? 'round' : 'rounds'}',
      x0.restExercises > 0 ? '${restText(x0.restExercises)} between exercises' : 'no rest between exercises',
      if (x0.restRounds > 0) '${restText(x0.restRounds)} between rounds',
    ].join(' · ');
    Widget member(int m, int k) {
      final x = c.ex[m];
      final s = c.sets[m][k];
      return KeyedSubtree(
        key: ValueKey(s.key),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: pad.copyWith(top: 8),
            child: Row(spacing: 8, children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.ciTagBg, borderRadius: BorderRadius.circular(6)),
                child: Text('${ms.indexOf(m) + 1}', style: AppText.s(11.5, W.w8, color: AppColors.ciText)),
              ),
              Expanded(
                child: Semantics(
                  button: true,
                  label: '${x.name}: history and records',
                  child: Hover(
                    onTap: () => showExerciseDetails(context, exerciseId: x.exId, name: x.name),
                    builder: (_, h, _) => Text.rich(
                      TextSpan(children: [
                        TextSpan(text: x.name, style: AppText.s(15, W.w7, color: AppColors.accentText).copyWith(decoration: h ? TextDecoration.underline : null)),
                        if (x.target.isNotEmpty) TextSpan(text: '  ${x.target}', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                      ]),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              if (k == 0) Builder(builder: (bc) => _dotsBtn(() => _exMenu(bc, c, m), '${x.name} options')),
            ]),
          ),
          if (!same) ...[
            const SizedBox(height: 4),
            Padding(padding: pad, child: _gridRow(c, x, cells: [
              _th('SET'),
              _th('PREVIOUS'),
              for (final h in c.cols(x)) _th(h),
              if (x.kind == ExKind.time) const SizedBox(),
              const SizedBox(),
            ])),
          ],
          const SizedBox(height: 4),
          _row(c, m, k, web: web),
          if (_restRow(c, m, k) case final r?)
            Container(
              color: s.done && !(c.rest > 0 && c.restAt == (m, k)) ? AppColors.logDoneRow : AppColors.white,
              padding: pad,
              child: r,
            ),
        ]),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: pad,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(color: AppColors.ciHead, borderRadius: BorderRadius.circular(12)),
            child: Row(spacing: 10, children: [
              AppIcon(AppIcons.repeat, size: 18, color: AppColors.ciText),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: 'CIRCUIT  ', style: AppText.s(10.5, W.w8, color: AppColors.ciText, ls: .8)),
                    TextSpan(text: x0.circuitName, style: AppText.s(16, W.w8, color: AppColors.text)),
                  ])),
                  Text(line, style: AppText.s(12.5, W.w5, color: AppColors.text2)),
                ]),
              ),
            ]),
          ),
        ),
        if (same) ...[
          const SizedBox(height: 10),
          Padding(padding: pad, child: _gridRow(c, xh, cells: [
            _th('SET'),
            _th('PREVIOUS'),
            for (final h in c.cols(xh)) _th(h),
            if (xh.kind == ExKind.time) const SizedBox(),
            Center(child: AppIcon(AppIcons.check, size: 16, color: AppColors.text2, stroke: 2.4)),
          ])),
        ],
        for (var k = 0; k < n; k++) ...[
          Padding(
            padding: pad.copyWith(top: 14, bottom: 2),
            child: Row(spacing: 8, children: [
              Text('ROUND ${k + 1}', style: AppText.s(12, W.w8, color: AppColors.text, ls: 1)),
              Expanded(child: Divider(height: 1, thickness: 1, color: AppColors.line)),
              if (c.roundDone(i, k))
                Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                  AppIcon(AppIcons.check, size: 14, color: AppColors.ciText, stroke: 2.6),
                  Text('Done${c.roundSeconds(i, k) == null ? '' : ' · ${clockText(c.roundSeconds(i, k)!)}'}', style: AppText.s(12, W.w7, color: AppColors.ciText, tabular: true)),
                ])
              else
                Text('${ms.where((m) => k < c.sets[m].length && c.sets[m][k].done).length} of ${ms.length} done', style: AppText.s(12, W.w6, color: AppColors.muted)),
            ]),
          ),
          for (final m in ms)
            if (k < c.sets[m].length) member(m, k),
        ],
        const SizedBox(height: 8),
        Center(
          child: Semantics(
            button: true,
            label: 'Add a round to ${x0.circuitName}',
            child: Hover(
              onTap: () {
                setState(() => act = null);
                c.addRound(i);
              },
              builder: (_, h, _) => Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: h ? AppColors.accentSoft : null, borderRadius: BorderRadius.circular(10)),
                child: Text('+ ADD ROUND', style: AppText.s(14, W.w6, color: AppColors.accentText, ls: 1)),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// SET 40 · PREVIOUS flex 5 · value boxes flex 4 each · [hold 40] · ✓ 40.
  Widget _gridRow(WorkoutController c, TrainEx x, {required List<Widget> cells}) {
    final n = c.cols(x).length;
    final out = <Widget>[];
    for (final (k, w) in cells.indexed) {
      if (k == 0) {
        out.add(SizedBox(width: 40, child: w));
      } else if (k == 1) {
        out.add(Expanded(flex: n == 1 ? 6 : 5, child: w));
      } else if (k < 2 + n) {
        out.add(Expanded(flex: 4, child: w));
      } else {
        out.add(SizedBox(width: 40, child: w));
      }
    }
    return Row(spacing: 6, children: out);
  }

  Widget _th(String t) => Text(t, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.clip, style: AppText.s(11, W.w7, color: AppColors.text, ls: 1.2));

  Widget _row(WorkoutController c, int i, int k, {required bool web}) {
    final x = c.ex[i], s = c.sets[i][k];
    final cols = c.cols(x);
    final hold = c.hold;
    final running = hold != null && hold.$1 == i && hold.$2 == k;
    final lbl = c.label(i, k);
    final labelColor = switch (s.kind) {
      SetKind.warmup => AppColors.amberText,
      SetKind.drop => AppColors.purpleText,
      SetKind.failure => AppColors.badText,
      SetKind.normal => AppColors.text,
    };
    final setCell = Builder(
      builder: (bc) => Semantics(
        button: true,
        label: 'Set $lbl options',
        child: _splash(
          onTap: () => _setMenu(bc, c, i, k),
          child: Container(
            height: 30,
            alignment: Alignment.center,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Text(lbl, style: AppText.s(15, W.w6, color: labelColor)),
              if (c.isFilmed(s))
                Positioned(
                  right: -12,
                  top: -10,
                  child: Container(
                    width: 16,
                    height: 16,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle, border: Border.all(color: AppColors.white, width: 1.5)),
                    child: const AppIcon(AppIcons.camera, size: 9, color: AppColors.onAccent),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
    final pt = c.prevText(i, k);
    final used = c.prevUsed(i, k), fail = c.prevFail(i, k);
    Widget prev = Semantics(
      button: true,
      label: pt.isEmpty ? 'No previous set' : 'Previous $pt${fail ? ', failure set' : ''}',
      child: _splash(
        // nothing to fill (no previous set, already in the boxes, or the set is ticked): it shakes (Probid 17 Nov)
        onTap: () {
          setState(() => act = null);
          if (pt.isEmpty || used || s.done) {
            WorkoutFeel.refused();
            setState(() => _prevShake = (s.key, (_prevShake?.$2 ?? 0) + 1));
          } else {
            c.usePrev(i, k);
          }
        },
        child: Container(
          height: 30,
          alignment: Alignment.center,
          child: pt.isEmpty
              ? Container(width: 16, height: 2.5, decoration: BoxDecoration(color: AppColors.tickOff, borderRadius: BorderRadius.circular(2)))
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(text: pt, children: [
                      if (fail) TextSpan(text: ' [F]', style: AppText.s(14, W.w5, color: AppColors.badText)),
                    ]),
                    maxLines: 1,
                    style: AppText.s(14, W.w4, color: used || s.done ? AppColors.valPh : AppColors.text),
                  ),
                ),
        ),
      ),
    );
    final ps = _prevShake;
    if (ps != null && ps.$1 == s.key) prev = _shaking(prev, 'prev', ps.$2);
    Widget tick = Semantics(
      button: true,
      label: s.done ? 'Untick set $lbl' : 'Tick set $lbl',
      child: Hover(
        onTap: () {
          setState(() => act = null);
          _tryTick(c, i, k);
        },
        builder: (_, h, _) => Container(
          width: 40,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: s.done ? AppColors.logDoneTick : (h ? AppColors.logFieldHover : AppColors.logField),
            borderRadius: BorderRadius.circular(6),
          ),
          child: AppIcon(AppIcons.check, size: 18, stroke: 2.4, color: s.done ? AppColors.onAccent : (h ? AppColors.logDoneTick : AppColors.valPh)),
        ),
      ),
    );
    final sh = _shake;
    if (sh != null && sh.$1 == s.key) tick = _shaking(tick, 'shake', sh.$2);
    Widget? go;
    if (x.kind == ExKind.time) {
      go = s.done && !running
          ? const SizedBox()
          : Semantics(
              button: true,
              label: running ? 'Stop the hold timer' : 'Start the hold timer',
              child: Hover(
                onTap: () {
                  setState(() => act = null);
                  running ? c.stopHold() : c.startHold(i, k);
                },
                builder: (_, h, _) => Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: running ? AppColors.accent : (h ? AppColors.accentSoft : AppColors.logField), shape: BoxShape.circle),
                  child: AppIcon(running ? AppIcons.stop : AppIcons.play, size: 15, color: running ? AppColors.onAccent : AppColors.accent),
                ),
              ),
            );
    }
    final row = Container(
      padding: EdgeInsets.symmetric(horizontal: web ? 28 : 14, vertical: 6),
      color: s.done ? AppColors.logDoneRow : AppColors.white,
      child: _gridRow(c, x, cells: [
        setCell,
        prev,
        for (var j = 0; j < cols.length; j++) _box(c, i, k, j, web: web, holdLeft: running && j == 0 ? hold.$3 : null),
        ?go,
        tick,
      ]),
    );
    return Dismissible(
      key: _rowKeys.putIfAbsent(s.key, GlobalKey.new),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.red,
        child: const AppIcon(AppIcons.trash, size: 20, color: AppColors.onAccent),
      ),
      // a set with values or ticked asks first; an empty one goes at once with Undo (tracker G46)
      confirmDismiss: (_) async => !(s.touched || s.done) || await _askDeleteSet(c, i, k),
      onDismissed: (_) {
        setState(() => act = null);
        c.deleteSet(i, k);
      },
      child: row,
    );
  }

  Future<bool> _askDeleteSet(WorkoutController c, int i, int k) async {
    var yes = false;
    await _ask(
      title: 'Delete set ${c.label(i, k)}?',
      sub: '${c.ex[i].name} · ${c.setLine(i, k)}',
      body: _p(c.sets[i][k].done ? 'This set is ticked. It is removed from the workout.' : 'The values you typed are removed.'),
      buttons: (ctx) => [
        CaButton('Keep it', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
        _dangerBtn('Delete set', () {
          yes = true;
          Navigator.of(ctx).pop();
        }),
      ],
    );
    return yes;
  }

  // ─────────────────────────────── Rest under a set (tracker G45, G46)

  static String _restText(int v) => v == 0 ? 'Off' : clockText(v);

  static String _restsLine(({int work, int warmup, int drop}) r) =>
      'Work ${_restText(r.work)} · Warm-up ${_restText(r.warmup)} · Drop ${_restText(r.drop)}';

  /// The thin line under a set with its rest ("1:30"). While that rest runs it fills and counts down; after it shows
  /// what was really rested. Tap = change the rest of this set; swipe left = no rest after this set.
  Widget? _restRow(WorkoutController c, int i, int k) {
    final s = c.sets[i][k];
    final planned = c.restFor(i, k);
    final extra = c.extraFor(i, k); // the coach's extra timer after this rest (M75)
    final running = c.rest > 0 && c.restAt == (i, k);
    // rest removed (swipe / Off) = no line at all, even if some rest had already run (Probid 17 Nov)
    if (planned == 0 && extra.secs == 0 && !running) {
      // the set menu's "Rest timer for this set" opens the editor here even when the set has no rest yet
      if (act == (i, k, -1)) return _restField(c, i, k);
      return _restKey == s.key && !_restKeyRunning ? _webRestBox(c, i, k) : null;
    }
    final locked = c.ex[i].restLocked;
    final own = s.rest != null;
    // after a skip or the end it keeps showing the set's rest, not "rested 0:02" (Probid 17 Nov);
    // the real rest is still saved for history (G49)
    final label = running ? clockText(c.rest) : clockText(planned);
    final g = s.done; // on a done set the line is part of the green row, in green (Strong)
    final plus = extra.secs > 0 ? ' + ${clockText(extra.secs)} ${extra.label}' : '';
    final text = own && !running ? '$label · this set$plus' : running ? label : '${planned == 0 ? '' : label}$plus'.trim();
    final bar = Semantics(
      button: true,
      label: running ? 'Rest ${clockText(c.rest)} left, open the rest timer' : 'Rest after set ${c.label(i, k)}: $label',
      child: Hover(
        onTap: () => !running && (context.isPhone || locked) ? _activateRest(c, i, k) : setState(() {
          act = null;
          if (_restKey == s.key) {
            _restKey = null;
          } else {
            _restKey = s.key;
            _restKeyRunning = running;
            _restV = planned;
          }
        }),
        // Thin and close to the sets (Probid 16 Nov). While it runs: a full-width blue bar that empties from right
        // to left with the time in the middle, like Strong (Probid 17 Nov).
        builder: (_, h, _) => running
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Container(
                  height: 32,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.accent, width: 1.2),
                  ),
                  child: Stack(alignment: Alignment.center, children: [
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: c.restMax > 0 ? (c.rest / c.restMax).clamp(0.0, 1.0) : 0.0,
                        child: Container(color: h ? AppColors.accentHover : AppColors.accent),
                      ),
                    ),
                    // the time stays readable once the blue has gone past the middle
                    Text(c.restLabel == null ? clockText(c.rest) : '${c.restLabel} ${clockText(c.rest)}',
                        style: AppText.s(16, W.w7, color: c.restMax > 0 && c.rest / c.restMax >= .5 ? AppColors.onAccent : AppColors.accentText, tabular: true, h: 1)),
                  ]),
                ),
              )
            : SizedBox(
          height: g ? 24 : 18,
          width: double.infinity,
          child: Stack(alignment: Alignment.center, children: [
            // the progress is in the top bar now; the line stays thin and the time small (Probid 17 Nov)
            Positioned(
              left: 0,
              right: 0,
              child: Container(height: 2, color: g ? AppColors.doneValLine : AppColors.accentRing),
            ),
            Container(
              height: 16,
              constraints: const BoxConstraints(minWidth: 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: g ? AppColors.logDoneRow : (h ? AppColors.accentSoft : AppColors.white),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Center(
                widthFactor: 1,
                child: Text(text, style: AppText.s(12, g ? W.w6 : W.w7, h: 1, color: g ? AppColors.okText : AppColors.accentText, tabular: true)),
              ),
            ),
          ]),
        ),
      ),
    );
    if (!running && act == (i, k, -1)) return _restField(c, i, k);
    if (!running && _restKey == s.key && !_restKeyRunning) return _webRestBox(c, i, k);
    final open = _restKey == s.key && _restKeyRunning == running;
    final panel = open ? _restPanel(c, i, k, running: running) : null;
    Widget withPanel(Widget w) => panel == null ? w : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [w, panel]);
    if (locked && !running) return withPanel(bar);
    // Swipe left: a running rest is skipped, otherwise there is no rest after this set (Undo).
    return withPanel(Dismissible(
      key: ValueKey('rest:${s.key}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: running ? AppColors.accentSoft : AppColors.badBg,
        child: Text(running ? 'Skip rest' : 'No rest', style: AppText.s(11.5, W.w7, color: running ? AppColors.accentText : AppColors.badText)),
      ),
      confirmDismiss: (_) async {
        if (running) {
          c.restSkip();
        } else {
          final before = s.rest;
          c.setSetRest(i, k, 0);
          _toast('Rest removed', sub: 'No rest after set ${c.label(i, k)}', kind: ToastKind.del, undo: () => c.setSetRest(i, k, before));
        }
        return false;
      },
      child: bar,
    ));
  }

  /// Rest digits typed on the keypad → seconds, like Strong: "45" = 0:45, "130" = 1:30.
  static int _restSecs(String b) {
    final n = int.tryParse(b) ?? 0;
    return b.length <= 2 ? n : (n ~/ 100) * 60 + n % 100;
  }

  static String _restDigits(int secs) => secs <= 0 ? '' : secs < 60 ? '$secs' : '${secs ~/ 60}${(secs % 60).toString().padLeft(2, '0')}';

  /// Phone: tap a set's rest line = the line itself becomes the time box and the keypad types the time (Strong,
  /// Probid 5 Dec screenshot). The whole time is selected, the first key replaces it.
  void _activateRest(WorkoutController c, int i, int k) {
    if (c.ex[i].restLocked) {
      _toast('Rest set by ${c.plan.coachFirst}', sub: 'This rest cannot be changed', kind: ToastKind.info);
      return;
    }
    setState(() {
      _restKey = null;
      act = (i, k, -1);
      _fresh = true;
      _buf = _restDigits(c.restFor(i, k));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal((i, k, -1)));
  }

  /// Web (no keypad): the rest line turns into a time box typed with the keyboard (Strong, Probid 5 Dec).
  Widget _webRestBox(WorkoutController c, int i, int k) => RestTimeBox(
        key: ValueKey('rb:${c.sets[i][k].key}'),
        secs: c.restFor(i, k),
        label: 'Rest after set ${c.label(i, k)}',
        onCancel: () => setState(() => _restKey = null),
        onDone: (v) {
          setState(() => _restKey = null);
          if (v != null && v > 0 && !c.ex[i].restLocked) c.setSetRest(i, k, v);
        },
      );

  /// The rest line while it is being typed: a blue-edged box across the row with the time (Strong).
  Widget _restField(WorkoutController c, int i, int k) {
    final t = clockText(_restSecs(_buf));
    final style = AppText.s(17, W.w7, color: AppColors.accentText, tabular: true, h: 1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Container(
        height: 34,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.accentSoft,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.accent, width: 1.5),
        ),
        child: Semantics(
          label: 'Rest after set ${c.label(i, k)}: $t',
          child: _fresh
              ? Container(padding: const EdgeInsets.symmetric(horizontal: 3), color: AppColors.accentRing, child: Text(t, style: style))
              : Row(mainAxisSize: MainAxisSize.min, children: [Text(t, style: style), const _Caret()]),
        ),
      ),
    );
  }

  /// The rest editor under a set's rest line (Probid 5 Dec): change this set's rest, start it, or while it runs
  /// −15 / pause / +15 / skip. It replaces the old sheets for a set's rest.
  Widget _restPanel(WorkoutController c, int i, int k, {required bool running}) {
    final s = c.sets[i][k];
    final locked = c.ex[i].restLocked;
    void close() => setState(() => _restKey = null);
    if (running) {
      return InlineRestPanel(
        title: c.restPaused ? 'Rest · paused' : 'Rest after ${c.ex[i].inCircuit ? 'round' : 'set'} ${c.label(i, k)}',
        onClose: close,
        actions: [
          CaButton('−15', kind: CaBtnKind.out, small: true, onPressed: c.restLess),
          CaButton(c.restPaused ? 'Resume' : 'Pause', kind: CaBtnKind.out, small: true, icon: c.restPaused ? AppIcons.play : AppIcons.pause, onPressed: c.restToggle),
          CaButton('+15', kind: CaBtnKind.out, small: true, onPressed: () => c.restMore()),
          CaButton('Skip', small: true, icon: AppIcons.next, onPressed: () {
            close();
            c.restSkip();
          }),
        ],
      );
    }
    return InlineRestPanel(
      title: 'Rest after set ${c.label(i, k)} · only this set',
      onClose: close,
      note: locked ? '${c.plan.coachFirst} set this rest: ${_restText(_restV)}. You can start it now.' : null,
      value: locked ? null : _restV,
      onChanged: (n) => setState(() => _restV = n),
      link: !locked && s.rest != null
          ? ('Use exercise rest (${_restText(c.restFor(i, k, own: false))})', () {
              close();
              c.setSetRest(i, k, null);
            })
          : null,
      actions: [
        CaButton('Start now', kind: CaBtnKind.out, small: true, icon: AppIcons.play, onPressed: () {
          final v = _restV;
          close();
          if (!locked && v != c.restFor(i, k)) c.setSetRest(i, k, v);
          c.restStart(i, k, v == 0 ? null : v);
        }),
        if (!locked)
          CaButton('Save', small: true, icon: AppIcons.check, onPressed: () {
            final v = _restV;
            close();
            c.setSetRest(i, k, v);
          }),
      ],
    );
  }

  /// Top rest chip with no rest running: pick a time and start it.
  void _restIdle(WorkoutController c) {
    final i = c.cur;
    var v = c.rests[i].work > 0 ? c.rests[i].work : 90;
    _ask(
      title: 'Rest timer',
      sub: c.ex[i].name,
      body: StatefulBuilder(builder: (_, set) => RestStepper(value: v, onChanged: (n) => set(() => v = n))),
      buttons: (ctx) => [
        CaButton('Cancel', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
        CaButton('Start', icon: AppIcons.play, onPressed: () {
          Navigator.of(ctx).pop();
          if (v > 0) c.restNow(i, v);
        }),
      ],
    );
  }

  /// Rest sheet → Change: a new length for the rest that is running.
  /// However the Change sheet closes (Save, Cancel, back, a tap outside), the rest sheet comes back (Probid 30 Nov).
  Future<void> _restChange(WorkoutController c) async {
    var v = c.restMax;
    // let the rest sheet finish closing first, or the new sheet is refused as a double open
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    await _ask(
      title: 'Change rest',
      sub: 'Time passed stays passed',
      body: StatefulBuilder(builder: (_, set) => RestStepper(value: v, onChanged: (n) => set(() => v = n))),
      buttons: (ctx) => [
        CaButton('Cancel', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
        CaButton('Save', icon: AppIcons.check, onPressed: () {
          Navigator.of(ctx).pop();
          c.restEdit(v);
        }),
      ],
    );
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (mounted && c.rest > 0) c.restShow(true);
  }

  /// Exercise ⋯ → Rest timers (G44): working, warm-up and drop sets. Used from now on and next time too.
  void _restTimers(WorkoutController c, int i) {
    final x = c.ex[i];
    var r = c.rests[i];
    if (x.restLocked) {
      _ask(
        title: 'Rest timers',
        sub: x.name,
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          _p('${c.plan.coachFirst} set the rest for this exercise, so it cannot be changed here.'),
          _p(_restsLine(r)),
        ]),
        buttons: (ctx) => [CaButton('OK', onPressed: () => Navigator.of(ctx).pop())],
      );
      return;
    }
    Widget line(String t, String sub, int v, ValueChanged<int> on) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          Row(children: [
            Expanded(child: Text(t, style: AppText.s(14, W.w7))),
            Text(sub, style: AppText.s(12, W.w5, color: AppColors.muted)),
          ]),
          RestStepper(value: v, onChanged: on),
        ]);
    _ask(
      title: 'Rest timers',
      sub: '${x.name} · this workout and next time',
      body: StatefulBuilder(
        builder: (_, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          line('Working sets', 'normal and failure', r.work, (n) => set(() => r = (work: n, warmup: r.warmup, drop: r.drop))),
          line('Warm-up sets', 'W', r.warmup, (n) => set(() => r = (work: r.work, warmup: n, drop: r.drop))),
          line('Drop sets', 'D', r.drop, (n) => set(() => r = (work: r.work, warmup: r.warmup, drop: n))),
        ]),
      ),
      buttons: (ctx) => [
        CaButton('Cancel', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
        CaButton('Save', icon: AppIcons.check, onPressed: () {
          Navigator.of(ctx).pop();
          c.setRests(i, work: r.work, warmup: r.warmup, drop: r.drop);
        }),
      ],
    );
  }

  /// One number box. Done: plain text on the green row. Phone: tap opens the keypad; tablet / web: a text field.
  Widget _box(WorkoutController c, int i, int k, int j, {required bool web, int? holdLeft}) {
    final x = c.ex[i], s = c.sets[i][k];
    final v = c.value(x, s, j);
    final ph = c.placeholder(i, k, j);
    final head = c.cols(x)[j];
    if (holdLeft != null) {
      return Container(
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.accent)),
        child: Text('0:${'$holdLeft'.padLeft(2, '0')}', style: AppText.s(15, W.w8, color: AppColors.accent, tabular: true)),
      );
    }
    // a set switched to Bodyweight on a weight exercise reads "BW" / "BW+5" in its KG box, so the pick shows
    // (Probid 20 Nov: "bodyweight select karta hu but nahi aa raha")
    final bwSet = x.kind == ExKind.weight && j == 0 && s.bw && !x.bodyweight;
    if (s.done) {
      return SizedBox(
        height: 30,
        child: Center(child: Text(bwSet ? bwText(v ?? 0) : c.fmt(x, j, v ?? ph ?? 0), style: AppText.s(16, W.w5, tabular: true))),
      );
    }
    if (web) {
      return _NumBox(
        key: ValueKey('nb:${s.key}:$j'),
        value: v == null ? '' : c.fmt(x, j, v),
        hint: ph == null ? '' : c.fmt(x, j, ph),
        decimal: c.decimal(x, j),
        negative: x.kind == ExKind.weight && j == 0 && (s.bw || x.bodyweight),
        label: '$head, set ${c.label(i, k)}',
        onChanged: (t) => c.setValue(i, k, j, t.isEmpty ? null : double.tryParse(t)),
        onSubmit: () => _tryTick(c, i, k),
      );
    }
    final on = act == (i, k, j);
    final text = on && !_fresh ? _buf : (v == null ? '' : c.fmt(x, j, v));
    return Semantics(
      button: true,
      label: '$head, set ${c.label(i, k)}: ${text.isEmpty ? (ph == null ? 'empty' : c.fmt(x, j, ph)) : text}',
      child: Hover(
        onTap: () => _activate(c, (i, k, j)),
        builder: (_, h, _) => Container(
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.white : AppColors.logField,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: on ? AppColors.text : (h ? AppColors.line2 : Colors.transparent), width: on ? 1.5 : 1),
          ),
          child: on ? _editing(text, bwSet ? '+${U.w}' : (ph == null ? '' : c.fmt(x, j, ph))) : Text(
            bwSet ? (text.isEmpty ? 'BW' : 'BW+$text') : (text.isNotEmpty ? text : (ph == null ? '' : c.fmt(x, j, ph))),
            maxLines: 1,
            style: AppText.s(16, W.w5, color: text.isNotEmpty || bwSet ? AppColors.text : AppColors.valPh, tabular: true),
          ),
        ),
      ),
    );
  }

  /// The box being typed in, like a real text field (Probid 17 Nov): just opened = the value is selected (the first
  /// key replaces it), then the digits with a blinking cursor after them.
  Widget _editing(String text, String hint) {
    final style = AppText.s(16, W.w5, tabular: true);
    if (_fresh && text.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        color: AppColors.accentRing,
        child: Text(text, maxLines: 1, style: style),
      );
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (text.isNotEmpty) Text(text, maxLines: 1, style: style),
      const _Caret(),
      if (text.isEmpty && hint.isNotEmpty) Text(hint, maxLines: 1, style: style.copyWith(color: AppColors.valPh)),
    ]);
  }

  // ─────────────────────────────── Phone keypad (F36)

  void _activate(WorkoutController c, _Cell cell) {
    final (i, k, j) = cell;
    final v = c.value(c.ex[i], c.sets[i][k], j);
    // one tap = the box opens with the cursor after the digits; a second quick tap = the whole value selected
    // (Probid 5 Dec, like a text field)
    final now = DateTime.now();
    final again = act == cell && _lastTap != null && now.difference(_lastTap!) < const Duration(milliseconds: 400);
    _lastTap = now;
    setState(() {
      act = cell;
      _fresh = again;
      _buf = v == null ? '' : c.fmt(c.ex[i], j, v);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(cell));
  }

  /// Keeps the active row above the keypad.
  void _reveal(_Cell cell) {
    final c = w;
    if (c == null || cell.$1 >= c.sets.length || cell.$2 >= c.sets[cell.$1].length) return;
    final ctx = _rowKeys[c.sets[cell.$1][cell.$2].key]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .35, duration: const Duration(milliseconds: 160));
  }

  final _rowKeys = <String, GlobalKey>{};

  void _key(WorkoutController c, String key) {
    final a = act;
    if (a == null) return;
    final (i, k, j) = a;
    if (j < 0) {
      // rest box: digits fill from the right (m:ss), up to 4 digits; an empty box keeps the old rest
      var b = _fresh ? '' : _buf;
      if (key == '⌫') {
        b = b.isEmpty ? '' : b.substring(0, b.length - 1);
      } else if (key != '.') {
        if (b.length >= 4) return;
        b = '$b$key'.replaceFirst(RegExp(r'^0+'), '');
      }
      setState(() {
        _buf = b;
        _fresh = false;
      });
      final v = _restSecs(b).clamp(0, 3600);
      if (v > 0) c.setSetRest(i, k, v);
      return;
    }
    final x = c.ex[i];
    var b = _fresh ? '' : _buf;
    if (key == '⌫') {
      b = b.isEmpty ? '' : b.substring(0, b.length - 1);
    } else if (key == '.') {
      if (!c.decimal(x, j) || b.contains('.')) return;
      b = b.isEmpty ? '0.' : '$b.';
    } else {
      if (b.replaceAll('.', '').length >= 6) return;
      b = b == '0' ? key : '$b$key';
    }
    setState(() {
      _buf = b;
      _fresh = false;
    });
    c.setValue(i, k, j, b.isEmpty || b == '0.' ? null : double.tryParse(b));
  }

  /// NEXT: the next box of this set, then the next set's first box, then the next exercise.
  void _next(WorkoutController c) {
    final a = act;
    if (a == null) return;
    var (i, k, j) = a;
    if (j < 0) {
      setState(() => act = null);
      return;
    }
    final n = c.cols(c.ex[i]).length;
    if (j + 1 < n) {
      _activate(c, (i, k, j + 1));
      return;
    }
    while (true) {
      k += 1;
      while (i < c.ex.length && k >= c.sets[i].length) {
        i += 1;
        k = 0;
      }
      if (i >= c.ex.length) {
        setState(() => act = null);
        return;
      }
      if (!c.sets[i][k].done) break;
    }
    _activate(c, (i, k, 0));
  }

  Widget _keypad(WorkoutController c) {
    final a = act!;
    final x = c.ex[a.$1];
    final dec = a.$3 >= 0 && c.decimal(x, a.$3);
    Widget key(String t, {Widget? child, VoidCallback? onTap, String? label, double height = 50, Color? bg, Color? fg}) => Semantics(
          button: true,
          label: label ?? t,
          child: Hover(
            onTap: onTap ?? () => _key(c, t),
            builder: (_, h, _) => Container(
              height: height,
              margin: const EdgeInsets.all(3),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: h ? AppColors.pressed : (bg ?? Colors.transparent), borderRadius: BorderRadius.circular(10)),
              child: child ?? Text(t, style: AppText.s(22, W.w5, color: fg ?? AppColors.text)),
            ),
          ),
        );
    Widget side(Widget child) => SizedBox(width: 76, child: child);
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    final sideKeys = [
      key('', label: 'Hide the keypad', bg: AppColors.sub, onTap: () => setState(() => act = null), child: AppIcon(AppIcons.chevronDown, size: 20, color: AppColors.text2)),
    ];
    return Container(
      padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: AppColors.card, border: Border(top: BorderSide(color: AppColors.line)), boxShadow: AppShadows.barUp),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(children: [
            for (final row in rows)
              Row(children: [for (final t in row) Expanded(child: key(t))]),
            Row(children: [
              Expanded(child: dec ? key('.') : const SizedBox(height: 56)),
              Expanded(child: key('0')),
              Expanded(child: key('⌫', label: 'Delete', child: AppIcon(AppIcons.backspace, size: 24, color: AppColors.text2))),
            ]),
          ]),
        ),
        side(Column(children: [
          ...sideKeys,
          // no − / + and no RPE any more (Probid 5 Dec): Hide on top, NEXT one key high at the bottom (Strong)
          const SizedBox(height: 50 * 2 + 6 * 2),
          key('NEXT', label: 'Next box', bg: AppColors.accent, onTap: () => _next(c), child: Text('NEXT', style: AppText.s(14, W.w8, color: AppColors.onAccent, ls: 1))),
        ])),
      ]),
    );
  }

  // ─────────────────────────────── Menus

  void _guide(WorkoutController c, TrainEx e) => showGuide(
        context,
        e,
        GuideInfo(context: '${c.name} · Exercise ${e.index + 1} of ${c.ex.length}', program: c.plan.program, coachFirst: c.plan.coachFirst, coachInitials: c.plan.coachInitials),
      );

  /// Title ⋯: pause / resume the clock, restart. (Cancel workout is at the end of the page.)
  void _workoutMenu(BuildContext anchor, WorkoutController c) {
    setState(() => act = null);
    _popover(anchor, width: 250, builder: (ctx, close) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _mi(c.paused ? 'Resume timer' : 'Pause timer', icon: c.paused ? AppIcons.play : AppIcons.pause, onTap: () {
            close();
            c.pauseToggle();
          }),
          _mi('Restart workout', icon: AppIcons.restart, sub: 'Untick sets, timer to 0:00', onTap: () {
            close();
            _askRestart(c);
          }),
          if (c.ex.length > 1)
            _mi('Reorder exercises', icon: AppIcons.drag, sub: 'Change the order for today', onTap: () {
              close();
              _reorder(c);
            }),
        ]));
  }

  /// A skipped exercise: its name crossed out, the reason, and Undo.
  Widget _skippedEx(WorkoutController c, int i, {required bool web}) {
    final x = c.ex[i];
    final r = c.skipped[x.exId]!;
    final ri = c.replacementOf(i);
    return Padding(
      padding: EdgeInsets.fromLTRB(web ? 28 : 14, 18, web ? 28 : 14, 0),
      child: skippedCard(
        name: x.name,
        reason: '${r['reason'] ?? ''}',
        instead: ri >= 0 ? c.ex[ri].name : null,
        onUndo: () => _undoSkip(c, i),
      ),
    );
  }

  /// Exercise ⋯ for a client (Probid 2026-11-16): no Replace / Remove / Superset; the plan is the coach's.
  /// Skip (with a reason, optionally doing another exercise instead) came in on 30 Nov.
  void _exMenu(BuildContext anchor, WorkoutController c, int i) {
    setState(() => act = null);
    final x = c.ex[i];
    _popover(anchor, width: 250, right: true, builder: (ctx, close) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _mi('How to do it', icon: AppIcons.help, onTap: () {
            close();
            _guide(c, x);
          }),
          _mi('History & records', icon: AppIcons.trendUp, sub: 'Every time you did it, your bests', onTap: () {
            close();
            showExerciseDetails(context, exerciseId: x.exId, name: x.name);
          }),
          if (c.ex.length > 1)
            _mi('Reorder exercises', icon: AppIcons.drag, sub: 'Change the order for today', onTap: () {
              close();
              _reorder(c);
            }),
          // a circuit's rest comes from the circuit (between exercises / rounds), not from the exercise (tracker P)
          if (!x.inCircuit)
            _mi('Rest timers', icon: AppIcons.clockAlt, sub: x.restLocked ? 'Set by ${c.plan.coachFirst}' : _restsLine(c.rests[i]), onTap: () {
              close();
              _restTimers(c, i);
            }),
          if (!x.inCircuit && c.rests[i].work > 0)
            _mi('Start rest timer now', icon: AppIcons.play, sub: clockText(c.rests[i].work), onTap: () {
              close();
              c.restNow(i);
            }),
          if (x.kind == ExKind.weight)
            _mi('Focus metric', icon: AppIcons.target, sub: c.focus[i].label, onTap: () {
              close();
              _focusMenu(anchor, c, i);
            }),
          if (x.isAdded)
            _mi('Remove exercise', icon: AppIcons.trash, danger: true, sub: 'You added it; take it out', onTap: () {
              close();
              _removeAdded(c, i);
            })
          else
            _mi('Skip or replace', icon: AppIcons.close, sub: 'Not today? Tell your coach why', onTap: () {
              close();
              _skip(c, i);
            }),
        ]));
  }

  /// The chip beside ⋯: what the client watches while lifting (F40). Kept for this exercise next time too.
  void _focusMenu(BuildContext anchor, WorkoutController c, int i) {
    setState(() => act = null);
    _popover(anchor, width: 260, right: true, builder: (ctx, close) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: Text('FOCUS METRIC', style: AppText.s(11, W.w8, color: AppColors.muted, ls: 1)),
          ),
          for (final f in FocusMetric.values)
            Hover(
              onTap: () {
                close();
                c.setFocus(i, f);
              },
              builder: (_, h, _) => Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: h ? AppColors.hover : null, borderRadius: BorderRadius.circular(8)),
                child: Row(spacing: 8, children: [
                  SizedBox(width: 18, child: c.focus[i] == f ? AppIcon(AppIcons.check, size: 16, color: AppColors.accent, stroke: 2.4) : null),
                  Expanded(child: Text(f.label, style: AppText.s(13.5, W.w6))),
                  Text(c.focusText(i, f), style: AppText.s(13, W.w7, color: AppColors.text2, tabular: true)),
                ]),
              ),
            ),
        ]));
  }

  static const _kindInfo = loggerKindInfo;

  /// SET box: set type (W / D / F, each with ?), use last time, bodyweight, form video, RPE, delete (F38, F39, F41).
  void _setMenu(BuildContext anchor, WorkoutController c, int i, int k) {
    setState(() => act = null);
    final x = c.ex[i], s = c.sets[i][k];
    final vid = c.videoOf(s);
    Widget kind(SetKind t, Color color) {
      final (name, info) = _kindInfo[t]!;
      final on = s.kind == t;
      return Builder(
        builder: (rowCtx) => Hover(
          onTap: () {
            Navigator.of(rowCtx).pop();
            c.setKind(i, k, t);
          },
          builder: (_, h, _) => Container(
            height: 40,
            padding: const EdgeInsets.only(left: 10),
            decoration: BoxDecoration(color: on ? AppColors.accentSoft : (h ? AppColors.hover : null), borderRadius: BorderRadius.circular(8)),
            child: Row(spacing: 10, children: [
              SizedBox(width: 16, child: Text(t.letter, textAlign: TextAlign.center, style: AppText.s(14, W.w8, color: color))),
              Expanded(child: Text(on ? '$name (tap to undo)' : name, style: AppText.s(13.5, W.w6))),
              Semantics(
                button: true,
                label: 'What is a $name?',
                child: Hover(
                  onTap: () => _tip(rowCtx, name, info),
                  builder: (_, hh, _) => Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: hh ? AppColors.pressed : null, shape: BoxShape.circle),
                    child: AppIcon(AppIcons.help, size: 16, color: AppColors.muted),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
    }

    _popover(anchor, width: 260, builder: (ctx, close) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
            child: Text('SET TYPE', style: AppText.s(11, W.w8, color: AppColors.muted, ls: 1)),
          ),
          kind(SetKind.warmup, AppColors.amberText),
          kind(SetKind.drop, AppColors.purpleText),
          kind(SetKind.failure, AppColors.badText),
          Divider(height: 10, color: AppColors.line),
          if (x.lastTime.isNotEmpty)
            _mi('Use last time', icon: AppIcons.undo, sub: x.lastText, onTap: () {
              close();
              c.fillFrom(i, x.lastTime);
            }),
          if (x.kind == ExKind.weight)
            _mi(s.bw ? 'Use a weight' : 'Bodyweight', icon: AppIcons.person, sub: s.bw ? 'Type the ${U.w} again' : 'Body weight + any added ${U.w}', onTap: () {
              close();
              c.toggleBw(i, k);
            }),
          if (!x.restLocked)
            _mi('Rest timer for this set', icon: AppIcons.clockAlt, sub: s.rest == null ? 'Now ${_restText(c.restFor(i, k))} (exercise rest)' : 'This set: ${_restText(s.rest!)}', onTap: () {
              close();
              if (context.isPhone) return _activateRest(c, i, k);
              setState(() {
                _restKey = s.key;
                _restKeyRunning = false;
                _restV = c.restFor(i, k);
              });
            }),
          _mi(vid == null ? 'Form video' : 'Change form video', icon: AppIcons.camera, sub: vid == null ? 'Film this set for ${c.plan.coachFirst}' : vid.name, onTap: () {
            close();
            _formVideo(anchor, c, i, k);
          }),
          if (vid != null)
            _mi('Remove video', icon: AppIcons.close, onTap: () {
              close();
              c.removeVideo(vid);
            }),
          _mi('Delete set', icon: AppIcons.trash, danger: true, onTap: () {
            close();
            c.deleteSet(i, k);
          }),
        ]));
  }

  /// The ? next to a set type: a small card in the middle of the screen with an X to close, like Strong
  /// (Probid 18 Nov). Tapping outside closes it too.
  void _tip(BuildContext anchor, String title, String text) => loggerTip(anchor, title, text);

  /// Form video (F41): record or pick a clip for this set; it is sent to the coach when the workout is finished.
  void _formVideo(BuildContext anchor, WorkoutController c, int i, int k) {
    Future<void> pick(ImageSource src) async {
      try {
        final x = await ImagePicker().pickVideo(source: src, maxDuration: const Duration(seconds: 60));
        if (x == null) return;
        final size = await x.length();
        if (size > 100 * 1024 * 1024) {
          _toast('This video is too big', sub: 'Up to 100 MB. Film just one set.', kind: ToastKind.warn);
          return;
        }
        final name = x.name.contains('.') ? x.name : '${x.name}.mp4';
        if (k >= c.sets[i].length) return;
        c.pickVideo(i, k, path: x.path, name: name, bytes: kIsWeb ? await x.readAsBytes() : null);
      } catch (_) {
        _toast('Could not open the camera', sub: 'Allow camera and video access for the app in your phone settings', kind: ToastKind.warn);
      }
    }

    if (kIsWeb) {
      pick(ImageSource.gallery);
      return;
    }
    _popover(anchor, width: 240, builder: (ctx, close) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _mi('Record a video', icon: AppIcons.camera, sub: 'Up to 60 seconds', onTap: () {
            close();
            pick(ImageSource.camera);
          }),
          _mi('Choose a video', icon: AppIcons.video, sub: 'From your gallery', onTap: () {
            close();
            pick(ImageSource.gallery);
          }),
        ]));
  }

  // ─────────────────────────────── Finish, restart, cancel

  void _askFinish(WorkoutController c) {
    setState(() => act = null);
    final left = c.setsAll - c.setsDone;
    final coach = c.plan.coachFirst;
    final n = c.videos.length;
    final open = c.openValid; // unticked sets with values: Strong asks to complete or discard them (Probid 17 Nov)
    // nothing ticked and nothing to complete: no empty workout is saved, only Keep going / Cancel (Probid 27 Dec)
    final none = c.setsDone == 0 && !c.reopened;
    _ask(
      title: 'Finish workout?',
      sub: '${c.setsDone} of ${c.setsAll} sets done · ${clockText(c.elapsed)}',
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        _p(none && open == 0
            ? 'No set is ticked yet. Tick a set to save this workout, or cancel it.'
            : left == 0
            ? 'Nice, every set is done. $coach sees your workout as soon as you finish.'
            : open > 0 && none
                ? 'No set is ticked yet. Complete ${open == 1 ? 'it' : 'them'} as ${open == 1 ? 'it shows' : 'they show'}, or cancel the workout.'
            : open > 0
                ? '$open ${open == 1 ? 'set is' : 'sets are'} not ticked yet. Complete them as they show, or discard them.'
                : '$left ${left == 1 ? 'set is' : 'sets are'} not ticked yet. They are saved as skipped, and $coach sees what you did.'),
        // Each exercise with its sets, so the client sees what is done here (the page behind is dimmed; Probid 16 Nov).
        Container(
          // no box around the list, only lines between the rows (Probid 17 Nov)
          constraints: const BoxConstraints(maxHeight: 280),
          child: SingleChildScrollView(
            padding: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, x) in c.ex.indexed) _finishRow(c, i, x, last: i == c.ex.length - 1),
            ]),
          ),
        ),
        if (n > 0) _p('$n form ${n == 1 ? 'video goes' : 'videos go'} to $coach now.'),
      ]),
      buttons: (ctx) => open > 0
          ? [
              CaButton('Complete unfinished sets', icon: AppIcons.check, small: true, onPressed: () {
                Navigator.of(ctx).pop();
                c.completeOpen();
                _finish(c);
              }),
              if (!none)
                CaButton('Discard unfinished sets', kind: CaBtnKind.out, small: true, onPressed: () {
                  Navigator.of(ctx).pop();
                  _finish(c);
                })
              else
                _dangerBtn('Cancel workout', () {
                  Navigator.of(ctx).pop();
                  _askCancel(c);
                }),
              CaButton(none ? 'Keep going' : 'Cancel', kind: CaBtnKind.out, small: true, onPressed: () => Navigator.of(ctx).pop()),
            ]
          : none
          ? [
              CaButton('Keep going', kind: CaBtnKind.out, small: true, onPressed: () => Navigator.of(ctx).pop()),
              _dangerBtn('Cancel workout', () {
                Navigator.of(ctx).pop();
                _askCancel(c);
              }),
            ]
          : [
              CaButton('Keep going', kind: CaBtnKind.out, small: true, onPressed: () => Navigator.of(ctx).pop()),
              CaButton('Finish', icon: AppIcons.check, small: true, onPressed: () {
                Navigator.of(ctx).pop();
                _finish(c);
              }),
            ],
    );
  }

  /// One line of the Finish sheet: ✓ (all done), half (some) or empty, the exercise and "2 of 4 sets".
  Widget _finishRow(WorkoutController c, int i, TrainEx x, {required bool last}) {
    final work = c.sets[i].where((s) => !s.wu).toList();
    final done = work.where((s) => s.done).length;
    final all = work.isNotEmpty && done == work.length;
    final some = done > 0 && !all;
    final vids = c.videos.where((v) => c.sets[i].any((s) => s.key == v.setKey)).length;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: AppColors.line))),
      child: Row(spacing: 10, children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: all ? AppColors.okSolid : (some ? AppColors.amberBg : AppColors.white),
            shape: BoxShape.circle,
            border: Border.all(color: all ? AppColors.okSolid : (some ? AppColors.amberText : AppColors.line2)),
          ),
          child: all
              ? const AppIcon(AppIcons.check, size: 13, stroke: 2.8, color: AppColors.onAccent)
              : (some ? Text('$done', style: AppText.s(11, W.w8, color: AppColors.amberText)) : null),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
            CutText(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(14, W.w6)),
            if (vids > 0) Text('$vids form ${vids == 1 ? 'video' : 'videos'}', style: AppText.s(12, W.w5, color: AppColors.muted)),
            // sets with no weight / no reps can't be saved: one short word under the name, no paragraph (Probid 27 Dec)
            for (final w in c.noWeight.where((w) => w.name == x.name).take(1))
              Text('No ${w.what} · not saved', style: AppText.s(12, W.w6, color: AppColors.badText)),
          ]),
        ),
        // the same words for every row: "0 of 3 sets", "2 of 3 sets", "3 of 3 sets"
        Text('$done of ${work.length} sets',
            style: AppText.s(13, W.w6, color: all ? AppColors.okText : (some ? AppColors.amberText : AppColors.muted), tabular: true)),
      ]),
    );
  }

  void _finish(WorkoutController c, {int? at}) {
    if (c.finished) return;
    setState(() => act = null);
    c.finish(at: at, read: (p) => XFile(p).readAsBytes());
    if (at != null) _toast('Workout saved', sub: 'Time set to ${clockText(at)}, your last set', kind: ToastKind.star);
  }

  void _askRestart(WorkoutController c) {
    final n = c.setsDone;
    final msg = c.reopened
        ? 'The whole workout starts again: every set, also the ones you finished before, goes back to not done and the timer starts from 0:00.'
        : '${n == 0 ? 'The' : (n == 1 ? 'Your 1 ticked set goes back to not done and the' : 'All $n ticked sets go back to not done and the')}'
            ' timer starts again from 0:00.';
    _ask(
      title: 'Restart workout?',
      sub: '${c.name} · ${clockText(c.elapsed)} so far',
      body: _p(msg),
      buttons: (ctx) => [
        CaButton('Keep going', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
        CaButton('Restart', icon: AppIcons.restart, onPressed: () {
          Navigator.of(ctx).pop();
          setState(() => act = null);
          c.restart();
        }),
      ],
    );
  }

  /// Cancel workout (bottom of the page): nothing is saved. After "Log more sets" only the added sets go.
  void _askCancel(WorkoutController c) {
    setState(() => act = null);
    final again = c.reopened;
    _ask(
      title: again ? 'Discard the added sets?' : 'Cancel workout?',
      sub: again ? 'Discard sets keeps your finished workout as it was' : '${c.setsDone} sets ticked · ${clockText(c.elapsed)}',
      body: _p(again
          ? 'The sets you added now are not saved. Or discard the whole workout of today: nothing from it is saved and ${c.plan.coachFirst} will not see it.'
          : 'Nothing from this workout is saved and the timer stops. ${c.plan.coachFirst} will not see it.'),
      buttons: (ctx) => [
        CaButton('Keep going', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
        if (again)
          _dangerBtn('Discard whole workout', () async {
            Navigator.of(ctx).pop();
            await c.discard(all: true);
            if (mounted) _leave('/train?discarded=1');
          }),
        _dangerBtn(again ? 'Discard sets' : 'Cancel workout', () async {
          Navigator.of(ctx).pop();
          await c.discard();
          if (mounted) _leave('/train?discarded=${again ? 2 : 1}');
        }),
      ],
    );
  }

  // ─────────────────────────────── Popovers and sheets

  /// A small menu next to [anchor]: under it when it fits, else above it with its bottom next to the anchor, and
  /// always inside the screen (Probid 17 Nov: the menu of a set near the bottom went off the screen).
  Future<void> _popover(BuildContext anchor, {required double width, bool right = false, required Widget Function(BuildContext ctx, VoidCallback close) builder}) =>
      loggerPopover(anchor, width: width, right: right, builder: builder);

  Widget _mi(String title, {AppIconData? icon, String? sub, bool danger = false, required VoidCallback onTap}) =>
      loggerMi(title, icon: icon, sub: sub, danger: danger, onTap: onTap);


  Widget _dangerBtn(String label, VoidCallback onTap) => Hover(
        onTap: onTap,
        builder: (ctx, h, _) {
          final web = CaWeb.of(ctx);
          return Container(
            height: web ? 40 : 44,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: h ? AppColors.badText : AppColors.red, borderRadius: BorderRadius.circular(web ? 10 : 12)),
            child: CutText(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(web ? 14 : 14.5, W.w7, color: AppColors.onAccent)),
          );
        },
      );


  /// A question sheet: message and two buttons side by side (`cl-ebtns`); three buttons stack.
  Future<void> _ask({required String title, String? sub, Widget? body, required List<Widget> Function(BuildContext ctx) buttons}) => showAppSheet(
        context,
        title: title,
        sub: sub,
        webWidth: 440,
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          ?body,
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Builder(builder: (_) {
              final bs = buttons(ctx);
              // three answers (Finish with unfinished sets) stack, full width, like Strong
              return bs.length > 2
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: bs)
                  : Row(spacing: 8, children: [for (final b in bs) Expanded(child: b)]);
            }),
          ),
        ]),
      );

  Widget _p(String t) => Text(t, style: AppText.s(14, W.w4, color: AppColors.text2, h: 1.5));


  Future<void> _askIdle() async {
    final c = w;
    if (c == null || !mounted) return;
    final at = c.lastTickAt;
    final mins = (c.elapsed - c.lastActive) ~/ 60;
    var answered = false;
    await _ask(
      title: 'Still working out?',
      sub: 'No set ticked for $mins min · timer at ${clockText(c.elapsed)}',
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        if (at != null)
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Your last set was at '),
              TextSpan(text: clockText(at), style: TextStyle(fontWeight: W.w7, color: AppColors.text)),
              const TextSpan(text: '. Finish there so the extra minutes don’t count.'),
            ]),
            style: AppText.s(14, W.w4, color: AppColors.text2, h: 1.5),
          )
        else
          _p('You haven’t ticked a set yet.'),
        Text('If you don’t answer, the workout is saved at your last set after 3 hours.', style: AppText.s(12.5, W.w4, color: AppColors.muted, h: 1.45)),
      ]),
      buttons: (ctx) => [
        CaButton('Keep going', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
        CaButton(at != null ? 'Finish at ${clockText(at)}' : 'Finish workout', onPressed: () {
          answered = true;
          Navigator.of(ctx).pop();
          if (at != null) {
            _finish(c, at: at);
          } else {
            c.keepGoing();
            _askFinish(c);
          }
        }),
      ],
    );
    if (!answered && !c.finished) c.keepGoing();
    _idleUp = false;
  }


  // ─────────────────────────────── Rest bar (`cl-rest`)

  // ─────────────────────────────── Rest sheet (tracker G48)

  /// Opens by itself when a set with rest is ticked. Phone: a sheet at the bottom; web: a card in the middle.
  /// X (or a tap outside, or back) only hides it: the rest goes on in the bar, the mini bar and the notification.
  void _openRest() {
    final c = w;
    if (c == null || !mounted || _restRoute != null || !c.restOpen || c.rest == 0) return;
    final web = !context.isPhone;
    final route = RawDialogRoute(
      barrierDismissible: true,
      barrierLabel: 'Rest timer',
      barrierColor: AppColors.scrimSheet,
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, a, _, child) => web
          ? FadeTransition(opacity: a, child: child)
          : SlideTransition(
              position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
              child: child,
            ),
      pageBuilder: (ctx, _, _) => Align(
        alignment: web ? Alignment.center : Alignment.bottomCenter,
        child: Material(
          color: Colors.transparent,
          child: CaWeb(
            web: web,
            child: GestureDetector(
              onVerticalDragEnd: (d) {
                if (!web && (d.primaryVelocity ?? 0) > 250) c.restShow(false);
              },
              child: ListenableBuilder(listenable: c, builder: (ctx, _) => _restDialog(ctx, c, web: web)),
            ),
          ),
        ),
      ),
    );
    _restRoute = route;
    Navigator.of(context, rootNavigator: true).push(route).then((_) {
      if (_restRoute == route) {
        _restRoute = null;
        if (c.restOpen) c.restShow(false);
      }
    });
  }

  Widget _restDialog(BuildContext ctx, WorkoutController c, {required bool web}) {
    final at = c.restAt;
    final ci = c.ex[at.$1].inCircuit;
    final sub = at.$2 >= 0 && at.$2 < c.sets[at.$1].length && ci && c.roundDone(at.$1, at.$2)
        ? '${c.ex[at.$1].circuitName} · after round ${at.$2 + 1}' // the rest between rounds (tracker P)
        : '${c.ex[at.$1].name}${at.$2 >= 0 && at.$2 < c.sets[at.$1].length ? ' · after ${ci ? 'round' : 'set'} ${c.label(at.$1, at.$2)}' : ''}';
    final p = c.restMax == 0 ? 0.0 : (c.rest / c.restMax).clamp(0.0, 1.0);
    Widget round(String label, String tip, VoidCallback onTap, {AppIconData? icon, bool dark = false, double size = 56}) => AppTooltip(
          message: tip,
          child: Semantics(
            button: true,
            label: tip,
            child: Hover(
              onTap: onTap,
              builder: (_, h, _) => Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: dark ? (h ? AppColors.text2 : AppColors.text) : (h ? AppColors.pressed : AppColors.sub),
                  shape: BoxShape.circle,
                ),
                child: icon != null
                    ? AppIcon(icon, size: size * .4, color: dark ? AppColors.onAccent : AppColors.text)
                    : Text(label, style: AppText.s(15, W.w8, color: dark ? AppColors.onAccent : AppColors.text, tabular: true)),
              ),
            ),
          ),
        );
    return Container(
      width: web ? 400 : double.infinity,
      margin: web ? const EdgeInsets.all(16) : EdgeInsets.zero,
      padding: EdgeInsets.fromLTRB(18, web ? 16 : 10, 18, 18 + (web ? 0 : MediaQuery.paddingOf(ctx).bottom)),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: web ? BorderRadius.circular(20) : const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: AppShadows.dialogBig,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, spacing: 14, children: [
        if (!web) Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.line2, borderRadius: BorderRadius.circular(4))),
        Row(spacing: 10, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.restPaused ? '${c.restLabel ?? 'Rest'} · paused' : c.restLabel ?? 'Rest timer', style: AppText.s(16, W.w8)),
              CutText(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
            ]),
          ),
          CaIconBtn(AppIcons.close, tooltip: 'Hide (the rest keeps running)', onTap: () => c.restShow(false)),
        ]),
        SizedBox(
          width: 220,
          height: 220,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CustomPaint(painter: _Ring(p))),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(clockText(c.rest), style: AppText.s(56, W.w8, ls: -1, h: 1, tabular: true)),
              const SizedBox(height: 6),
              Text(c.restPaused ? 'Paused' : 'of ${clockText(c.restMax)}', style: AppText.s(13, W.w6, color: AppColors.muted)),
            ]),
          ]),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 14, children: [
          round('−15', 'Take off 15 seconds', c.restLess),
          round('', c.restPaused ? 'Resume' : 'Pause', c.restToggle, icon: c.restPaused ? AppIcons.play : AppIcons.pause, dark: true, size: 68),
          round('+15', 'Add 15 seconds', () => c.restMore()),
        ]),
        Row(spacing: 8, children: [
          if (!c.ex[at.$1].restLocked) Expanded(child: CaButton('Edit', kind: CaBtnKind.out, icon: AppIcons.edit, onPressed: () {
            c.restShow(false);
            _restChange(c);
          })),
          Expanded(child: CaButton('Reset', kind: CaBtnKind.out, icon: AppIcons.restart, onPressed: c.restReset)),
          Expanded(child: CaButton('Skip', icon: AppIcons.next, onPressed: c.restSkip)),
        ]),
        _nextCard(c),
      ]),
    );
  }

  /// Rest sheet's Next up (Probid 26 Nov): a white card with the exercise number, its name and the set waiting.
  Widget _nextCard(WorkoutController c) {
    final n = c.nextCard;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Row(spacing: 12, children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: n == null ? AppColors.okBg : AppColors.accentSoft, borderRadius: BorderRadius.circular(10)),
          child: n == null
              ? AppIcon(AppIcons.check, size: 18, color: AppColors.okSolid, stroke: 2.6)
              : Text('${n.index + 1}', style: AppText.s(16, W.w8, color: AppColors.accentText)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Text('NEXT UP', style: AppText.s(10.5, W.w8, color: AppColors.muted, ls: .6)),
            CutText(n?.name ?? 'Finish the workout', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w8)),
            if (n != null)
              CutText('${n.unit} ${n.setNo} of ${n.setsN} · ${n.line}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w6, color: AppColors.text2)),
          ]),
        ),
      ]),
    );
  }

  // ─────────────────────────────── Congratulations (finish page, F)

  static const _quick = ['Felt easy today', 'Short on sleep', 'Had to slow down'];

  Widget _doneView(WorkoutController c, bool phone) {
    final coach = c.plan.coachFirst;
    // an edited / reopened workout shows its whole time and no "Nth workout" line: it is the same workout,
    // not a new one (phone test 23 Dec: "1:02" and "17th workout" after Edit workout)
    final total = c.finalSeconds + (c.reopened ? c.earlierSeconds : 0);
    final rest = math.min(c.restUsed, total), active = math.max(0, total - rest);
    final eff = c.effort;
    final effL = eff == 0 ? 'Tap a number' : '$eff of 10 · ${eff <= 3 ? 'easy' : eff <= 6 ? 'moderate' : eff <= 8 ? 'hard' : 'very hard'}';
    Widget card(List<Widget> kids, {double gap = 10}) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: kids),
        );
    Widget q(String t) => Text(t, style: AppText.s(15, W.w8));
    final n = c.reopened ? null : c.workoutNumber;
    final fmt = NumberFormat.decimalPattern('en_IN');
    // Simple finish page (Probid 30 Nov): a big tick, four numbers, each exercise's best set, then effort + note.
    Widget stat(String value, String label) => Expanded(
          child: Column(spacing: 2, children: [
            // a long volume ("12,130 lb") shrinks to fit instead of losing its unit on a phone
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: AppText.s(18, W.w8, tabular: true))),
            Text(label, style: AppText.s(11.5, W.w6, color: AppColors.muted)),
          ]),
        );
    Widget vline() => Container(width: 1, height: 28, color: AppColors.line);
    Widget sep() => Divider(height: 1, thickness: 1, color: AppColors.line);
    // Simpler finish page (Probid 26 Dec "thodi achi simple"): small tick + title, ONE summary card (numbers + best
    // sets), ONE "How did it go?" card (effort + note, small pill quick notes), then the two buttons.
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
        child: Column(spacing: 3, children: [
          Container(
            width: 52,
            height: 52,
            margin: const EdgeInsets.only(bottom: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.okSolid, shape: BoxShape.circle, boxShadow: [BoxShadow(color: AppColors.okBg, spreadRadius: 7)]),
            child: const AppIcon(AppIcons.check, size: 28, color: AppColors.onAccent, stroke: 3),
          ),
          Text('Workout complete', style: AppText.s(22, W.w8)),
          Text(
            c.partOf != null
                ? 'Remaining exercises of ${DateFormat('EEE, d MMM').format(c.forDate ?? c.date)} done'
                : n == null ? '${c.name} · ${DateFormat('EEE, d MMM').format(c.date)}' : 'That’s your ${_nth(n)} workout. Well done!',
            textAlign: TextAlign.center,
            style: AppText.s(13.5, W.w6, color: AppColors.text2),
          ),
        ]),
      ),
      card([
        Row(children: [
          stat(clockText(total), 'Time'),
          vline(),
          stat(c.volume > 0 ? '${fmt.format(U.wOf(c.volume).round())} ${U.w}' : '—', 'Volume'),
          vline(),
          stat('${c.setsDone}/${c.setsAll}', 'Sets'),
          vline(),
          stat('${c.prs}', c.prs == 1 ? 'PR' : 'PRs'),
        ]),
        if (total > 0)
          Text('Active ${clockText(active)} · Rest ${clockText(rest)}', textAlign: TextAlign.center, style: AppText.s(12, W.w5, color: AppColors.muted)),
        if (c.summary.isNotEmpty) ...[
          sep(),
          Row(children: [
            Expanded(child: Text(c.name, style: AppText.s(14.5, W.w8))),
            Text('Best set', style: AppText.s(12, W.w7, color: AppColors.muted)),
          ]),
          for (final r in c.summary)
            Row(spacing: 10, children: [
              Expanded(child: CutText(r.line, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w6, color: AppColors.text2))),
              Text(r.best, style: AppText.s(13.5, W.w7, tabular: true, color: AppColors.accentText)),
            ]),
        ],
      ], gap: 10),
      card([
        Row(children: [
          Expanded(child: q('How hard was it?')),
          Text(effL, style: AppText.s(12.5, W.w7, color: eff == 0 ? AppColors.muted : AppColors.text)),
        ]),
        Row(spacing: 4, children: [
          for (var n = 1; n <= 10; n++)
            Expanded(
              child: Semantics(
                button: true,
                selected: eff == n,
                label: 'Effort $n of 10',
                child: Hover(
                  onTap: c.sent
                      ? null
                      : () {
                          c.effort = n;
                          c.changed(save: false);
                        },
                  builder: (_, h, _) => Container(
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: eff == n ? AppColors.accent : (h ? AppColors.outlineHover : AppColors.white),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: eff == n ? AppColors.accent : AppColors.line),
                    ),
                    child: Text('$n', style: AppText.s(14, W.w8, color: eff == n ? AppColors.onAccent : AppColors.text)),
                  ),
                ),
              ),
            ),
        ]),
        Transform.translate(
          offset: const Offset(0, -5),
          child: Row(children: [
            Text('Easy', style: AppText.s(11.5, W.w6, color: AppColors.muted)),
            const Spacer(),
            Text('Max', style: AppText.s(11.5, W.w6, color: AppColors.muted)),
          ]),
        ),
        sep(),
        q('Note for $coach'),
        TextField(
          controller: _note,
          enabled: !c.sent,
          minLines: 2,
          maxLines: 5,
          maxLength: 500,
          onChanged: (v) {
            c.note = v;
            c.changed(save: false);
          },
          style: AppText.s(14, W.w6),
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            hintText: 'Add a note for $coach (optional)',
            hintStyle: AppText.s(14, W.w4, color: AppColors.muted),
            filled: true,
            fillColor: AppColors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.line)),
            disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.accent)),
          ),
        ),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in _quick)
            Hover(
              onTap: c.sent
                  ? null
                  : () {
                      _note.text = t;
                      c.note = t;
                      c.changed(save: false);
                    },
              builder: (_, h, _) {
                final on = c.note == t;
                return Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: on ? AppColors.text : (h ? AppColors.outlineHover : AppColors.white),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: on ? AppColors.text : AppColors.line),
                  ),
                  child: Center(widthFactor: 1, child: Text(t, style: AppText.s(12.5, W.w6, color: on ? AppColors.onInk : AppColors.text2))),
                );
              },
            ),
        ]),
      ], gap: 10),
      if (!c.sent)
        CaButton('Save and send to $coach', icon: AppIcons.send, onPressed: () => _send(c))
      else
        ChNote(
          icon: AppIcons.checkCircle,
          bg: AppColors.okBg,
          fg: AppColors.okText,
          child: Text('Sent to $coach. You will usually get a reply within a few hours.', style: AppText.s(13, W.w7, color: AppColors.okText)),
        ),
      CaButton('Back to home', kind: CaBtnKind.out, onPressed: () => _leave('/home')),
    ]);
    if (phone) return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), child: content);
    return CaWeb(
      web: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 28, 32, 72),
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: content)),
      ),
    );
  }

  static String _nth(int n) {
    final t = n % 100;
    final suf = (t >= 11 && t <= 13) ? 'th' : switch (n % 10) { 1 => 'st', 2 => 'nd', 3 => 'rd', _ => 'th' };
    return '$n$suf';
  }

  Future<void> _send(WorkoutController c) async {
    if (!await c.send()) {
      _toast('Pick how hard it was', sub: 'Tap a number from 1 to 10', kind: ToastKind.warn);
      return;
    }
    if (!c.sent) return; // saved offline: said by the controller
    _toast('Sent to ${c.plan.coachFirst}', sub: 'Effort ${c.effort} of 10${c.note.trim().isNotEmpty ? ' · with your note' : ''}', kind: ToastKind.ok);
  }
}

/// A number box on tablet and web (`TextField`): placeholder in grey, Enter ticks the set.
class _NumBox extends StatefulWidget {
  const _NumBox({super.key, required this.value, required this.hint, required this.decimal, required this.negative, required this.label, required this.onChanged, required this.onSubmit});
  final String value, hint, label;
  final bool decimal, negative;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  @override
  State<_NumBox> createState() => _NumBoxState();
}

class _NumBoxState extends State<_NumBox> {
  late final _c = TextEditingController(text: widget.value);
  final _f = FocusNode();

  @override
  void initState() {
    super.initState();
    _f.addListener(() {
      // cursor after the digits, not the value selected; a double click selects it all (Probid 5 Dec)
      if (_f.hasFocus) _c.selection = TextSelection.collapsed(offset: _c.text.length);
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(_NumBox old) {
    super.didUpdateWidget(old);
    // a value set from outside (Use last time, Undo, +/−) shows unless the client is typing in this box
    if (!_f.hasFocus && widget.value != _c.text) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pat = widget.decimal ? (widget.negative ? r'^-?\d{0,4}(\.\d{0,2})?$' : r'^\d{0,4}(\.\d{0,2})?$') : r'^\d{0,4}$';
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Colors.transparent));
    return SizedBox(
      height: 32,
      child: Semantics(
        label: widget.label,
        textField: true,
        child: TextField(
          controller: _c,
          focusNode: _f,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal, signed: widget.negative),
          inputFormatters: [_Keep(RegExp(pat))],
          textInputAction: TextInputAction.done,
          onChanged: widget.onChanged,
          onSubmitted: (_) => widget.onSubmit(),
          style: AppText.s(16, W.w5, tabular: true),
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.hint,
            hintStyle: AppText.s(16, W.w5, color: AppColors.valPh, tabular: true),
            filled: true,
            fillColor: _f.hasFocus ? AppColors.white : AppColors.logField,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            border: border,
            enabledBorder: border,
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: AppColors.accent, width: 1.5)),
          ),
        ),
      ),
    );
  }
}

/// Keeps the old text when a paste would not match the box's number pattern.
class _Keep extends TextInputFormatter {
  _Keep(this.re);
  final RegExp re;
  @override
  TextEditingValue formatEditUpdate(TextEditingValue a, TextEditingValue b) => re.hasMatch(b.text) ? b : a;
}

/// `cr-ring`: grey track and the blue arc of rest left.
class _Ring extends CustomPainter {
  _Ring(this.p);
  final double p;
  @override
  void paint(Canvas canvas, Size size) {
    final r = (size.width - 12) / 2;
    final c = size.center(Offset.zero);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = AppColors.track;
    canvas.drawCircle(c, r, track);
    if (p <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = AppColors.accent;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * p, false, arc);
  }

  @override
  bool shouldRepaint(_Ring old) => old.p != p;
}

/// Blinking text cursor for the logger's own number boxes.
class _Caret extends StatefulWidget {
  const _Caret();
  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (_, _) => Opacity(
          opacity: _a.value < .5 ? 1 : 0,
          child: Container(width: 2, height: 18, margin: const EdgeInsets.symmetric(horizontal: 1), color: AppColors.accent),
        ),
      );
}

/// Rest length: − 1:30 + in 15-second steps (0 = Off, up to 15:00), with quick picks (tracker G44/G45).
