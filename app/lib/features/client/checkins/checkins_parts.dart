import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/icons/option_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/data/country_codes.dart';
import '../../../core/widgets/country_picker.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/photo_viewer.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tooltip.dart';
import 'checkins_model.dart';

/// Pieces of the Check-ins boards (`ck-*`), shared by the list, the two forms and the sheet.

/// `ck-q`: a question card — bold title, grey (or blue once answered) label on the right.
class CkQCard extends StatelessWidget {
  const CkQCard({
    super.key,
    required this.title,
    required this.label,
    this.got = false,
    this.sub = '',
    required this.children,
    this.after = const [],
    this.flat = false,
  });
  final String title, label;

  /// The admin's description / subtitle of the question (builder → "Description / subtitle").
  final String sub;
  final bool got;
  final List<Widget> children;

  /// Its follow-ups, inside the card under the answer (D-128).
  final List<Widget> after;

  /// A follow-up itself: no card of its own, it sits in its question's card ([CkFollowUp] look).
  final bool flat;
  @override
  Widget build(BuildContext context) => flat
      ? CkFollowUp.plain(title: title, sub: sub, label: label, got: got, children: children)
      : Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 8,
          children: [
            Expanded(child: Text(title, style: AppText.s(14, W.w8))),
            Text(label, style: AppText.s(12, got ? W.w7 : W.w6, color: got ? AppColors.accentText : AppColors.muted)),
          ],
        ),
        if (sub.isNotEmpty) Transform.translate(offset: const Offset(0, -6), child: Text(sub, style: AppText.s(12.5, W.w4, color: AppColors.muted, h: 1.4))),
        ...children,
        ...after,
      ],
    ),
  );
}

/// A follow-up inside its question's card (D-128): "Why is it below 80%?" under a low rating, "How many
/// minutes?" under a ticked option, a Yes / No's follow-up. No popup and no card of its own: an accent line on
/// the left, the question, then its answer. It opens with a short fade as soon as the answer asks it.
class CkFollowUp extends StatelessWidget {
  CkFollowUp({super.key, required CkQ q, required this.children, this.got = false})
      : title = q.text,
        sub = q.help,
        label = q.required ? 'Required' : 'Optional';
  const CkFollowUp.plain({super.key, required this.title, this.sub = '', required this.label, this.got = false, required this.children});
  final String title, sub, label;
  final bool got;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * -6), child: child)),
    child: Container(
      padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
      decoration: BoxDecoration(border: Border(left: BorderSide(color: AppColors.accent, width: 2))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 8,
            children: [
              Expanded(child: Text(title, style: AppText.s(13.5, W.w7, h: 1.3))),
              Text(label, style: AppText.s(11.5, got ? W.w7 : W.w6, color: label == 'Required' && !got ? AppColors.badText : (got ? AppColors.accentText : AppColors.muted))),
            ],
          ),
          if (sub.isNotEmpty) Text(sub, style: AppText.s(12, W.w4, color: AppColors.muted, h: 1.4)),
          ...children,
        ],
      ),
    ),
  );
}

/// `ck-scale`: five buttons, number over a word.
class CkScale extends StatelessWidget {
  const CkScale({super.key, required this.labels, required this.value, required this.onPick, this.lg = false, this.from = 1});
  final List<String> labels; // one per point
  final int? value;
  final ValueChanged<int> onPick;
  final bool lg;

