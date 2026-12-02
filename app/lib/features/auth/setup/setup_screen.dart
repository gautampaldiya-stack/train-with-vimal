import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../app/units.dart';
import '../../../core/data/country_codes.dart' show phoneHint;
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/icons/option_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/util/input_rules.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/media.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../auth_frame.dart';
import 'setup_state.dart';
import '../../../core/widgets/country_picker.dart';
import '../../client/checkins/checkins_model.dart' show CkQ;
import '../../client/checkins/checkins_parts.dart' show CkDate, CkPhone, CkScaleAnswer;
import '../../../core/widgets/tooltip.dart';

/// Brand side panel (desktop) for every setup page.
BrandSteps setupBrand(BuildContext context, {int? current, bool fromDone = false}) {
  final st = SetupState.instance;
  return BrandSteps(
    titles: SetupState.titles,
    subs: SetupState.subs,
    done: st.done,
    current: current,
    coachFirst: Services.session.me?.coachFirst ?? 'your coach',
    onTap: (i) {
      final ft = st.firstTodo;
      if (st.done.contains(i) || i == ft) {
        context.go('/setup?step=$i${fromDone ? '&edit=1' : ''}');
      } else {
        showToast(context, 'Finish ${SetupState.titles[ft < 0 ? 0 : ft].toLowerCase()} first', sub: 'Steps go in order', kind: ToastKind.info);
      }
    },
  );
}

