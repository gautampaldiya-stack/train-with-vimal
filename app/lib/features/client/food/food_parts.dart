import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/util/input_rules.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/tooltip.dart';
import '../home/home_model.dart' show inNum;

/// Pieces of the Food and Log food boards (`fd-*`, `nv-*`, `fl-*`).

/// `fd-step` with a number you can also type: − and + move by [step]; tap the number to type it.
class NumStepper extends StatefulWidget {
  const NumStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.step = 1,
    this.min = 0,
    this.max = 99999,
    this.big = false,
    this.spread = false,
    this.btn = 34,
    this.decimals = true,
    this.name = 'amount',
  });
  final double value, step, min, max;
  final ValueChanged<double> onChanged;

  /// What the number shows when not typing ("60 g", "2 pieces", "210").
  final String Function(double) label;
  final bool big, spread, decimals;
  final double btn;
  final String name;

  @override
  State<NumStepper> createState() => _NumStepperState();
}

class _NumStepperState extends State<NumStepper> {
  final _t = TextEditingController();
  final _f = FocusNode();
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    _f.addListener(() {
      if (!_f.hasFocus && _typing) _commit();
    });
  }

  @override
  void dispose() {
    _t.dispose();
    _f.dispose();
    super.dispose();
  }

  String _plain(double v) => v == v.roundToDouble() ? '${v.round()}' : '${(v * 10).round() / 10}';

  void _edit() {
    _t.text = _plain(widget.value);
    _t.selection = TextSelection(baseOffset: 0, extentOffset: _t.text.length);
    setState(() => _typing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _f.requestFocus());
  }

  void _commit() {
    final v = double.tryParse(_t.text.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), ''));
    setState(() => _typing = false);
    if (v != null) widget.onChanged(v.clamp(widget.min, widget.max).toDouble());
  }

  void _move(int d) {
    if (_typing) _commit();
    final v = ((widget.value + d * widget.step) * 10).round() / 10;
    widget.onChanged(v.clamp(widget.min, widget.max).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final fs = widget.big ? 22.0 : (widget.spread ? 18.0 : 13.5);
    final style = AppText.s(fs, W.w8);
    final Widget number = _typing
        ? SizedBox(
            width: widget.big ? 120 : (widget.spread ? 64 : 74),
            child: TextField(
              controller: _t,
              focusNode: _f,
              textAlign: TextAlign.center,
              style: style,
              keyboardType: TextInputType.numberWithOptions(decimal: widget.decimals),
              inputFormatters: inputRules(TextInputType.numberWithOptions(decimal: widget.decimals)),
              cursorColor: AppColors.accent,
              onSubmitted: (_) => _commit(),
              // Every keystroke goes up too: tapping Save while still typing kept the old amount, because the box
              // only sent its number when it lost focus (decimals "not saved" in Edit portions, Probid A3).
              onChanged: (t) {
                final v = double.tryParse(t.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), ''));
                if (v != null && v > 0) widget.onChanged(v.clamp(widget.min, widget.max).toDouble());
              },
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                filled: true,
                fillColor: AppColors.white,
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.accent)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.accent, width: 1.5)),
              ),
            ),
          )
        : Semantics(
            button: true,
            label: 'Type the ${widget.name}',
            child: Hover(
              onTap: _edit,
              builder: (_, h, _) => Container(
                constraints: BoxConstraints(minWidth: widget.big ? 120 : (widget.spread ? 0 : 74)),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: h ? AppColors.accentSoft : null,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: CutText(
                  widget.label(widget.value),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ),
          );
    final r = widget.big ? 12.0 : 10.0;
    Widget b(AppIconData i, String tip, int d) => Semantics(
      button: true,
      label: tip,
      child: Hover(
        onTap: () => _move(d),
        builder: (_, h, _) => Container(
          width: widget.big ? 38 : widget.btn,
          height: widget.big ? 38 : widget.btn,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: h ? AppColors.outlineHover : (widget.spread ? AppColors.sub : AppColors.white),
            // round, no border, light grey (Quick add, Probid 19 Nov)
            borderRadius: BorderRadius.circular(widget.spread ? 99 : r),
            border: widget.spread ? null : Border.all(color: AppColors.line),
          ),
          child: AppIcon(i, size: widget.big ? 19 : 16, color: AppColors.text2),
        ),
      ),
    );
    return Row(
      mainAxisSize: widget.spread ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: widget.spread ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
      spacing: 4,
      children: [
        b(AppIcons.minus, 'Less', -1),
        if (widget.spread) Flexible(child: number) else number,
        b(AppIcons.plus, 'More', 1),
      ],
    );
  }
}