  /// The first point: 1, or 0 on a 0–10 scale (Probid 30 Nov: own scales). The points are [labels].length.
  final int from;
  @override
  Widget build(BuildContext context) {
    final web = CaWeb.of(context);
    final n = labels.length;
    final wide = n > 5; // 1–10 / 0–10: smaller boxes, the end words under the row
    final ends = wide && (labels.first.isNotEmpty || labels.last.isNotEmpty);
    final row = Row(
      spacing: wide ? 3 : 5,
      children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == from + i,
              label: '${from + i} ${labels[i]}',
              child: Hover(
                onTap: () => onPick(from + i),
                builder: (_, h, _) {
                  final on = value == from + i;
                  return Container(
                    padding: wide
                        ? const EdgeInsets.symmetric(vertical: 10)
                        : (lg ? const EdgeInsets.fromLTRB(2, 12, 2, 10) : (web ? const EdgeInsets.fromLTRB(4, 10, 4, 9) : const EdgeInsets.fromLTRB(2, 7, 2, 6))),
                    decoration: BoxDecoration(
                      color: on ? AppColors.accent : AppColors.white,
                      borderRadius: BorderRadius.circular(wide ? 8 : 10),
                      border: Border.all(color: on ? AppColors.accent : (h ? AppColors.lineHover : AppColors.line)),
                    ),
                    child: Column(
                      spacing: lg ? 3 : 1,
                      children: [
                        Text('${from + i}', style: AppText.s(wide ? 14 : (lg ? 20 : 15), W.w8, color: on ? AppColors.onAccent : AppColors.text, h: 1.2)),
                        if (!wide)
                          CutText(
                            labels[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.s(lg ? 10.5 : (web ? 11 : 10), W.w6, color: on ? AppColors.onAccent.withValues(alpha: .85) : AppColors.muted),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
    if (!ends) return row;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      row,
      Row(children: [
        Expanded(child: Text(labels.first, style: AppText.s(11.5, W.w6, color: AppColors.muted))),
        Expanded(child: Text(labels.last, textAlign: TextAlign.right, style: AppText.s(11.5, W.w6, color: AppColors.muted))),
      ]),
    ]);
  }
}

/// A scale question's answer (Probid 1 Dec): the number row, and when the coach allows it an "Other" row where the
/// client writes their own answer (sent as "Other: …"). One widget for check-ins, preview and onboarding.
class CkScaleAnswer extends StatefulWidget {
  const CkScaleAnswer({super.key, required this.q, required this.value, required this.onChanged, this.lg = false});
  final CkQ q;
  final Object? value;
  final ValueChanged<Object?> onChanged;
  final bool lg;
  @override
  State<CkScaleAnswer> createState() => _CkScaleAnswerState();
}

class _CkScaleAnswerState extends State<CkScaleAnswer> {
  late final _t = TextEditingController(text: _isOther ? '${widget.value}'.replaceFirst(RegExp(r'^[Oo]ther:\s*'), '') : '');
  late bool _other = _isOther;

  bool get _isOther => '${widget.value ?? ''}'.toLowerCase().startsWith('other:');

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      CkScale(
        labels: q.labels,
        from: q.scaleFrom,
        value: _other ? null : q.scaleOf(widget.value),
        lg: widget.lg,
        onPick: (n) {
          setState(() => _other = false);
          widget.onChanged(n);
        },
      ),
      if (q.allowOther) ...[
        CkOpt('Other', sub: 'None of these: write your own', on: _other, onTap: () {
          setState(() => _other = !_other);
          widget.onChanged(_other && _t.text.trim().isNotEmpty ? 'Other: ${_t.text.trim()}' : null);
        }),
        if (_other)
          CkInput(
            controller: _t,
            hint: 'Write your answer',
            autofocus: _t.text.isEmpty,
            onChanged: () => widget.onChanged(_t.text.trim().isEmpty ? null : 'Other: ${_t.text.trim()}'),
          ),
      ],
    ]);
  }
}

/// `ch-qs ck-sl`: a grid of choice pills of equal width (sleep hours and every plain choice question, Probid 5 Dec:
/// never a long list). Short labels go 4 a row on the phone / 7 on the web, longer ones 3, 2 or 1 a row so the text
/// fits on one or two lines. [labels] shows another text than the stored option; [isOn] for multiple choice.
class CkChoiceGrid extends StatelessWidget {
  const CkChoiceGrid({super.key, required this.options, required this.value, required this.onPick, this.labels, this.isOn});
  final List<String> options;
  final String? value;
  final ValueChanged<String> onPick;
  final String Function(String)? labels;
  final bool Function(String)? isOn;

  /// How many pills a row: by the longest label.
  static int perRow(List<String> labels, {required bool web}) {
    final n = labels.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    final per = n <= 6 ? (web ? 7 : 4) : n <= 10 ? (web ? 5 : 3) : n <= 32 ? (web ? 3 : 2) : 1;
    return per.clamp(1, labels.isEmpty ? 1 : labels.length);
  }

  @override
  Widget build(BuildContext context) {
    final lab = labels ?? (String o) => o;
    final per = perRow([for (final o in options) lab(o)], web: CaWeb.of(context));
    final rows = <List<String>>[];
    for (var i = 0; i < options.length; i += per) {
      rows.add(options.sublist(i, (i + per).clamp(0, options.length)));
    }
    return Column(
      spacing: 6,
      children: [
        for (final r in rows)
          IntrinsicHeight(child: Row(
            spacing: 6,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < per; i++)
                Expanded(
                  child: i >= r.length
                      ? const SizedBox()
                      : Semantics(
                          button: true,
                          selected: isOn?.call(r[i]) ?? value == r[i],
                          child: Hover(
                            onTap: () => onPick(r[i]),
                            builder: (_, h, _) {
                              final on = isOn?.call(r[i]) ?? value == r[i];
                              return Container(
                                constraints: const BoxConstraints(minHeight: 38),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: on ? AppColors.text : (h ? AppColors.outlineHover : AppColors.white),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: on ? AppColors.text : AppColors.line),
                                ),
                                child: Text(lab(r[i]), maxLines: 2, textAlign: TextAlign.center, style: AppText.s(13.5, W.w7, h: 1.25, color: on ? AppColors.onInk : AppColors.text)),
                              );
                            },
                          ),
                        ),
                ),
            ],
          )),
      ],
    );
  }
}