/// One setup step (`wl-onb`): the gym's coaching form, a few questions at a time (D-36). `/setup?step=0..8`,
/// `&edit=1` when opened from the summary. The questions (words, required marks, which are asked) come from
/// `me/onboarding/`, so an edit to the onboarding form shows here; extra questions the admin added are on the last step.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.step, this.edit = false});
  final int? step;
  final bool edit;
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final st = SetupState.instance;
  late int step = widget.step ?? 0;
  bool _busy = false;
  final _ctl = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    st.addListener(_changed);
    if (!st.loaded) {
      st.load().then((_) {
        if (!mounted) return;
        _sync();
        if (widget.step == null && st.firstTodo >= 0) setState(() => step = st.firstTodo);
      }).catchError((Object e) {
        if (mounted) showToast(context, 'Could not load your answers', sub: e is ApiError ? e.message : null, kind: ToastKind.err);
      });
    }
  }

  @override
  void didUpdateWidget(SetupScreen old) {
    super.didUpdateWidget(old);
    if (widget.step != null && widget.step != old.step) {
      step = widget.step!;
      _toTop();
    }
  }

  void _changed() => setState(() {});

  // Tracker K63/K65 (Probid): the page goes to the top of each new step, and a missed required answer is
  // scrolled to and focused. Each question sits under its own key so it can be found.
  final _top = GlobalKey();
  final _anchors = <String, GlobalKey>{};
  Widget _at(String key, Widget w) => KeyedSubtree(key: _anchors.putIfAbsent(key, GlobalKey.new), child: w);

  /// Questions are numbered 1, 2, 3… within the step (tracker K64).
  int _qn = 0;

  void _toTop() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _top.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
      });

  /// Scrolls to the first answer that needs a look and puts the cursor in it when it is a text box.
  void _toFirstError() => WidgetsBinding.instance.addPostFrameCallback((_) async {
        final key = st.errors.keys.where((k) => _anchors[k]?.currentContext != null).firstOrNull;
        final c = key == null ? null : _anchors[key]!.currentContext;
        if (c == null || !c.mounted) return;
        await Scrollable.ensureVisible(c, alignment: .15, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
        if (mounted) _boxFor(_ctl[key])?.requestFocus();
      });

  /// The focus of the text box bound to [ctl] on this page, if it has one.
  FocusNode? _boxFor(TextEditingController? ctl) {
    if (ctl == null) return null;
    FocusNode? found;
    void walk(Element e) {
      if (found != null) return;
      final w = e.widget;
      if (w is TextField && w.controller == ctl) {
        found = w.focusNode;
        return;
      }
      e.visitChildren(walk);
    }

    (context as Element).visitChildren(walk);
    return found;
  }

  @override
  void dispose() {
    st.removeListener(_changed);
    for (final c in [..._ctl.values, ..._others.values]) {
      c.dispose();
    }
    super.dispose();
  }

  String get coach => Services.session.me?.coachFirst ?? 'Your coach';

  String _text(String key) {
    final x = key.startsWith('q') && st.field(key) == null ? st.extraAnswers[key.substring(1)] : st.v[key];
    if (x == null) return '';
    if (x is num) return SetupState.num1(x);
    final f = st.field(key);
    if (f != null && f.kind == 'other' && f.isOption(x)) return '';
    return '$x';
  }

  /// The text box of a field (or `q<id>` for an extra question); typing writes the answer straight away.
  TextEditingController _c(String key) => _ctl.putIfAbsent(key, () {
        final c = TextEditingController(text: _text(key));
        c.addListener(() {
          if (key.startsWith('q') && st.field(key) == null) {
            st.extraAnswers[key.substring(1)] = c.text;
            st.errors.remove(key);
          } else if (st.v[key] is! String || st.v[key] != c.text) {
            final f = st.field(key);
            // An "Other" answer only takes the words while Other is picked.
            if (f != null && f.kind == 'other' && !st.otherOpen.contains(key)) return;
            st.v[key] = c.text;
            st.errors.remove(key);
          }
        });
        return c;
      });

  void _sync() {
    for (final e in _ctl.entries) {
      final t = _text(e.key);
      if (e.value.text != t) e.value.text = t;
    }
  }

  void _back() {
    if (widget.edit) return context.go('/setup/done');
    // An approved client came here from the Home / Check-ins card: back goes home, not to the approval wait.
    if (step == 0) {
      if (Services.session.me?.pending == true) return context.go('/pending');
      // Leaving on the first step: "You have completed X of Y questions" · Continue / Save, do it later.
      showLaterSheet(context, saveStep: step);
      return;
    }
    setState(() => step--);
    _toTop();
  }

  Future<void> _next() async {
    final bad = st.need(step);
    if (bad != null) {
      _toFirstError();
      return showToast(context, bad.$1, sub: bad.$2, kind: ToastKind.warn);
    }
    setState(() => _busy = true);
    try {
      await st.save(step);
      if (!mounted) return;
      if (widget.edit) {
        showToast(context, '${SetupState.titles[step]} saved', sub: '$coach sees the change right away', kind: ToastKind.ok);
        return context.go('/setup/done');
      }
      final nx = st.firstTodo;
      if (nx < 0) {
        showToast(context, 'Profile complete', sub: '$coach can now build your plan', kind: ToastKind.star);
        context.go('/setup/done');
      } else {
        setState(() => step = nx);
        _toTop();
      }
    } on ApiError catch (e) {
      if (mounted) showToast(context, e.offline ? 'You are offline' : 'Could not save', sub: e.offline ? 'Connect to the internet to save this step' : e.message, kind: ToastKind.err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = step == SetupState.count - 1;
    final nextT = widget.edit ? 'Save changes' : (last ? 'Finish' : 'Next');
    final hasBack = step > 0 && !widget.edit;
    // The phone's back button: the page's own Back, never closing the app (Probid 2026-11-04).
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AuthFrame(
      wide: true,
      brand: BrandKind.steps,
      steps: setupBrand(context, current: step, fromDone: widget.edit),
      foot: [
        Row(spacing: 8, children: [
          if (hasBack) SizedBox(width: 96, child: CaButton('Back', kind: CaBtnKind.out, onPressed: _back)),
          Expanded(child: CaButton(nextT, loading: _busy, onPressed: st.loaded && _agreed ? _next : null)),
        ]),
      ],
      children: [
        Row(key: _top, spacing: 10, children: [
          CaBackBtn(onTap: _back, tooltip: 'Back'),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text('STEP ${step + 1} OF ${SetupState.count}', style: AppText.s(11, W.w8, color: AppColors.accentText, ls: 0.88)),
              Text(SetupState.titles[step], style: AppText.s(17, W.w8)),
            ]),
          ),
          CaLink('Finish later', size: 13, onTap: () => showLaterSheet(context, saveStep: step)),
        ]),
        CaSegments(count: SetupState.count, isDone: st.done.contains, current: step),
        // the steps by name (Probid 30 Nov: "tabs kahi dikhte nahi"): done ones ticked, tap to go back to one
        if (!authSplit(context)) _StepTabs(current: step, onTap: _goStep),
        if (!st.loaded)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.accent))),
          )
        else
          ..._step(),
      ],
    ),
    );
  }

  /// The step with "I agree" can only be sent once the box is ticked (tracker K66); it turns on as soon as it is.
  bool get _agreed => st.fieldsOf(step).where((f) => f.kind == 'agree').every((f) => st.v[f.key] == true);

  void _goStep(int i) {
    if (i == step) return;
    final ft = st.firstTodo;
    if (widget.edit || st.done.contains(i) || i == ft) {
      context.go('/setup?step=$i${widget.edit ? '&edit=1' : ''}');
    } else {
      showToast(context, 'Finish ${SetupState.titles[ft < 0 ? 0 : ft].toLowerCase()} first', sub: 'Steps go in order', kind: ToastKind.info);
    }
  }

  // ─────────────────────────────── one step, field by field

  List<Widget> _step() {
    final fs = st.fieldsOf(step);
    final out = <Widget>[];
    _qn = 0;
    if (step == 5) out.add(const CaCaption('What you eat on a normal day. Write None if you skip a meal.'));
    if (step == 7) {
      out.add(CaHint('Measure in the morning, before you eat, in a resting state. Use a tape in ${U.inch ? 'inches' : 'cm'}.', icon: AppIcons.ruler));
    }
    for (var i = 0; i < fs.length; i++) {
      final f = fs[i];
      // Runs of numbers, measurements and photos sit in a grid.
      if (const ['num', 'measure', 'photo'].contains(f.kind)) {
        final run = <SetupField>[f];
        while (i + 1 < fs.length && fs[i + 1].kind == f.kind) {
          run.add(fs[++i]);
        }
        out.addAll(switch (f.kind) { 'photo' => _photos(run), 'measure' => _numbers(run, measure: true), _ => _numbers(run) });
        continue;
      }
      if (f.kind == 'agree') out.addAll(_extras());
      out.addAll(_one(f));
    }
    if (step == 8 && !st.asks('terms')) out.addAll(_extras());
    return out;
  }

  Widget _err(String key) {
    final e = st.errors[key];
    if (e == null) return const SizedBox.shrink();
    return Pull(
      top: 8,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
        const Padding(padding: EdgeInsets.only(top: 2), child: AppIcon(AppIcons.alert, size: 14, color: AppColors.badText)),
        Expanded(child: Text(e, style: AppText.s(12.5, W.w6, color: AppColors.badText, h: 1.4))),
      ]),
    );
  }

  /// Every question looks the same (Probid 30 Nov): its title (red * when required) and help on top, then the
  /// answer; every single pick is the same option cards, every multi pick the same cards with ticks.
  List<Widget> _one(SetupField f) {
    final q = _at(f.key, _Q(f.label, req: f.required, help: f.help, n: f.kind == 'agree' ? null : ++_qn));
    String? sub(String? x) => x == null || x.isEmpty ? null : x;
    switch (f.kind) {
      case 'goal':
        return [q, _goals(), _err(f.key)];
      case 'choice' || 'gender':
        return [
          q,
          _Options(
            items: [for (final o in f.options) (o.$2, sub(o.$3))],
            icons: [for (final o in f.options) f.icons[o.$1]],
            hints: [for (final o in f.options) f.hints[o.$1]],
            isOn: (i) => st.v[f.key] == f.options[i].$1,
            onTap: (i) => st.set(f.key, f.options[i].$1),
          ),
          _err(f.key),
        ];
      case 'other':
        final open = st.otherOpen.contains(f.key);
        final opts = [...f.options, ('\u0000other', f.other ?? 'Other', null)];
        return [
          q,
          if (f.key == 'diet_type')
            _diets(f)
          else
            _Options(
              items: [for (final o in opts) (o.$2, sub(o.$3))],
              icons: [for (final o in opts) f.icons[o.$1]],
              hints: [for (final o in opts) f.hints[o.$1]],
              isOn: (i) => opts[i].$1 == '\u0000other' ? open : !open && st.v[f.key] == opts[i].$1,
              onTap: (i) {
                if (opts[i].$1 == '\u0000other') {
                  st.otherOpen.add(f.key);
                  st.set(f.key, _c(f.key).text);
                } else {
                  st.otherOpen.remove(f.key);
                  st.set(f.key, opts[i].$1);
                }
              },
            ),
          if (open) _Input(controller: _c(f.key), hint: _otherHints[f.key] ?? 'Write your answer', maxLength: f.maxLen, autofocus: true),
          _err(f.key),
        ];
      case 'multi':
        final cur = [for (final e in (st.v[f.key] as List?) ?? const []) '$e'];
        return [
          q,
          _Options(
            multi: true,
            items: [for (final o in f.options) (o.$2, sub(o.$3))],
            icons: [for (final o in f.options) f.icons[o.$1]],
            hints: [for (final o in f.options) f.hints[o.$1]],
            isOn: (i) => cur.contains(f.options[i].$1),
            onTap: (i) {
              final n = f.options[i].$1;
              st.set(
                  f.key,
                  n == 'none'
                      ? (cur.contains('none') ? <String>[] : ['none'])
                      : (cur.contains(n) ? (List.of(cur)..remove(n)) : [...cur.where((e) => e != 'none'), n]));
            },
          ),
          if (f.key == 'conditions' && cur.contains('heart'))
            CaHint('With a heart condition, get your doctor’s OK before you start. $coach checks this before your first session.', icon: AppIcons.heart, tone: CaTone.amber),
          _err(f.key),
        ];
      case 'yesno' when f.key == 'doctor_ok':
        final heart = ((st.v['conditions'] as List?) ?? const []).contains('heart');
        return [
          CaCheckRow(
            on: st.v[f.key] == true,
            onTap: () => st.set(f.key, st.v[f.key] != true),
            title: f.label,
            sub: heart ? 'Needed with a heart condition' : 'Tick this if you have a heart, bone or joint condition',
          ),
          _err(f.key),
        ];
      case 'yesno':
        return [
          q,
          _Options(items: const [('Yes', null), ('No', null)], isOn: (i) => st.v[f.key] == (i == 0), onTap: (i) => st.set(f.key, i == 0)),
          _err(f.key),
        ];
      case 'int':
        final lo = (f.min ?? 1).round(), hi = (f.max ?? 7).round();
        final ns = [for (var n = lo; n <= hi; n++) n];
        return [
          q,
          _Options(
            columns: 4,
            items: [for (final n in ns) (n == 1 ? '1 day' : '$n days', null)],
            isOn: (i) => '${st.v[f.key]}' == '${ns[i]}',
            onTap: (i) => st.set(f.key, ns[i]),
          ),
          _err(f.key),
        ];
      case 'date':
        return [q, _DateInput(label: '', req: f.required, value: st.v[f.key] as String?, error: st.errors[f.key], onPick: (d) => st.set(f.key, d))];
      case 'phone':
        return [
          q,
          _Input(
            controller: _c(f.key),
            keyboard: TextInputType.phone,
            hint: st.phoneCc == '+91' ? '98765 43210' : phoneHint(st.phoneCc),
            error: st.errors[f.key],
            lead: _CountryCode(value: st.phoneCc, onPick: (cc) => setState(() => st.phoneCc = cc)),
          ),
        ];
      case 'agree':
        return [_terms(), CaCheckRow(on: st.v[f.key] == true, onTap: () => st.set(f.key, st.v[f.key] != true), title: st.agreeText.isEmpty ? f.label : st.agreeText), _err(f.key)];
      case 'long':
        return [q, _Input(controller: _c(f.key), lines: 3, maxLength: f.maxLen, hint: _hint(f)), _err(f.key)];
      default: // text
        return [q, _Input(controller: _c(f.key), maxLength: f.maxLen, hint: _hint(f), error: st.errors[f.key])];
    }
  }

  /// Placeholder of a field's box: an example answer, so the client sees the kind of answer wanted.
  String? _hint(SetupField f) {
    final h = f.unit == 'lb' ? const {'weight_kg': 'e.g. 160', 'target_weight_kg': 'e.g. 145'}[f.key] ?? _hints[f.key] : (f.unit == 'in' && f.key == 'height_cm' ? 'e.g. 67' : _hints[f.key]);
    if (h != null) return h;
    if (f.kind == 'measure') return 'e.g. 40';
    if (f.help.startsWith('For example:')) return 'e.g. ${f.help.substring(12).trim()}';
    if (f.help.startsWith('Write None')) return 'Write None if there is nothing';
    return f.kind == 'num' ? null : 'Write your answer';
  }

  Widget _goals() {
    final split = authSplit(context);
    const icons0 = [AppIcons.flame, AppIcons.dumbbell, AppIcons.bolt, AppIcons.swapAlt, AppIcons.heartPulse, AppIcons.calendarAlt];
    // the admin's order, words, icon and hint when the form sets them (M76), else the built-in ones
    final f = st.field('goal');
    final goals = [
      for (final o in (f?.options.isNotEmpty ?? false) ? f!.options : [for (final x in SetupState.goals) (x.$1, x.$2, null)])
        if (SetupState.goals.any((x) => x.$1 == o.$1))
          () {
            final i = SetupState.goals.indexWhere((x) => x.$1 == o.$1);
            final b = SetupState.goals[i];
            return (b.$1, o.$2, o.$3 ?? b.$3, f?.hints[b.$1] ?? b.$4, optionIcon(f?.icons[b.$1]) ?? icons0[i]);
          }(),
    ];
    final g = goals.where((x) => x.$1 == st.v['goal']).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      _Grid(columns: split ? 3 : 2, children: [
        for (var i = 0; i < goals.length; i++)
          _PickCard(
            check: true,
            on: st.v['goal'] == goals[i].$1,
            onTap: () => st.set('goal', goals[i].$1),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Builder(builder: (context) {
                final on = st.v['goal'] == goals[i].$1;
                return Container(
                  width: 32,
                  height: 32,
                  margin: const EdgeInsets.only(bottom: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: on ? AppColors.accent : AppColors.sub, borderRadius: BorderRadius.circular(9)),
                  child: AppIcon(goals[i].$5, size: 17, color: on ? AppColors.white : AppColors.text2),
                );
              }),
              Text(goals[i].$2, style: AppText.s(14, W.w8)),
              Text(goals[i].$3, style: AppText.s(12, W.w4, color: AppColors.muted)),
            ]),
          ),
      ]),
      if (g != null) CaHint(g.$4, icon: AppIcons.star),
    ]);
  }

  Widget _diets(SetupField f) {
    final split = authSplit(context);
    final open = st.otherOpen.contains(f.key);
    Widget card(String key, String title, String line, int? mark, bool on, VoidCallback onTap) => _PickCard(
          on: on,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          onTap: onTap,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
            if (mark != null) Padding(padding: const EdgeInsets.only(top: 1.5), child: _DietDot(mark)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.s(13.5, W.w8)),
                Text(line, style: AppText.s(11.5, W.w4, color: AppColors.muted)),
              ]),
            ),
          ]),
        );
    return _Grid(columns: split ? 3 : 2, children: [
      for (final o in f.options)
        card(o.$1, o.$2, SetupState.dietLines[o.$1] ?? '', SetupState.dietMarks[o.$1], !open && st.v[f.key] == o.$1, () {
          st.otherOpen.remove(f.key);
          st.set(f.key, o.$1);
        }),
      card('other', f.other ?? 'Other', 'Tell us in your words', null, open, () {
        st.otherOpen.add(f.key);
        st.set(f.key, _c(f.key).text);
      }),
    ]);
  }

  /// Weight, height, goal weight (and other numbers): boxes with the unit, 2 a row (3 on the web).
  List<Widget> _numbers(List<SetupField> run, {bool measure = false}) {
    final split = authSplit(context);
    String unit(SetupField f) => f.unit.isNotEmpty ? f.unit : (measure || f.key.endsWith('_cm') ? 'cm' : (f.key.endsWith('_kg') ? 'kg' : ''));
    // in kg, whatever unit the admin asks them in
    double? kgOf(String k) => (double.tryParse('${st.v[k] ?? ''}') ?? 0) == 0 ? null : double.parse('${st.v[k]}') * (st.field(k)?.factor ?? 1);
    final w = kgOf('weight_kg'), t = kgOf('target_weight_kg');
    final diff = w == null || t == null ? null : ((U.wOf(w) - U.wOf(t)) * 10).round() / 10;
    final pace = U.lb ? 1 : 0.5;
    final line = diff == null
        ? null
        : diff > 0
            ? 'Goal: lose ${SetupState.num1(diff)} ${U.w}. A safe pace is about $pace ${U.w} a week, so roughly ${(diff / pace).ceil()} weeks.'
            : diff < 0
                ? 'Goal: gain ${SetupState.num1(-diff)} ${U.w}. $coach plans a small surplus.'
                : 'Goal: keep your weight and change your shape.';
    return [
      if (measure) _Q('Current measurements', req: false, n: ++_qn, help: '${run.every((f) => f.unit == 'in') ? 'In inches' : (run.any((f) => f.unit == 'in') ? 'In the unit next to each box' : 'In cm')}. Same time of day each time you measure.'),
      _Grid(columns: split ? 3 : 2, children: [
        for (final f in run)
          _at(f.key, _Input(
            label: f.label,
            req: f.required,
            controller: _c(f.key),
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            trailing: unit(f),
            hint: _hint(f),
            error: st.errors[f.key],
          )),
      ]),
      if (!measure && run.any((f) => f.key == 'target_weight_kg') && line != null) CaHint(line, icon: AppIcons.target),
      if (!measure && run.any((f) => f.key == 'target_weight_kg' && f.help.isNotEmpty)) CaCaption(run.firstWhere((f) => f.key == 'target_weight_kg').help, pullUp: 8),
    ];
  }

  List<Widget> _photos(List<SetupField> run) => [
        _Q('Current photos', req: true, n: ++_qn,
            help: 'Men: please wear trunks. Women: shorts or gym trousers with a sports bra or tight t-shirt. It helps compare your progress later.'),
        _Grid(columns: 3, children: [
          for (final f in run)
            _at(f.key, _PhotoSlot(
              label: f.label,
              saved: st.photos[SetupState.poses[f.key]],
              picked: st.newPhotos[SetupState.poses[f.key]],
              bad: st.errors.containsKey(f.key),
              onPick: (data) {
                st.newPhotos[SetupState.poses[f.key]!] = data;
                st.errors.remove(f.key);
                st.changed();
              },
            )),
        ]),
        for (final f in run) _err(f.key),
        const CaCaption('Only you and your coach can see your photos.', icon: AppIcons.lock),
      ];

  Widget _terms() {
    final paras = st.terms.split('\n').where((l) => l.trim().isNotEmpty).toList();
    return Container(
      height: 260,
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
      child: Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
            for (final (i, p) in paras.indexed)
              Text(p,
                  style: i > 0 && !p.startsWith('•') && p.length < 60
                      ? AppText.s(13.5, W.w8, h: 1.45)
                      : AppText.s(13, W.w4, color: AppColors.text2, h: 1.5)),
          ]),
        ),
      ),
    );
  }

  /// Questions the admin added to the onboarding form (no profile field): asked here, kept with the answers. The
  /// same option cards as the profile questions (M76: one look per type), with the admin's subtitles, icons and
  /// hints; dates and phones like the profile's own.
  List<Widget> _extras() => [
        for (final q in st.shownExtra) ...[
          _at('q${q.id}', _Q(q.text, req: q.required, help: q.help, n: ++_qn)),
          ..._extraAnswer(q),
          _err('q${q.id}'),
        ],
      ];

  /// The "Other" box of an extra choice question: typing updates the "Other: …" answer.
  final _others = <String, TextEditingController>{};
  TextEditingController _other(SetupExtra q) => _others.putIfAbsent(q.id, () {
        final a = st.extraAnswers[q.id];
        final was = [for (final x in a is List ? a : [a]) '$x'].where((x) => x.toLowerCase().startsWith('other:')).firstOrNull;
        final c = TextEditingController(text: was?.substring(6).trim() ?? '');
        c.addListener(() {
          final cur = st.extraAnswers[q.id];
          final mine = 'Other: ${c.text.trim()}';
          bool isOther(Object? x) => '$x'.toLowerCase().startsWith('other:');
          if (cur is List) {
            st.extraAnswers[q.id] = [for (final x in cur) isOther(x) ? mine : x];
          } else if (isOther(cur)) {
            st.extraAnswers[q.id] = mine;
          }
        });
        return c;
      });

  List<Widget> _extraAnswer(SetupExtra q) {
    final a = st.extraAnswers[q.id];
    void put(Object? v) {
      st.extraAnswers[q.id] = v;
      st.errors.remove('q${q.id}');
      st.changed();
    }

    switch (q.type) {
      case 'single' || 'dropdown' || 'multiple':
        final multi = q.type == 'multiple';
        final picked = multi ? [for (final x in (a as List?) ?? const []) '$x'] : <String>[if (a != null) '$a'];
        final otherOn = picked.any((x) => x.toLowerCase().startsWith('other:'));
        final opts = [...q.options, if (q.allowOther) '\u0000other'];
        bool none(int i) => q.meta(i)['none'] == true;
        return [
          _Options(
            multi: multi,
            items: [for (final (i, o) in opts.indexed) (o == '\u0000other' ? 'Other' : ('${q.meta(i)['label'] ?? ''}'.trim().isEmpty ? o : '${q.meta(i)['label']}'.trim()), o == '\u0000other' ? null : q.meta(i)['sub'] as String?)],
            icons: [for (final (i, o) in opts.indexed) o == '\u0000other' || q.type == 'dropdown' ? null : q.meta(i)['icon'] as String?],
            hints: [for (final (i, o) in opts.indexed) o == '\u0000other' || q.type == 'dropdown' ? null : q.meta(i)['hint'] as String?],
            isOn: (i) => opts[i] == '\u0000other' ? otherOn : picked.contains(opts[i]),
            onTap: (i) {
              final o = opts[i];
              final val = o == '\u0000other' ? 'Other: ${_other(q).text.trim()}' : o;
              final on = o == '\u0000other' ? otherOn : picked.contains(o);
              if (!multi) return put(on ? null : val);
              final next = [...picked];
              if (on) {
                next.removeWhere((x) => o == '\u0000other' ? x.toLowerCase().startsWith('other:') : x == o);
              } else if (o != '\u0000other' && none(i)) {
                next
                  ..clear()
                  ..add(o);
              } else {
                next
                  ..removeWhere((x) => q.options.contains(x) && none(q.options.indexOf(x)))
                  ..add(val);
                final most = (q.settings['max_picks'] as num?)?.toInt();
                if (most != null && next.length > most) next.removeAt(0);
              }
              put(next.isEmpty ? null : next);
            },
          ),
          if (otherOn) _Input(controller: _other(q), hint: 'Write your answer', autofocus: true),
        ];
      case 'yes_no':
        return [_Options(items: const [('Yes', null), ('No', null)], isOn: (i) => a == (i == 0), onTap: (i) => put(i == 0))];
      case 'scale':
      case 'date':
        // the same widgets as the check-ins (Probid 30 Nov: no mismatch): own scales 1–10 / 0–10, date ranges
        final ck = CkQ({'id': 0, 'type': q.type, 'scale_labels': q.scale, 'settings': q.settings, 'allow_other': q.allowOther});
        return [
          if (q.type == 'scale') CkScaleAnswer(q: ck, value: a, onChanged: put, lg: true),
          if (q.type == 'date' && ck.isRange) CkDate(q: ck, value: a, onPick: put),
          if (q.type == 'date' && !ck.isRange) _DateInput(label: '', req: q.required, value: a as String?, error: st.errors['q${q.id}'], onPick: put),
        ];
      case 'phone':
        // the same phone box as the check-ins: any country, the coach's code to start (Probid 1 Dec)
        return [CkPhone(q: CkQ({'id': 0, 'type': 'phone', 'settings': q.settings}), value: a, onChanged: put)];
      case 'number':
        return [
          _Input(
            controller: _c('q${q.id}'),
            keyboard: TextInputType.numberWithOptions(decimal: q.settings['decimals'] != false),
            hint: 'e.g. 3',
            trailing: q.settings['unit'] as String?,
          ),
        ];
      default:
        return [_Input(controller: _c('q${q.id}'), lines: q.type == 'long' ? 3 : 1, hint: 'Write your answer')];
    }
  }
}

