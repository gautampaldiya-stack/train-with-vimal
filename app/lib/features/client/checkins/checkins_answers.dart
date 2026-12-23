import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/tabs.dart';
import '../progress/progress_model.dart' show pxAmt, pxDm;
import '../progress/progress_parts.dart' show MeasureField;
import 'checkins_model.dart';
import 'checkins_parts.dart';
import '../../../app/units.dart';

/// One answer widget per question type, shared by every place a client fills a form (survey forms, weekly check-in)
/// and the coach's Preview, so they always look the same (Probid 1 Dec: "koi mismatch na rahe").

/// A number answer: − / + with the number in the middle (the coach's default), or a plain box when the coach chose
/// Field. Quick pick chips around her last answer when the coach turned them on. [under] goes under the stepper
/// (e.g. the weekly "−0.4 kg since last week").
class CkNumberAnswer extends StatefulWidget {
  const CkNumberAnswer({super.key, required this.q, required this.value, required this.onChanged, this.under, this.compare, this.note});
  final CkQ q;

  /// Small pill under the number, e.g. "+0.5 kg since last week" (same look as the daily weight).
  final String? note;
  final Object? value;
  final ValueChanged<double?> onChanged;
  final Widget? under;

  /// "5 kg to lose" when this number is compared with another one.
  final String? compare;
  @override
  State<CkNumberAnswer> createState() => _CkNumberAnswerState();
}

class _CkNumberAnswerState extends State<CkNumberAnswer> {
  late final _t = TextEditingController(text: _text(widget.value));

  static double? _n(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.trim().replaceAll(',', '.'));
  String _text(Object? v) {
    final n = _n(v);
    if (n == null) return '';
    return n == n.roundToDouble() ? '${n.round()}' : '$n';
  }

  /// A value set from outside (a Steps question filled from the habit after the page opened, D-128) shows in the
  /// box; typing never fights it, as the typed number is the value. Set after the frame: no change during build.
  @override
  void didUpdateWidget(covariant CkNumberAnswer old) {
    super.didUpdateWidget(old);
    if (_n(widget.value) == _n(_t.text)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _n(widget.value) == _n(_t.text)) return;
      _t.text = _text(widget.value);
    });
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  String _f(double n) {
    final s = widget.q.step;
    if (!widget.q.decimals || (n == n.roundToDouble() && s == s.roundToDouble())) return '${n.round()}';
    return n.toStringAsFixed(s < .1 ? 2 : 1);
  }

  Widget? _quick(double? now) {
    final q = widget.q, l = q.last;
    if (!q.quick || l == null) return null;
    final s = q.quickStep;
    final vals = [for (var i = -2; i <= 2; i++) ((l + i * s) * 100).round() / 100]
        .where((n) => (q.min == null || n >= q.min!) && (q.max == null || n <= q.max!))
        .toList();
    return CkTry(lead: 'Last ${_f(l)}', items: [for (final n in vals) _f(n)], onPick: (t) {
      _t.text = t;
      widget.onChanged(double.parse(t));
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final v = _n(widget.value);
    final compare = widget.compare == null ? null : Text(widget.compare!, style: AppText.s(12.5, W.w7, color: AppColors.accentText));
    if (q.asField) {
      final range = [if (q.min != null) 'from ${_f(q.min!)}', if (q.max != null) 'up to ${_f(q.max!)}'].join(' ');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Row(spacing: 8, children: [
          Expanded(
            child: CkInput(
              controller: _t,
              hint: range.isEmpty ? 'Type a number' : 'Type a number, $range',
              keyboard: TextInputType.numberWithOptions(decimal: q.decimals),
              // whole numbers: digits only; max digits: no more can be typed (found in the 22 Dec type test,
              // "12.5" could be typed and failed only on Send)
              formatters: [
                if (!q.decimals) FilteringTextInputFormatter.digitsOnly,
                if (q.digits != null) LengthLimitingTextInputFormatter(q.digits!),
              ],
              onChanged: () => widget.onChanged(_n(_t.text)),
            ),
          ),
          if (q.unitLabel != null) Text(q.unitLabel!, style: AppText.s(13.5, W.w7, color: AppColors.muted)),
        ]),
        ?compare,
        ?_quick(v),
      ]);
    }
    // No − / + any more (Probid 22 Dec), so nothing is filled in for her: an empty box (grey hint = her last
    // number) until she types, and a "Same as last time" chip. A shown default that was not an answer kept Next
    // greyed out with "30.0 kg" on screen (found while testing every question type).
    final l = q.last;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      CkStepper(
        value: v == null ? '' : _f(v),
        hint: l != null ? _f(l) : (q.decimals ? '0.0' : '0'),
        suffix: q.unitLabel,
        decimal: q.decimals,
        onType: (n) => widget.onChanged(n),
        note: widget.note,
        under: widget.under,
      ),
      if (compare != null) Center(child: compare),
      if (v == null && l != null && !q.quick)
        Center(child: CkTry(items: ['Same as last time, ${_f(l)}'], onPick: (_) => widget.onChanged(l))),
      ?_quick(v ?? l),
    ]);
  }
}