/// A number question's big value (no − / +, Probid 22 Dec). With [onType] she types it (Probid 2026-10-31):
/// [value] is the plain number, [suffix] ("kg") sits beside it.
class CkStepper extends StatefulWidget {
  const CkStepper({super.key, required this.value, this.under, this.onType, this.suffix, this.note, this.hint, this.decimal = true});
  final String value;

  /// False: a whole-number question, only digits can be typed (Probid 23 Dec).
  final bool decimal;

  /// Grey text while [value] is empty.
  final String? hint;
  final String? note;
  final Widget? under;
  final ValueChanged<double?>? onType;
  final String? suffix;
  @override
  State<CkStepper> createState() => _CkStepperState();
}

class _CkStepperState extends State<CkStepper> {
  late final _t = TextEditingController(text: widget.value);
  final _f = FocusNode();

  @override
  void didUpdateWidget(CkStepper old) {
    super.didUpdateWidget(old);
    // − / + and quick picks change the number; while she types, her text stays as it is.
    if (!_f.hasFocus && _t.text != widget.value) _t.text = widget.value;
  }

  @override
  void dispose() {
    _t.dispose();
    _f.dispose();
    super.dispose();
  }

  /// Big typed number with the unit beside it and a thin accent line under it (Probid 22 Dec: "ache se acha",
  /// no − / + buttons). Tap the number to type. [note]: a small pill under it, e.g. "−0.1 kg since Sun".
  @override
  Widget build(BuildContext context) => Column(
    spacing: 10,
    children: [
      // no grey box behind the number (Probid 13 Dec: no text in grey boxes)
      // no − / + buttons: the number is typed (Probid 22 Dec: "yee to rakho hi mat")
      Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Center(child: _number())),
      if (widget.note != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
            AppIcon(AppIcons.scale, size: 13, color: AppColors.accentText),
            Text(widget.note!, style: AppText.s(12, W.w7, color: AppColors.accentText, tabular: true)),
          ]),
        ),
      ?widget.under,
    ],
  );

  Widget _number() {
    final big = AppText.s(32, W.w8, tabular: true);
    final unit = widget.suffix == null ? null : Text(widget.suffix!, style: AppText.s(14, W.w7, color: AppColors.muted));
    if (widget.onType == null) {
      return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, spacing: 5, children: [
        Text(widget.value, style: big),
        ?unit,
      ]);
    }
    // the box is as wide as the number, so the unit sits right next to it
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 170),
      child: Column(mainAxisSize: MainAxisSize.min, spacing: 2, children: [
        Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, spacing: 5, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, maxWidth: 120),
            child: IntrinsicWidth(child: TextField(
              controller: _t,
              focusNode: _f,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
              inputFormatters: [if (!widget.decimal) FilteringTextInputFormatter.digitsOnly],
              style: big,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: widget.hint,
                hintStyle: AppText.s(32, W.w8, color: AppColors.muted.withValues(alpha: .4), tabular: true),
              ),
              onChanged: (t) => widget.onType!(double.tryParse(t.trim().replaceAll(',', '.'))),
            )),
          ),
          ?unit,
        ]),
        // thin line under the number: says "tap to type" without a box
        ListenableBuilder(
          listenable: _f,
          builder: (_, _) => AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 2,
            width: _f.hasFocus ? 110 : 64,
            decoration: BoxDecoration(color: _f.hasFocus ? AppColors.accent : AppColors.line2, borderRadius: BorderRadius.circular(2)),
          ),
        ),
      ]),
    );
  }
}