/// Example answers shown as placeholders in the setup boxes.
const _hints = <String, String>{
  'goal_detail': 'e.g. a wedding in March, lose belly fat',
  'weight_kg': 'e.g. 72.5',
  'height_cm': 'e.g. 170',
  'target_weight_kg': 'e.g. 65',
  'current_exercise': 'e.g. walking 30 min, 3 days a week',
  'health_notes': 'e.g. lower back pain when I bend, or None',
  'past_injuries': 'e.g. ankle sprain in 2022, or None',
  'surgeries': 'e.g. knee surgery in 2019, or None',
  'addictions': 'e.g. alcohol on weekends, or None',
  'digestive_issues': 'e.g. bloating after milk, or None',
  'stresses': 'e.g. work deadlines, poor sleep, family',
  'common_foods': 'e.g. roti, dal, rice, tea with sugar',
  'meal_breakfast': 'e.g. 2 parathas with curd and tea',
  'meal_mid_morning': 'e.g. 1 apple, or None',
  'meal_lunch': 'e.g. 3 roti, dal, sabzi and salad',
  'meal_pre_workout': 'e.g. 1 banana and black coffee, or None',
  'meal_post_workout': 'e.g. whey shake, or None',
  'meal_evening': 'e.g. tea and 2 biscuits',
  'meal_dinner': 'e.g. rice, dal and chicken curry',
  'supplements_detail': 'e.g. whey protein daily after workout, for protein',
  'supplement_brands': 'e.g. Optimum Nutrition, MuscleBlaze',
  'medicines_detail': 'e.g. thyroid tablet every morning, for 2 years',
  'onboarding_note': 'e.g. I travel every second week',
  'measure_neck': 'e.g. 36',
  'measure_bicep_l': 'e.g. 32',
  'measure_bicep_r': 'e.g. 32',
  'measure_chest': 'e.g. 96',
  'measure_abdomen': 'e.g. 88',
  'measure_waist': 'e.g. 84',
  'measure_hips': 'e.g. 98',
  'measure_thigh_l': 'e.g. 56',
  'measure_thigh_r': 'e.g. 56',
  'measure_calf_l': 'e.g. 37',
  'measure_calf_r': 'e.g. 37',
};