/// `fd-pill`: Logged (green) / Next (blue) / Skipped, Missed (amber) / To log, Planned (grey).
/// [small]: the per-food Eaten / Skipped tag on a meal's rows (Probid 2026-10-30: smaller than the meal's pill).
Widget fdPill(String t, {bool small = false}) {
  final (bg, fg) = switch (t) {
    'Logged' => (AppColors.okBg, AppColors.okText),
    'Next' => (AppColors.infoBg, AppColors.infoText),
    'Skipped' || 'Missed' => (AppColors.amberBg, AppColors.amberText),
    _ => (AppColors.sub, AppColors.text2),
  };
  return Container(
    height: small ? 18 : 22,
    padding: EdgeInsets.symmetric(horizontal: small ? 6 : 8),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
    child: Text(t, style: AppText.s(small ? 10 : 11.5, W.w7, color: fg)),
  );
}

/// `fd-tag`: Planned / Mine (grey) or Off-plan (amber).
Widget fdTag(String t, {bool amber = false}) => Container(
  height: 18,
  margin: const EdgeInsets.only(left: 6),
  padding: const EdgeInsets.symmetric(horizontal: 6),
  alignment: Alignment.center,
  decoration: BoxDecoration(color: amber ? AppColors.amberBg : AppColors.sub, borderRadius: BorderRadius.circular(5)),
  child: Text(t, style: AppText.s(10.5, W.w7, color: amber ? AppColors.amberText : AppColors.text2)),
);

/// `fd-kv`: label left, bold value right, lines between.
Widget fdKv(List<(String, String)> rows) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (final (i, (l, v)) in rows.indexed)
      Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          spacing: 12,
          children: [
            Text(l, style: AppText.s(13.5, W.w6, color: AppColors.muted)),
            Expanded(
              child: Text(v, textAlign: TextAlign.right, style: AppText.s(13.5, W.w7)),
            ),
          ],
        ),
      ),
  ],
);

/// `fd-cap`: grey caption.
Widget fdCap(String t, {TextAlign align = TextAlign.start}) => Text(t, textAlign: align, style: AppText.s(12.5, W.w4, color: AppColors.muted, h: 1.45));

/// `fd-mi`: a menu row in a sheet — icon tile, bold title, grey line, chevron.
class FdMenuItem extends StatelessWidget {
  const FdMenuItem({super.key, required this.icon, required this.title, required this.sub, required this.onTap, this.danger = false, this.first = false, this.chevron = true});
  final AppIconData icon;
  final String title, sub;
  final VoidCallback onTap;
  final bool danger, first, chevron;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Hover(
      onTap: onTap,
      builder: (_, h, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
        decoration: BoxDecoration(
          border: first ? null : const Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          spacing: 12,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: danger ? AppColors.badBg : AppColors.sub, borderRadius: BorderRadius.circular(10)),
              child: AppIcon(icon, size: 16, color: danger ? AppColors.badText : AppColors.text),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 1,
                children: [
                  Text(title, style: AppText.s(14, W.w7, color: danger ? AppColors.badText : (h ? AppColors.accentText : AppColors.text))),
                  Text(sub, style: AppText.s(12.5, W.w4, color: AppColors.muted)),
                ],
              ),
            ),
            if (chevron && !danger) const AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}