/// `fl-try`: small round suggestion chips, with an optional grey lead word.
class CkTry extends StatelessWidget {
  const CkTry({super.key, this.lead, required this.items, required this.onPick});
  final String? lead;
  final List<String> items;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      if (lead != null) Text(lead!, style: AppText.s(12, W.w6, color: AppColors.muted)),
      for (final t in items)
        Hover(
          onTap: () => onPick(t),
          builder: (_, h, _) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: h ? AppColors.accent : AppColors.line),
            ),
            child: Text(t, style: AppText.s(12, W.w6, color: h ? AppColors.accentText : AppColors.text2)),
          ),
        ),
    ],
  );
}

/// `fl-in ck-in`: the note / answer box (taller with [area]).
class CkInput extends StatelessWidget {
  const CkInput({super.key, required this.controller, required this.hint, this.area = false, this.onChanged, this.keyboard, this.autofocus = false, this.formatters});

  /// What can be typed (a whole-number question takes digits only, up to its max digits).
  final List<TextInputFormatter>? formatters;
  final TextEditingController controller;
  final String hint;
  final bool area;

  /// Takes the cursor when it appears (the scale's "Other" box).
  final bool autofocus;
  final VoidCallback? onChanged;

  /// A number answer: the number keyboard, one line.
  final TextInputType? keyboard;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Container(
      constraints: BoxConstraints(minHeight: area ? 76 : 40),
      padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: area ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        spacing: 6,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              keyboardType: keyboard,
              inputFormatters: formatters,
              minLines: area ? 3 : 1,
              maxLines: area ? 6 : (keyboard != null ? 1 : 3),
              maxLength: area ? 3000 : 200,
              onChanged: (_) => onChanged?.call(),
              style: AppText.s(13.5, W.w6, h: 1.4),
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                border: InputBorder.none,
                hintText: hint,
                hintStyle: AppText.s(13.5, W.w5, color: AppColors.muted, h: 1.4),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: area ? 7 : 0),
              child: Semantics(
                label: area ? 'Clear answer' : 'Clear note',
                button: true,
                child: Hover(
                  onTap: () {
                    controller.clear();
                    onChanged?.call();
                  },
                  builder: (_, h, _) => Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: h ? AppColors.line : AppColors.sub, borderRadius: BorderRadius.circular(10)),
                    child: AppIcon(AppIcons.close, size: 14, color: AppColors.text2),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// `ck-auto` / `ck-wait`: blue note with an icon.
Widget ckInfo(String text, {AppIconData icon = AppIcons.info}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(10)),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: AppIcon(icon, size: 16, color: AppColors.infoText),
      ),
      Expanded(
        child: Text(text, style: AppText.s(12.5, W.w5, color: AppColors.infoText, h: 1.45)),
      ),
    ],
  ),
);

/// `ch-prog ck-bar`: thin blue progress line.
class CkBar extends StatelessWidget {
  const CkBar(this.ratio, {super.key, this.height = 5});
  final double ratio;
  final double height;
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: AppColors.barTrack, borderRadius: BorderRadius.circular(6)),
    child: Align(
      alignment: Alignment.centerLeft,
      child: AnimatedFractionallySizedBox(
        duration: const Duration(milliseconds: 200),
        widthFactor: ratio.clamp(0.0, 1.0),
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(6)),
        ),
      ),
    ),
  );
}