/// Placeholders of the "Other" box that opens under a pick.
const _otherHints = <String, String>{
  'enrolled_for': 'e.g. 4 months',
  'workout_place': 'e.g. my building’s gym',
  'workout_time': 'e.g. 6:30 am, before work',
  'diet_type': 'e.g. pescatarian, Jain',
  'food_allergies': 'Which foods? e.g. peanuts, prawns',
  'smoking': 'How many a day? e.g. 5',
  'open_to_supplements': 'Tell us more',
};

/// `wl-seg` (twv.css): a grey track of 2–3 tiles, a bold 13 px title over an 11 px grey line; the picked tile is
/// white with a soft ring and its title turns blue. Taller tiles and a clear picked state (Gautam, round 3).
/// `wl-q` with a red mark on required questions and the form's help line.
class _Q extends StatelessWidget {
  const _Q(this.title, {required this.req, this.help = '', this.n});
  final String title, help;
  final bool req;

  /// Its number in the step (1, 2, 3…), in front of the title.
  final int? n;
  @override
  Widget build(BuildContext context) => Pull(
        bottom: 4,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
          Text.rich(TextSpan(children: [
            if (n != null) TextSpan(text: '$n. ', style: AppText.s(15.5, W.w8, color: AppColors.accentText)),
            TextSpan(text: title),
            if (req) TextSpan(text: ' *', style: AppText.s(15.5, W.w8, color: AppColors.badText)),
          ]), style: AppText.s(15.5, W.w8)),
          if (help.isNotEmpty) Text(help, style: AppText.s(12.5, W.w4, color: AppColors.muted)),
        ]),
      );
}