/// A short / long text answer with the coach's suggestion chips under it (none = no chips, Probid 2026-10-31).
class CkTextAnswer extends StatelessWidget {
  const CkTextAnswer({super.key, required this.q, required this.controller, required this.onChanged});
  final CkQ q;
  final TextEditingController controller;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
    CkInput(
      controller: controller,
      hint: q.suggestions.isEmpty ? 'Type your answer' : 'Type your answer, or tap a suggestion below',
      area: q.type == 'long',
      onChanged: onChanged,
    ),
    if (q.suggestions.isNotEmpty)
      CkTry(
        lead: 'Tap to add',
        items: q.suggestions,
        onPick: (s) {
          final n = controller.text.trim();
          controller.text = n.isNotEmpty && !n.contains(s) ? '$n. $s' : (n.contains(s) ? n : s);
          onChanged();
        },
      ),
  ]);
}

/// Body measurements: a cm / inch switch (the client picks, Probid 30 Nov) and a tile per measurement with its last
/// value. The answer is {key: number, '_unit': 'in'|'cm'}. [extra] builds what goes under the tiles from the numbers
/// so far and the unit (the weekly body-fat estimate).
class CkMeasuresAnswer extends StatelessWidget {
  const CkMeasuresAnswer({super.key, required this.q, required this.value, required this.onChanged, this.extra});
  final CkQ q;
  final Object? value;
  final ValueChanged<Map<String, dynamic>?> onChanged;
  final Widget? Function(Map<String, dynamic> got, String unit)? extra;

  /// A measurement row shown in the client's unit: its last value converted too.
  static Map<String, dynamic> inUnit(Map<String, dynamic> m, String unit) {
    final from = '${m['unit']}';
    if ((from != 'cm' && from != 'in') || from == unit) return m;
    final last = (m['last'] as num?)?.toDouble();
    return {...m, 'unit': unit, if (last != null) 'last': ((unit == 'in' ? last / 2.54 : last * 2.54) * 10).round() / 10};
  }

  @override
  Widget build(BuildContext context) {
    final all = ((value as Map?) ?? const {}).cast<String, dynamic>();
    final lengths = [for (final m in q.measures) if ('${m['unit']}' == 'cm' || '${m['unit']}' == 'in') m];
    // starts in the client's own length unit (More → Units & preferences, D-105)
    final unit = '${all['_unit'] ?? (U.inch || (lengths.isNotEmpty && lengths.every((m) => m['unit'] == 'in')) ? 'in' : 'cm')}';
    final got = {for (final e in all.entries) if (e.key != '_unit') e.key: e.value};
    void put(String k, double? n) {
      final next = {...got};
      n == null ? next.remove(k) : next[k] = n;
      onChanged(next.isEmpty ? null : {...next, '_unit': unit});
    }

    void switchTo(String u) {
      if (u == unit) return;
      final f = u == 'in' ? 1 / 2.54 : 2.54;
      final next = <String, dynamic>{
        for (final e in got.entries)
          e.key: lengths.any((m) => m['key'] == e.key) ? (((e.value as num) * f) * 10).round() / 10 : e.value,
      };
      onChanged({...next, '_unit': u});
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      if (lengths.isNotEmpty)
        Row(children: [
          Expanded(child: Text('Measure in', style: AppText.s(12.5, W.w6, color: AppColors.muted))),
          SegmentedTabs<String>(items: const [TabItem('cm', 'cm'), TabItem('in', 'inch')], value: unit, onChanged: switchTo),
        ]),
      // two tiles a row (three when wide): name, the number, and the last one or the change (Probid 30 Nov)
      LayoutBuilder(builder: (_, b) {
        const gap = 10.0;
        final cols = b.maxWidth >= 520 ? 3 : 2;
        final w = (b.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final m in q.measures) SizedBox(width: w, child: _tile(inUnit(m, unit), got, put)),
        ]);
      }),
      ?extra?.call(got, unit),
      Text(
        got.isEmpty ? 'Fill only the ones you measured; skip the rest.' : '${got.length} of ${q.measures.length} measured · they also go on your Progress page',
        style: AppText.s(12, W.w6, color: got.isEmpty ? AppColors.muted : AppColors.okText),
      ),
    ]);
  }

  Widget _tile(Map<String, dynamic> m, Map<String, dynamic> got, void Function(String, double?) put) {
    final k = '${m['key']}', unit = '${m['unit']}';
    final last = (m['last'] as num?)?.toDouble();
    final lastOn = m['last_date'] == null ? null : DateTime.tryParse('${m['last_date']}');
    final now = (got[k] as num?)?.toDouble();
    final on = now != null;
    final diff = on && last != null ? now - last : null;
    final String foot;
    Color footInk = AppColors.muted;
    if (diff != null) {
      foot = diff.abs() < .05 ? 'Same as last time' : '${diff > 0 ? '+' : '−'}${pxAmt(diff.abs(), unit)} since ${lastOn == null ? 'last time' : pxDm(lastOn)}';
      footInk = AppColors.text2;
    } else if (on) {
      foot = 'First time';
    } else {
      foot = last == null ? 'Not measured yet' : 'Last ${pxAmt(last, unit)}${lastOn == null ? '' : ' · ${pxDm(lastOn)}'}';
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: on ? AppColors.okBg : AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? AppColors.okText.withValues(alpha: .35) : AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        Row(spacing: 6, children: [
          Expanded(
            child: Text('${m['label']}${m['required'] == true ? ' *' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w7)),
          ),
          if (on) AppIcon(AppIcons.checkCircle, size: 15, color: AppColors.okText),
        ]),
        // a plain number box (E29); empty = not measured this week
        MeasureField(value: now, hint: last, unit: unit, name: '${m['label']}', width: double.infinity, onChanged: (n) => put(k, n)),
        Text(foot, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w5, color: footInk)),
      ]),
    );
  }
}