/// `fl-top`: back button, big title, grey line (forms).
class CkTop extends StatelessWidget {
  const CkTop({super.key, required this.title, required this.sub, required this.onBack, this.backLabel = 'Back to check-ins'});
  final String title, sub, backLabel;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    final web = CaWeb.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        spacing: 10,
        children: [
          CaBackBtn(tooltip: backLabel, onTap: onBack),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.s(web ? 24 : 20, W.w8, ls: web ? -.24 : -.2, h: 1.2)),
                Text(sub, style: AppText.s(12, W.w6, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A form page: the top bar and progress stay put, the questions scroll under them.
class CkPage extends StatelessWidget {
  const CkPage({super.key, required this.web, required this.header, required this.children});
  final bool web;
  final List<Widget> header, children;
  @override
  Widget build(BuildContext context) {
    final x = web ? 32.0 : 16.0;
    Widget center(Widget w) => Center(
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: web ? caNarrowW : double.infinity), child: w),
    );
    return CaWeb(
      web: web,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(x, web ? 32 : 8, x, 12),
            child: center(Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: header)),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(x, 0, x, web ? 72 : 24),
              child: center(Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: children)),
            ),
          ),
        ],
      ),
    );
  }
}

/// `ck-done`: the green tick card after sending. A long question goes above its answer; [photos] show as
/// small pictures that open full size.
class CkDone extends StatelessWidget {
  const CkDone({super.key, required this.title, required this.sub, required this.rows, required this.buttons, this.photos = const []});
  final String title, sub;
  final List<(String, String)> rows;
  final List<(String, String)> photos;
  final Widget buttons;
  @override
  Widget build(BuildContext context) {
    Widget sec(String t) => Padding(
      padding: const EdgeInsets.only(top: 4, left: 2),
      child: Text(t.toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.muted, ls: 0.5)),
    );
    Widget box(Widget child) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: child,
    );
    final skipped = {'', '—', 'Skipped'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        // Sent: tick, title and when, in one soft green card.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(14)),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.okSolid, shape: BoxShape.circle),
                child: const AppIcon(AppIcons.check, size: 20, color: AppColors.onAccent, stroke: 2.6),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                  Text(title, style: AppText.s(16, W.w8, color: AppColors.okText)),
                  Text(sub, style: AppText.s(12.5, W.w5, color: AppColors.okText)),
                ]),
              ),
            ],
          ),
        ),
        // Every question with its answer: the question in grey, the answer under it (E: finish page).
        if (rows.isNotEmpty) ...[
          sec('Your answers'),
          box(Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (k, v)) in rows.indexed)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.line))),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text('${i + 1}.', style: AppText.s(12.5, W.w7, color: AppColors.muted, h: 1.4)),
                      ),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
                          Text(k, style: AppText.s(12.5, W.w6, color: AppColors.muted, h: 1.4)),
                          Text(
                            skipped.contains(v) ? 'Skipped' : v,
                            style: skipped.contains(v) ? AppText.s(13.5, W.w5, color: AppColors.muted) : AppText.s(14, W.w7, h: 1.4),
                          ),
                        ]),
                      ),
                    ],
                  ),
                ),
            ],
          )),
        ],
        if (photos.isNotEmpty) ...[
          sec('Photos'),
          box(Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Align(alignment: Alignment.centerLeft, child: photoThumbs(photos)))),
        ],
        const SizedBox(height: 2),
        buttons,
      ],
    );
  }
}

/// A photo answer kept as a data URL (works offline, goes through the outbox).
Uint8List? dataBytes(String? url) {
  if (url == null) return null;
  final i = url.indexOf(',');
  if (i < 0) return null;
  try {
    return base64Decode(url.substring(i + 1));
  } on FormatException {
    return null;
  }
}

/// Dashed rounded border (`ck-slot`).
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.color, this.radius = 12});
  final Widget child;
  final Color? color;
  Color get _color => color ?? AppColors.tickRing;
  final double radius;
  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _Dash(_color, radius), child: child);
}

class _Dash extends CustomPainter {
  _Dash(this.color, this.radius);
  final Color color;
  final double radius;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(.75));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_Dash old) => old.color != color;
}

/// A choice answer (single, dropdown, yes / no, multiple): option boxes, or small chips for 5+ short options, and
/// "Other" with a text box when the coach allows it (stored as "Other: …"). One widget for the daily and weekly
/// check-ins and the coach's forms, so every type answers the same way.
class CkChoice extends StatefulWidget {
  const CkChoice({super.key, required this.q, required this.value, required this.onChanged});
  final CkQ q;
  final Object? value;
  final ValueChanged<Object?> onChanged;
  @override
  State<CkChoice> createState() => _CkChoiceState();
}

class _CkChoiceState extends State<CkChoice> {
  static bool _isOther(Object? x) => '$x'.toLowerCase().startsWith('other:');
  late final _t = TextEditingController(text: '${_sel.firstWhere(_isOther, orElse: () => '')}'.replaceFirst(RegExp(r'^[Oo]ther:\s*'), ''));