/// `wl-fld` + `wl-in`: the setup input — one line (44 high) or a few lines — with the field label, a red mark on
/// required ones, a unit or "+91" and the error line. Typing follows the app's input rules (digits, decimals…).
class _Input extends StatefulWidget {
  const _Input({required this.controller, this.label, this.req = false, this.hint, this.error, this.keyboard, this.trailing, this.lines = 1, this.maxLength, this.autofocus = false, this.lead});
  final TextEditingController controller;

  /// A widget in front of the text (the country code picker).
  final Widget? lead;
  final String? label, hint, error, trailing;
  final bool req, autofocus;
  final TextInputType? keyboard;
  final int lines;
  final int? maxLength;

  @override
  State<_Input> createState() => _InputState();
}

class _InputState extends State<_Input> {
  final _focus = FocusNode();
  bool _hover = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bad = widget.error != null;
    final focused = _focus.hasFocus;
    final border = bad ? AppColors.badText : (focused || _hover ? AppColors.accent : AppColors.line2);
    final multi = widget.lines > 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 5, children: [
      if (widget.label != null)
        Text.rich(
          TextSpan(text: widget.label, children: [if (widget.req) TextSpan(text: ' *', style: AppText.s(12.5, W.w7, color: AppColors.badText))]),
          style: AppText.s(12.5, W.w7, color: AppColors.text2),
        ),
      MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        cursor: SystemMouseCursors.text,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: BoxConstraints(minHeight: multi ? 88 : 44),
          padding: EdgeInsets.fromLTRB(12, multi ? 10 : 0, widget.trailing == null ? 12 : 10, multi ? 10 : 0),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border),
            boxShadow: bad
                ? const [BoxShadow(color: AppColors.badBg, spreadRadius: 3)]
                : focused
                    ? const [BoxShadow(color: AppColors.accentSoft, spreadRadius: 3)]
                    : null,
          ),
          child: Row(crossAxisAlignment: multi ? CrossAxisAlignment.start : CrossAxisAlignment.center, spacing: 8, children: [
            ?widget.lead,
            Expanded(
              child: SizedBox(
                height: multi ? null : 44,
                child: Center(
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focus,
                    autofocus: widget.autofocus,
                    keyboardType: multi ? TextInputType.multiline : widget.keyboard,
                    minLines: widget.lines,
                    maxLines: multi ? 8 : 1,
                    inputFormatters: [...inputRules(widget.keyboard), if (widget.maxLength != null) LengthLimitingTextInputFormatter(widget.maxLength)],
                    cursorColor: AppColors.accent,
                    style: AppText.s(14.5, W.w6, h: multi ? 1.45 : null),
                    decoration: InputDecoration.collapsed(hintText: widget.hint, hintStyle: AppText.s(14.5, W.w4, color: AppColors.muted)),
                  ),
                ),
              ),
            ),
            if (widget.trailing != null) Text(widget.trailing!, style: AppText.s(13, W.w6, color: AppColors.muted)),
          ]),
        ),
      ),
      if (bad)
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
          const Padding(padding: EdgeInsets.only(top: 2), child: AppIcon(AppIcons.alert, size: 14, color: AppColors.badText)),
          Expanded(child: Text(widget.error!, style: AppText.s(12.5, W.w6, color: AppColors.badText, h: 1.4))),
        ]),
    ]);
  }
}