/// `fd-else`: dashed "+ Ate something else" / "Search any other food".
class FdElse extends StatelessWidget {
  const FdElse(this.label, {super.key, required this.icon, required this.onTap, this.small = false});
  final String label;
  final AppIconData icon;
  final VoidCallback onTap;
  final bool small;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Hover(
      onTap: onTap,
      builder: (_, h, _) => CustomPaint(
        foregroundPainter: _Dashed(h ? AppColors.accent : AppColors.tickRing),
        child: Container(
          height: small ? 38 : 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: h ? AppColors.white : null, borderRadius: BorderRadius.circular(12)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              AppIcon(icon, size: 16, color: h ? AppColors.accentText : AppColors.text2),
              Text(label, style: AppText.s(small ? 13 : 13.5, W.w7, color: h ? AppColors.accentText : AppColors.text2)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Dashed extends CustomPainter {
  _Dashed(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}

/// Round chips (`fl-try`, `fd-swf`, `fl-units`, `fl-why`).
class FdChip extends StatelessWidget {
  const FdChip(this.label, {super.key, required this.onTap, this.on = false, this.amber = false, this.height = 30});
  final String label;
  final VoidCallback onTap;
  final bool on, amber;
  final double height;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: Hover(
      onTap: onTap,
      builder: (_, h, _) {
        final (bg, line, fg) = on
            ? (amber ? (AppColors.amberBg, AppColors.amberLine, AppColors.amberDeep) : (AppColors.text, AppColors.text, AppColors.white))
            : (AppColors.white, h ? AppColors.accent : AppColors.line, h ? AppColors.accentText : AppColors.text2);
        return Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: height < 28 ? 10 : 12),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: Border.all(color: line)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Text(label, style: AppText.s(height < 28 ? 12 : 12.5, W.w6, color: fg))]),
        );
      },
    ),
  );
}

/// `fd-ptot`: a total line in a soft box.
/// kcal · Protein · Carbs · Fat as four plain columns between two lines (Log food's food sheet, a meal's food
/// sheet). Probid 2026-10-30: plain, no boxes.
Widget fdMacroBoxes(List<double> m) => Container(
  padding: const EdgeInsets.symmetric(vertical: 10),
  decoration: const BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: AppColors.line))),
  child: Row(children: [
    for (final (i, (l, v)) in [('kcal', inNum(m[0])), ('Protein', '${m[1].round()} g'), ('Carbs', '${m[2].round()} g'), ('Fat', '${m[3].round()} g')].indexed)
      Expanded(
        child: Container(
          decoration: BoxDecoration(border: i == 0 ? null : const Border(left: BorderSide(color: AppColors.line))),
          child: Column(children: [
            Text(v, style: AppText.s(15, W.w7)),
            Text(l, style: AppText.s(11.5, W.w5, color: AppColors.muted)),
          ]),
        ),
      ),
  ]),
);

/// The total under Edit portions: a plain line, "Total" over the numbers, the change on the right (Probid 2026-10-30:
/// simple, no coloured box).
Widget fdTotal(String left, String right) => Container(
  padding: const EdgeInsets.only(top: 10),
  decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
  child: Row(
    spacing: 8,
    children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
          Text('Total', style: AppText.s(12, W.w6, color: AppColors.muted)),
          Text(left, style: AppText.s(13.5, W.w7)),
        ]),
      ),
      Text(right, style: AppText.s(12.5, W.w6, color: AppColors.text2)),
    ],
  ),
);

/// A small outline button (`ca-btn out sm`) that fills its space.
Widget fdBtn(String label, VoidCallback onTap, {AppIconData? icon, CaBtnKind kind = CaBtnKind.out, AppIconData? trailing}) =>
    CaButton(label, kind: kind, small: true, icon: icon, trailingIcon: trailing, onPressed: onTap);

/// Other time: the time eaten as hour : minute boxes (1–12 and 00–59) and an AM / PM switch, no stepper (B11, Probid).
/// Calls [onChanged] only with a valid time on [value]'s day; owns its text boxes, so nothing is disposed early.
class FdTimeInput extends StatefulWidget {
  const FdTimeInput({super.key, required this.value, required this.onChanged, this.onValid});
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  /// false while a box is empty or out of range, so the sheet can turn its button off.
  final ValueChanged<bool>? onValid;

  @override
  State<FdTimeInput> createState() => _FdTimeInputState();
}