  CkQ get q => widget.q;
  bool get _multi => q.type == 'multiple';
  List<Object?> get _sel {
    final v = widget.value;
    if (_multi) return [...((v as List?) ?? const [])];
    if (v == null) return [];
    return [q.type == 'yes_no' ? (v == true ? 'Yes' : 'No') : v];
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _tap(String o) {
    final sel = _sel;
    if (_multi) {
      if (sel.contains(o)) {
        sel.remove(o);
      } else if (q.isNone(o)) {
        // None goes alone; another pick clears it (M76)
        sel
          ..clear()
          ..add(o);
      } else {
        sel
          ..removeWhere((x) => q.isNone('$x'))
          ..add(o);
        final most = q.maxPicks;
        if (most != null && sel.length > most) sel.removeAt(0);
      }
      widget.onChanged(sel.isEmpty ? null : sel);
    } else {
      widget.onChanged(q.type == 'yes_no' ? o == 'Yes' : o);
    }
  }

  String get _mine => 'Other: ${_t.text.trim()}';

  void _tapOther(bool on) {
    final sel = _sel;
    if (_multi) {
      on ? sel.removeWhere(_isOther) : sel.add(_mine);
      widget.onChanged(sel.isEmpty ? null : sel);
    } else {
      widget.onChanged(on ? null : _mine);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sel = _sel;
    final other = q.allowOther && q.type != 'yes_no';
    final otherOn = sel.any(_isOther);
    final box = otherOn
        ? CkInput(
            controller: _t,
            hint: 'Type your answer',
            onChanged: () => widget.onChanged(_multi ? [..._sel.where((x) => !_isOther(x)), _mine] : _mine),
          )
        : null;
    final limitText = q.maxPicks != null && q.minPicks != null
        ? 'Pick ${q.minPicks} to ${q.maxPicks}'
        : (q.maxPicks != null ? 'Pick up to ${q.maxPicks}' : 'Pick at least ${q.minPicks}');
    // not twice: when the coach's description already says it, the app's own line is left out (Probid 22 Dec)
    final limit = _multi && (q.maxPicks != null || (q.minPicks ?? 0) > 1) && !q.help.toLowerCase().contains(limitText.toLowerCase())
        ? Text(limitText, style: AppText.descSm)
        : null;
    // Plain options (no subtitle, icon or hint): a neat grid of pills like sleep hours, never a long list
    // (`ck-sl`, Probid 5 Dec). Other is one more pill; its text box opens under the grid.
    final plain = !q.options.any((o) => (q.subOf(o) ?? '').isNotEmpty || q.iconOf(o) != null || q.hintOf(o) != null);
    if (plain && q.options.isNotEmpty) {
      const otherKey = '\u0000other';
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        ?limit,
        CkChoiceGrid(
          options: [...q.options, if (other) otherKey],
          value: null,
          labels: (o) => o == otherKey ? 'Other' : q.labelOf(o),
          isOn: (o) => o == otherKey ? otherOn : sel.contains(o),
          onPick: (o) => o == otherKey ? _tapOther(otherOn) : _tap(o),
        ),
        ?box,
      ]);
    }
    if (q.compact) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        ?limit,
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in q.options) CkPickChip(q.labelOf(o), on: sel.contains(o), onTap: () => _tap(o)),
          if (other) CkPickChip('Other', on: otherOn, onTap: () => _tapOther(otherOn)),
        ]),
        ?box,
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      ?limit,
      for (final o in q.options)
        CkOpt(q.labelOf(o), sub: q.subOf(o), icon: optionIcon(q.iconOf(o)), hint: q.hintOf(o), check: _multi, on: sel.contains(o), onTap: () => _tap(o)),
      if (other) CkOpt('Other', check: _multi, on: otherOn, onTap: () => _tapOther(otherOn)),
      ?box,
    ]);
  }
}