/// Date of birth: a box like the inputs that opens the date picker (dates are picked, not typed); the age shows.
class _DateInput extends StatelessWidget {
  const _DateInput({required this.label, required this.req, required this.value, required this.onPick, this.error});
  final String label;
  final bool req;
  final String? value, error;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(value ?? '');
    final bad = error != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 5, children: [
      if (label.isNotEmpty)
        Text.rich(
          TextSpan(text: label, children: [if (req) TextSpan(text: ' *', style: AppText.s(12.5, W.w7, color: AppColors.badText))]),
          style: AppText.s(12.5, W.w7, color: AppColors.text2),
        ),
      Hover(
        onTap: () async {
          final now = DateTime.now();
          final v = await showDatePicker(
            context: context,
            initialDate: d ?? DateTime(now.year - 25, now.month, 1),
            firstDate: DateTime(now.year - 100),
            lastDate: DateTime(now.year - 10, now.month, now.day),
            initialEntryMode: DatePickerEntryMode.calendarOnly,
          );
          if (v != null) onPick(DateFormat('yyyy-MM-dd').format(v));
        },
        builder: (_, h, _) => Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: bad ? AppColors.badText : (h ? AppColors.accent : AppColors.line2)),
            boxShadow: bad ? const [BoxShadow(color: AppColors.badBg, spreadRadius: 3)] : null,
          ),
          child: Row(spacing: 8, children: [
            Expanded(
              child: Text(d == null ? 'Pick your date of birth' : SetupState.dobLine(value),
                  style: AppText.s(14.5, d == null ? W.w5 : W.w6, color: d == null ? AppColors.muted : AppColors.text)),
            ),
            const AppIcon(AppIcons.calendar, size: 17, color: AppColors.muted),
          ]),
        ),
      ),
      if (bad)
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
          const Padding(padding: EdgeInsets.only(top: 2), child: AppIcon(AppIcons.alert, size: 14, color: AppColors.badText)),
          Expanded(child: Text(error!, style: AppText.s(12.5, W.w6, color: AppColors.badText, h: 1.4))),
        ]),
    ]);
  }
}