class _FdTimeInputState extends State<FdTimeInput> {
  late final _h = TextEditingController(), _m = TextEditingController();
  final _hf = FocusNode(), _mf = FocusNode();
  bool _pm = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    _show(widget.value);
    _hf.addListener(_blur);
    _mf.addListener(_blur);
  }

  @override
  void didUpdateWidget(FdTimeInput old) {
    super.didUpdateWidget(old);
    // a quick pick (Now, 30 min ago) changed the time: show it, unless it is what the boxes already say
    if (widget.value != _parsed()) _show(widget.value);
  }

  @override
  void dispose() {
    _h.dispose();
    _m.dispose();
    _hf.dispose();
    _mf.dispose();
    super.dispose();
  }

  void _show(DateTime t) {
    final h = t.hour % 12;
    _h.text = '${h == 0 ? 12 : h}';
    _m.text = t.minute.toString().padLeft(2, '0');
    _pm = t.hour >= 12;
    _err = null;
  }

  DateTime? _parsed() {
    final h = int.tryParse(_h.text), m = int.tryParse(_m.text);
    if (h == null || m == null || h < 1 || h > 12 || m > 59) return null;
    final v = widget.value;
    return DateTime(v.year, v.month, v.day, h % 12 + (_pm ? 12 : 0), m);
  }

  void _changed() {
    final h = int.tryParse(_h.text), m = int.tryParse(_m.text);
    setState(() => _err = h != null && (h < 1 || h > 12)
        ? 'Hour is 1 to 12'
        : (m != null && m > 59 ? 'Minutes are 00 to 59' : null));
    final t = _parsed();
    widget.onValid?.call(t != null);
    if (t != null && t != widget.value) widget.onChanged(t);
  }

  // leaving a box: an empty or wrong one goes back to the last good time, minutes show two digits
  void _blur() {
    if (_hf.hasFocus || _mf.hasFocus) return;
    if (_parsed() == null) {
      setState(() => _show(widget.value));
      widget.onValid?.call(true);
    } else if (_m.text.length == 1) {
      _m.text = _m.text.padLeft(2, '0');
    }
  }

  Widget _box(TextEditingController c, FocusNode f, String label, {ValueChanged<String>? onFull}) => SizedBox(
        width: 68,
        child: ListenableBuilder(
          listenable: f,
          builder: (context, _) => Container(
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _err != null ? AppColors.badText : (f.hasFocus ? AppColors.accent : AppColors.line2)),
              boxShadow: f.hasFocus ? const [BoxShadow(color: AppColors.accentSoft, spreadRadius: 3)] : null,
            ),
            child: Semantics(
              label: label,
              child: TextField(
                controller: c,
                focusNode: f,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                onTap: () => c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length),
                onChanged: (v) {
                  _changed();
                  if (v.length == 2) onFull?.call(v);
                },
                cursorColor: AppColors.accent,
                style: AppText.s(24, W.w8, tabular: true),
                decoration: InputDecoration.collapsed(hintText: label == 'Hour' ? 'hh' : 'mm', hintStyle: AppText.s(24, W.w6, color: AppColors.muted)),
              ),
            ),
          ),
        ),
      );

  Widget _ampm() => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(12)),
        child: Column(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
          for (final pm in [false, true])
            Semantics(
              button: true,
              selected: _pm == pm,
              child: Hover(
                onTap: () {
                  if (_pm == pm) return;
                  setState(() => _pm = pm);
                  _changed();
                },
                builder: (_, h, _) => Container(
                  width: 52,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _pm == pm ? AppColors.white : null,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: _pm == pm ? const [BoxShadow(color: AppColors.line, spreadRadius: 1)] : null,
                  ),
                  child: Text(pm ? 'PM' : 'AM', style: AppText.s(12, W.w8, color: _pm == pm ? AppColors.accentText : AppColors.muted)),
                ),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [
          _box(_h, _hf, 'Hour', onFull: (_) => _mf.requestFocus()),
          Text(':', style: AppText.s(24, W.w8)),
          _box(_m, _mf, 'Minute'),
          const SizedBox(width: 4),
          _ampm(),
        ]),
        if (_err != null) Text(_err!, textAlign: TextAlign.center, style: AppText.s(12.5, W.w6, color: AppColors.badText)),
      ]);
}

/// "P 25 g · C 40 g · F 8 g" under a food (Probid 30 Nov: every food shows its macros, not only kcal).
Widget fdMacros(num p, num c, num f) {
  String g(num v) => v >= 10 || v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
  return Text.rich(
    TextSpan(style: AppText.s(11.5, W.w5, color: AppColors.muted, tabular: true), children: [
      TextSpan(text: 'P ', style: AppText.s(11.5, W.w7, color: AppColors.accent)),
      TextSpan(text: '${g(p)} g   '),
      TextSpan(text: 'C ', style: AppText.s(11.5, W.w7, color: AppColors.nvCarbs)),
      TextSpan(text: '${g(c)} g   '),
      TextSpan(text: 'F ', style: AppText.s(11.5, W.w7, color: AppColors.nvFat)),
      TextSpan(text: '${g(f)} g'),
    ]),
  );
}