/// `dr-opt`: a radio row (an option of a choice question), a tick box for multiple choice. The coach can give it a
/// subtitle, an icon and a hint that shows once it is picked (M76); one look for check-ins, forms and onboarding.
class CkOpt extends StatelessWidget {
  const CkOpt(this.label, {super.key, this.sub, this.icon, this.hint, this.check = false, required this.on, required this.onTap});
  final String label;
  final String? sub, hint;
  final AppIconData? icon;
  final bool on, check;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: Hover(
      onTap: onTap,
      builder: (_, h, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: on ? AppColors.pickBg : AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? AppColors.accent : (h ? AppColors.lineHover : AppColors.line2)),
          boxShadow: on ? [BoxShadow(color: AppColors.accentSoft, spreadRadius: 3)] : null,
        ),
        child: Row(
          spacing: 12,
          children: [
            check
                ? Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? AppColors.accent : AppColors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: on ? AppColors.accent : AppColors.line2, width: 1.5),
                    ),
                    child: on ? const AppIcon(AppIcons.check, size: 13, color: AppColors.onAccent) : null,
                  )
                : Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: on ? AppColors.accent : AppColors.line2, width: on ? 5 : 1.5),
                    ),
                  ),
            if (icon != null)
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: on ? AppColors.accentSoft : AppColors.sub, borderRadius: BorderRadius.circular(9)),
                child: AppIcon(icon!, size: 17, color: on ? AppColors.accentText : AppColors.text2),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                Text(label, style: AppText.s(13.5, W.w7)),
                if (sub != null && sub!.isNotEmpty) Text(sub!, style: AppText.descSm),
                if (on && hint != null && hint!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 5, children: [
                      Padding(padding: EdgeInsets.only(top: 2), child: AppIcon(AppIcons.info, size: 13, color: AppColors.accentText)),
                      Expanded(child: Text(hint!, style: AppText.s(12, W.w5, color: AppColors.accentText, h: 1.4))),
                    ]),
                  ),
              ]),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A short option of a long list: a small round chip.
class CkPickChip extends StatelessWidget {
  const CkPickChip(this.label, {super.key, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: Hover(
      onTap: onTap,
      builder: (_, h, _) => Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: on ? AppColors.pickBg : AppColors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: on ? AppColors.accent : (h ? AppColors.lineHover : AppColors.line2)),
        ),
        // only as wide as its text: an aligned Container in a Wrap took the whole row (Probid 5 Dec, sleep pills)
        child: Center(widthFactor: 1, child: Text(label, style: AppText.s(13, W.w7, color: on ? AppColors.accentText : AppColors.text2))),
      ),
    ),
  );
}

/// Leaving a check-in that is not finished (E32): true = save and continue later, false = discard, null = stay
/// (closed by tapping outside).
Future<bool?> ckAskLeave(BuildContext context) => showAppModal<bool>(
  context,
  title: 'You have not finished this check-in',
  body: 'Save and continue later, or discard?',
  icon: AppIcons.clipboard,
  actions: (ctx) {
    final discard = AppButton('Discard', kind: BtnKind.danger, onPressed: () => Navigator.of(ctx).pop(false), expand: ctx.isPhone);
    final save = AppButton('Save and continue later', kind: BtnKind.primary, onPressed: () => Navigator.of(ctx).pop(true), expand: ctx.isPhone);
    return ctx.isPhone ? [Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [save, discard])] : [discard, save];
  },
);

/// A date answer (M76): a box that opens the date picker, limited to the past or the future and to the coach's age
/// range. The answer is kept as yyyy-mm-dd.
class CkDate extends StatelessWidget {
  const CkDate({super.key, required this.q, required this.value, required this.onPick});
  final CkQ q;

  /// An ISO date, or {from, to} on a range question (Probid 30 Nov).
  final Object? value;
  final ValueChanged<Object?> onPick;