/// One start photo (front / right side / back): tap to take or choose it; a picked or saved photo shows with Change.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({required this.label, required this.saved, required this.picked, required this.bad, required this.onPick});
  final String label;
  final String? saved, picked;
  final bool bad;
  final ValueChanged<String> onPick;

  Future<void> _pick(BuildContext context, bool camera) async {
    try {
      final x = await ImagePicker().pickImage(source: camera ? ImageSource.camera : ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (x == null) return;
      final b = await x.readAsBytes();
      if (b.length > 10 * 1024 * 1024) {
        if (context.mounted) showToast(context, 'This photo is too big', sub: 'Photos can be up to 10 MB', kind: ToastKind.warn);
        return;
      }
      final mime = (x.mimeType ?? '').startsWith('image/') ? x.mimeType! : (x.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
      onPick('data:$mime;base64,${base64Encode(b)}');
    } catch (_) {
      if (context.mounted) showToast(context, 'Could not open the photos', sub: 'Allow photo access for the app in your phone settings', kind: ToastKind.warn);
    }
  }

  void _choose(BuildContext context) {
    if (!context.isPhone) {
      _pick(context, false);
      return;
    }
    showActionSheet(context, [
      MenuEntry('Take photo', icon: AppIcons.camera, onTap: () => _pick(context, true)),
      MenuEntry('Choose from photos', icon: AppIcons.photo, onTap: () => _pick(context, false)),
    ], title: label);
  }

  @override
  Widget build(BuildContext context) {
    final has = picked != null || saved != null;
    return Hover(
      onTap: () => _choose(context),
      builder: (_, h, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: has ? AppColors.sub : (h ? AppColors.pickBg : AppColors.white),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: bad ? AppColors.badText : (h ? AppColors.accent : AppColors.line2)),
            ),
            child: picked != null
                ? Image.memory(base64Decode(picked!.split(',').last), fit: BoxFit.cover)
                : saved != null
                    ? NetImage(saved!, fit: BoxFit.cover)
                    : Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [
                        const AppIcon(AppIcons.camera, size: 22, color: AppColors.muted),
                        Text('Add', style: AppText.s(12.5, W.w7, color: AppColors.text2)),
                      ]),
          ),
        ),
        Row(children: [
          Expanded(child: CutText(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w7))),
          if (has) Text('Change', style: AppText.s(12, W.w7, color: AppColors.accentText)),
        ]),
      ]),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          for (var j = i; j < i + columns; j++) Expanded(child: j < children.length ? children[j] : const SizedBox()),
        ]),
      ));
    }
    return Column(spacing: 8, children: rows);
  }
}

/// `wl-goal` / `wl-dt`: selectable card with a blue ring when picked.
class _PickCard extends StatelessWidget {
  const _PickCard({required this.on, required this.onTap, required this.child, this.check = false, this.padding = const EdgeInsets.all(12)});
  final bool on, check;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: on,
        button: true,
        child: Hover(
          onTap: onTap,
          builder: (_, h, _) => AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: padding,
            decoration: BoxDecoration(
              color: on ? AppColors.pickBg : AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? AppColors.accent : (h ? AppColors.line2 : AppColors.line)),
              boxShadow: on ? const [BoxShadow(color: AppColors.accentSoft, spreadRadius: 3)] : null,
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              child,
              if (check)
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? AppColors.accent : null,
                      border: Border.all(color: on ? AppColors.accent : AppColors.line2, width: 1.5),
                    ),
                    child: on ? const AppIcon(AppIcons.check, size: 12, color: AppColors.white, stroke: 3) : null,
                  ),
                ),
            ]),
          ),
        ),
      );
}

/// Veg / egg / non-veg mark (`wl-dot`).
class _DietDot extends StatelessWidget {
  const _DietDot(this.kind);
  final int kind; // 0 green, 1 amber, 2 red
  @override
  Widget build(BuildContext context) {
    final c = [AppColors.vegGreen, AppColors.eggAmber, AppColors.meatRed][kind];
    return Container(
      width: 14,
      height: 14,
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), border: Border.all(color: c, width: 1.5)),
      child: kind == 2
          ? CustomPaint(size: const Size(8, 7), painter: _Tri(c))
          : Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
    );
  }
}

class _Tri extends CustomPainter {
  _Tri(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(
        Path()
          ..moveTo(s.width / 2, 0)
          ..lineTo(s.width, s.height)
          ..lineTo(0, s.height)
          ..close(),
        Paint()..color = c,
      );
  @override
  bool shouldRepaint(_Tri old) => old.c != c;
}

/// "Finish setup later?" — remind Tonight / Tomorrow / In 3 days / Off, then Save & leave.
/// [saveStep]: the step on screen; it is saved first when its answers are complete (board `lt.save`).
Future<void> showLaterSheet(BuildContext context, {int? saveStep}) {
  final st = SetupState.instance;
  final pick = ValueNotifier(st.remind ?? 'tomorrow');
  final busy = ValueNotifier(false);
  final coach = Services.session.me?.coachFirst ?? 'Your coach';
  Future<void> save(BuildContext ctx) async {
    busy.value = true;
    try {
      if (saveStep != null && !st.done.contains(saveStep) && st.need(saveStep, mark: false) == null) await st.save(saveStep);
      await st.saveAndLeave(pick.value);
      if (!ctx.mounted) return;
      Navigator.of(ctx).pop();
      showToast(context, 'Progress saved', sub: pick.value == 'off' ? 'No reminder set' : st.remindLine, kind: ToastKind.ok);
      if (context.mounted) context.go('/setup/checklist');
    } on ApiError catch (e) {
      busy.value = false;
      showToast(context, 'Could not save', sub: e.message, kind: ToastKind.err);
    }
  }

  return showAppSheet<void>(
    context,
    title: 'Finish setup later?',
    sub: 'You have completed ${st.filledCount} of ${st.totalCount} questions. Your answers so far are saved.',
    footerStretch: true,
    // `ca-sf`: Keep going / Save & leave.
    footer: (ctx) => [
      Row(spacing: 8, children: [
        Expanded(child: CaButton('Continue', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop())),
        Expanded(
          child: ValueListenableBuilder(valueListenable: busy, builder: (_, b, _) => CaButton('Save, do it later', loading: b, onPressed: () => save(ctx))),
        ),
      ]),
    ],
    // Sheet body: Remind me (8 under it), the chips, then the caption 10 below.
    builder: (ctx) => ValueListenableBuilder(
      valueListenable: pick,
      builder: (_, p, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        const CaQuestion('Remind me', pull: 2),
        CaChips<(String, String, String)>(
          options: SetupState.remindChoices,
          label: (x) => x.$2,
          isOn: (x) => x.$1 == p,
          onTap: (x) => pick.value = x.$1,
        ),
        CaCaption('$coach can’t build your plan until setup is done. $coach can see that it is not finished yet.'),
      ]),
    ),
  );
}


/// The answer cards of a question (Probid 30 Nov: one design for every pick): a radio dot (or a tick box for
/// [multi]), the option and its line. Two a row when the options are short, one a row when they have a line.
class _Options extends StatelessWidget {
  const _Options({required this.items, required this.isOn, required this.onTap, this.multi = false, this.columns, this.icons, this.hints});
  final List<(String, String?)> items;

  /// The admin's icon name and the hint shown once picked, per item (M76).
  final List<String?>? icons, hints;
  final bool Function(int) isOn;
  final ValueChanged<int> onTap;
  final bool multi;
  final int? columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) {
        const gap = 8.0;
        final long = items.any((x) => x.$2 != null) || items.any((x) => x.$1.length > 22) || (hints?.any((h) => h != null) ?? false);
        final cols = columns ?? (long ? 1 : (b.maxWidth >= 520 ? 3 : 2));
        final w = (b.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (var i = 0; i < items.length; i++)
            SizedBox(
              width: w,
              child: Semantics(
                button: true,
                selected: isOn(i),
                child: Hover(
                  onTap: () => onTap(i),
                  builder: (_, h, _) {
                    final on = isOn(i);
                    final mark = multi
                        ? Container(
                            width: 18,
                            height: 18,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: on ? AppColors.accent : AppColors.white,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: on ? AppColors.accent : AppColors.line2, width: 1.4),
                            ),
                            child: on ? const AppIcon(AppIcons.check, size: 12, color: AppColors.white, stroke: 3) : null,
                          )
                        : Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(color: AppColors.white, shape: BoxShape.circle, border: Border.all(color: on ? AppColors.accent : AppColors.line2, width: on ? 5 : 1.4)),
                          );
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: EdgeInsets.symmetric(horizontal: columns != null && columns! >= 4 ? 8 : 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: on ? AppColors.pickBg : AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: on ? AppColors.accent : (h ? AppColors.lineHover : AppColors.line2), width: on ? 1.4 : 1),
                      ),
                      child: Row(spacing: columns != null && columns! >= 4 ? 6 : 10, children: [
                        if (columns == null || columns! < 4) mark,
                        if (optionIcon(icons?.elementAtOrNull(i)) != null)
                          Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: on ? AppColors.accentSoft : AppColors.sub, borderRadius: BorderRadius.circular(9)),
                            child: AppIcon(optionIcon(icons![i])!, size: 16, color: on ? AppColors.accentText : AppColors.text2),
                          ),
                        Expanded(
                          child: Column(crossAxisAlignment: columns != null && columns! >= 4 ? CrossAxisAlignment.center : CrossAxisAlignment.start, spacing: 1, children: [
                            Text(items[i].$1, textAlign: columns != null && columns! >= 4 ? TextAlign.center : TextAlign.start, style: AppText.s(13.5, W.w7, color: on ? AppColors.accentText : AppColors.text)),
                            if (items[i].$2 != null) Text(items[i].$2!, style: AppText.s(12.5, W.w4, color: AppColors.text2, h: 1.35)),
                            if (on && hints?.elementAtOrNull(i) != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 5, children: [
                                  const Padding(padding: EdgeInsets.only(top: 2), child: AppIcon(AppIcons.info, size: 13, color: AppColors.accentText)),
                                  Expanded(child: Text(hints![i]!, style: AppText.s(12, W.w5, color: AppColors.accentText, h: 1.4))),
                                ]),
                              ),
                          ]),
                        ),
                      ]),
                    );
                  },
                ),
              ),
            ),
        ]);
      });
}

/// The steps by name on a phone, in a row you can scroll; the current one is blue, done ones have a tick.
class _StepTabs extends StatefulWidget {
  const _StepTabs({required this.current, required this.onTap});
  final int current;
  final ValueChanged<int> onTap;
  @override
  State<_StepTabs> createState() => _StepTabsState();
}

class _StepTabsState extends State<_StepTabs> {
  final _keys = List.generate(SetupState.count, (_) => GlobalKey());

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _keys[widget.current].currentContext;
        if (c != null) Scrollable.ensureVisible(c, alignment: .5, duration: const Duration(milliseconds: 220));
      });

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(_StepTabs old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _show();
  }

  @override
  Widget build(BuildContext context) {
    final st = SetupState.instance;
    return Pull(
      top: 4,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(spacing: 6, children: [
          for (var i = 0; i < SetupState.count; i++)
            Hover(
              key: _keys[i],
              onTap: () => widget.onTap(i),
              builder: (_, h, _) {
                final on = i == widget.current, done = st.done.contains(i);
                return Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: on ? AppColors.accentSoft : (h ? AppColors.outlineHover : AppColors.white),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: on ? AppColors.accentRing : AppColors.line),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                    if (done && !on)
                      const AppIcon(AppIcons.checkCircle, size: 14, color: AppColors.okText)
                    else
                      Text('${i + 1}', style: AppText.s(12, W.w8, color: on ? AppColors.accentText : AppColors.muted)),
                    Text(SetupState.shorts[i], style: AppText.s(12.5, on ? W.w8 : W.w6, color: on ? AppColors.accentText : AppColors.text2)),
                  ]),
                );
              },
            ),
        ]),
      ),
    );
  }
}

/// Country code in front of the mobile number (Probid 30 Nov): +91 by default, the client picks theirs.
class _CountryCode extends StatelessWidget {
  const _CountryCode({required this.value, required this.onPick});
  final String value;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Builder(
        builder: (anchor) => Hover(
          onTap: () async {
            final got = await showCountryPicker(anchor, current: value);
            if (got != null) onPick(got);
          },
          builder: (_, h, _) => Container(
            height: 44,
            padding: const EdgeInsets.only(right: 8),
            decoration: const BoxDecoration(border: Border(right: BorderSide(color: AppColors.line))),
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 3, children: [
              Text(value, style: AppText.s(14.5, W.w7, color: h ? AppColors.accentText : AppColors.text)),
              const AppIcon(AppIcons.chevronDown, size: 14, color: AppColors.muted),
            ]),
          ),
        ),
      );
}