  static String iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final now = DateUtils.dateOnly(DateTime.now());
    DateTime yearsAgo(int n) => DateTime(now.year - n, now.month, now.day);
    final dob = q.dob && q.when == 'past';
    final last = q.when == 'past' ? (dob && q.minAge != null ? yearsAgo(q.minAge!) : now) : DateTime(now.year + 5, 12, 31);
    final first = q.when == 'future' ? now : (dob && q.maxAge != null ? yearsAgo(q.maxAge! + 1) : DateTime(now.year - 100));
    DateTime clamp(DateTime d) => d.isBefore(first) ? first : (d.isAfter(last) ? last : d);
    if (q.isRange) {
      final m = value is Map ? value as Map : const {};
      final a = DateTime.tryParse('${m['from'] ?? ''}'), b = DateTime.tryParse('${m['to'] ?? ''}');
      return Row(spacing: 8, children: [
        Expanded(
          child: _DateBox(
            label: 'From',
            date: a,
            onTap: () async {
              final got = await showDatePicker(context: context, initialDate: clamp(a ?? now), firstDate: first, lastDate: last);
              if (got == null) return;
              onPick({'from': iso(got), if (b != null && !b.isBefore(got)) 'to': iso(b)});
            },
          ),
        ),
        Expanded(
          child: _DateBox(
            label: 'To',
            date: b,
            onTap: () async {
              final lo = a ?? first;
              final got = await showDatePicker(context: context, initialDate: clamp(b ?? a ?? now).isBefore(lo) ? lo : clamp(b ?? a ?? now), firstDate: lo, lastDate: last);
              if (got == null) return;
              onPick({if (a != null) 'from': iso(a), 'to': iso(got)});
            },
          ),
        ),
      ]);
    }
    final d = DateTime.tryParse('${value ?? ''}');
    return _DateBox(
      date: d,
      onTap: () async {
        final init = d ?? (dob && q.minAge != null ? yearsAgo(q.minAge! + 10) : now);
        final got = await showDatePicker(
          context: context,
          initialDate: clamp(init),
          firstDate: first,
          lastDate: last,
          initialEntryMode: dob ? DatePickerEntryMode.input : DatePickerEntryMode.calendar,
        );
        if (got != null) onPick(iso(got));
      },
    );
  }
}

/// One date box: calendar icon, "From" / "To" over the date (or "Pick a date"), a chevron.
class _DateBox extends StatelessWidget {
  const _DateBox({required this.date, required this.onTap, this.label});
  final DateTime? date;
  final VoidCallback onTap;
  final String? label;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Hover(
          onTap: onTap,
          builder: (_, h, _) => Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: h ? AppColors.lineHover : AppColors.line),
            ),
            child: Row(spacing: 10, children: [
              AppIcon(AppIcons.calendar, size: 16, color: AppColors.muted),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (label != null) Text(label!, style: AppText.s(10.5, W.w6, color: AppColors.muted)),
                  Text(date == null ? 'Pick a date' : CkQ.dateText(iso(date!)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.s(14, date == null ? W.w5 : W.w7, color: date == null ? AppColors.muted : AppColors.text)),
                ]),
              ),
              AppIcon(AppIcons.chevronDown, size: 16, color: AppColors.muted),
            ]),
          ),
        ),
      );

  static String iso(DateTime d) => CkDate.iso(d);
}

/// A phone answer (M76): the coach's country code, then the number. Sent as "+91 9876543210".
class CkPhone extends StatefulWidget {
  const CkPhone({super.key, required this.q, required this.value, required this.onChanged});
  final CkQ q;
  final Object? value;
  final ValueChanged<String?> onChanged;
  @override
  State<CkPhone> createState() => _CkPhoneState();
}

class _CkPhoneState extends State<CkPhone> {
  late final _t = TextEditingController(text: '${widget.value ?? ''}'.replaceFirst(RegExp(r'^\+\d{1,4}\s*'), ''));

  /// The coach's code to start; the client can pick any country (Probid 1 Dec).
  late String _cc = RegExp(r'^\+\d{1,4}').stringMatch('${widget.value ?? ''}') ?? widget.q.cc;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _send() {
    var d = _t.text.replaceAll(RegExp(r'\D'), '');
    final max = phoneDigitsOf(_cc).$2;
    if (d.length > max) {  // the country's own length: extra digits are not taken
      d = d.substring(0, max);
      _t.value = TextEditingValue(text: d, selection: TextSelection.collapsed(offset: d.length));
    }
    widget.onChanged(d.isEmpty ? null : '$_cc $d');
  }

  @override
  Widget build(BuildContext context) => Row(spacing: 8, children: [
        CountryCodeBox(_cc, height: 44, onTap: () async {
          final got = await showCountryPicker(context, current: _cc);
          if (got == null || !mounted) return;
          setState(() => _cc = got);
          _send();
        }),
        Expanded(
          child: CkInput(
            controller: _t,
            hint: phoneHint(_cc),
            keyboard: TextInputType.phone,
            onChanged: _send,
          ),
        ),
      ]);
}
