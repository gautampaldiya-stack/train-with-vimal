import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/tooltip.dart';
import 'train_model.dart' show clockText;
import 'workout_model.dart' show SetKind;

/// Menus shared by the logger and the Edit / Log workout page (Probid 19 Nov: the same features on both): the small
/// popover beside a button, its rows, the set type ? card, and the set type texts.

const loggerKindInfo = {
  SetKind.warmup: ('Warm up', 'A light set to get ready. It is not counted in volume or personal bests.'),
  SetKind.drop: ('Drop set', 'Right after a set, lower the weight and keep going with no rest.'),
  SetKind.failure: ('Failure', 'You went until you could not do one more rep with good form.'),
};

Future<void> loggerPopover(BuildContext anchor, {required double width, bool right = false, required Widget Function(BuildContext ctx, VoidCallback close) builder}) {
  final box = anchor.findRenderObject() as RenderBox;
  final overlay = Overlay.of(anchor, rootOverlay: true).context.findRenderObject() as RenderBox;
  final tl = box.localToGlobal(Offset.zero, ancestor: overlay);
  final pad = MediaQuery.paddingOf(anchor);
  return showGeneralDialog(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: 'menu',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 90),
    transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    pageBuilder: (ctx, _, _) => CustomSingleChildLayout(
      delegate: LoggerPopoverPlace(anchor: tl & box.size, width: width, right: right, top: pad.top + 8, bottom: pad.bottom + 8),
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line), boxShadow: AppShadows.menu),
          child: SingleChildScrollView(child: builder(ctx, () => Navigator.of(ctx).pop())),
        ),
      ),
    ),
  );
}


Widget loggerMi(String title, {AppIconData? icon, String? sub, bool danger = false, required VoidCallback onTap}) => Hover(
      onTap: onTap,
      builder: (_, h, _) => Container(
        constraints: const BoxConstraints(minHeight: 34),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: sub == null ? 7 : 8),
        decoration: BoxDecoration(color: h ? (danger ? AppColors.badBg : AppColors.hover) : null, borderRadius: BorderRadius.circular(8)),
        child: Row(crossAxisAlignment: sub == null ? CrossAxisAlignment.center : CrossAxisAlignment.start, spacing: 10, children: [
          if (icon != null) Padding(padding: EdgeInsets.only(top: sub == null ? 0 : 2), child: AppIcon(icon, size: 16, color: danger ? AppColors.badText : AppColors.text2)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w6, color: danger ? AppColors.badText : AppColors.text)),
              if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w4, color: AppColors.muted)),
            ]),
          ),
        ]),
      ),
    );

void loggerTip(BuildContext anchor, String title, String text) {
  if (!OpenGuard.tap()) return;
  showGeneralDialog<void>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: AppColors.scrimModal,
    transitionDuration: Motion.short,
    pageBuilder: (ctx, _, _) => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(title, style: AppText.s(17, W.w7))),
                  CaBarIcon(tooltip: 'Close', onTap: () => Navigator.of(ctx).pop(), icon: AppIcon(AppIcons.close, size: 20, color: AppColors.text)),
                ]),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(text, style: AppText.s(14, W.w4, color: AppColors.text2, h: 1.5)),
                ),
              ]),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Motion.curve);
      return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(c), child: child));
    },
  );
}


class LoggerPopoverPlace extends SingleChildLayoutDelegate {
  const LoggerPopoverPlace({required this.anchor, required this.width, required this.right, required this.top, required this.bottom});
  final Rect anchor;
  final double width, top, bottom;
  final bool right;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final c = constraints;
    final w = math.min(width, c.maxWidth - 16);
    final room = math.max(anchor.top - 6 - top, c.maxHeight - bottom - anchor.bottom - 6);
    // below or above, whichever has room; a very long menu gets the taller side and scrolls
    return BoxConstraints(minWidth: w, maxWidth: w, maxHeight: math.max(120, math.min(c.maxHeight - top - bottom, math.max(room, 0))));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final child = childSize;
    final x = (right ? anchor.right - child.width : anchor.left).clamp(8.0, math.max(8.0, size.width - child.width - 8)).toDouble();
    final below = anchor.bottom + 6;
    final fitsBelow = below + child.height <= size.height - bottom;
    final above = anchor.top - 6 - child.height;
    final y = fitsBelow || above < top ? below : above;
    return Offset(x, y.clamp(top, math.max(top, size.height - bottom - child.height)).toDouble());
  }

  @override
  bool shouldRelayout(LoggerPopoverPlace o) => o.anchor != anchor || o.width != width || o.right != right || o.top != top || o.bottom != bottom;
}

/// Rest picker rows: − / value / + and quick times (the logger's rest sheets and the Edit workout page).
class RestStepper extends StatelessWidget {
  const RestStepper({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  static const _quick = [0, 30, 60, 90, 120, 180];

  @override
  Widget build(BuildContext context) {
    Widget pm(AppIconData icon, String label, int by) => Semantics(
          button: true,
          label: label,
          child: Hover(
            onTap: () => onChanged((value + by).clamp(0, 900)),
            builder: (_, h, _) => Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: h ? AppColors.pressed : AppColors.sub, borderRadius: BorderRadius.circular(12)),
              child: AppIcon(icon, size: 18, color: AppColors.text),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      Row(spacing: 10, children: [
        pm(AppIcons.minus, 'Less rest', -15),
        Expanded(
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
            child: Text(value == 0 ? 'Off' : clockText(value), style: AppText.s(20, W.w8, tabular: true)),
          ),
        ),
        pm(AppIcons.plus, 'More rest', 15),
      ]),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final q in _quick)
          Hover(
            onTap: () => onChanged(q),
            builder: (_, h, _) => Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: value == q ? AppColors.accent : (h ? AppColors.outlineHover : AppColors.white),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: value == q ? AppColors.accent : AppColors.line),
              ),
              child: Center(widthFactor: 1, child: Text(q == 0 ? 'Off' : clockText(q), style: AppText.s(12.5, W.w7, color: value == q ? AppColors.onAccent : AppColors.text))),
            ),
          ),
      ]),
    ]);
  }
}

/// The rest editor that opens right under a set's rest line, in the list (Probid 5 Dec: no sheet for a set's rest).
/// Logger and the Edit / Log workout page use the same panel.
/// Rest digits typed → seconds, like Strong: "45" = 0:45, "130" = 1:30.
int restDigitsSecs(String b) {
  final n = int.tryParse(b) ?? 0;
  return b.length <= 2 ? n : (n ~/ 100) * 60 + n % 100;
}

String restSecsDigits(int secs) => secs <= 0 ? '' : secs < 60 ? '$secs' : '${secs ~/ 60}${(secs % 60).toString().padLeft(2, '0')}';

/// A set's rest line turned into a time box (Strong, Probid 5 Dec) where there is no logger keypad: the web logger
/// and the Edit / Log workout page. The time is selected; digits fill from the right ("130" = 1:30); Enter, Tab or a
/// tap elsewhere saves ([onDone] gets the seconds, null = left empty), Esc closes without saving.
class RestTimeBox extends StatefulWidget {
  const RestTimeBox({super.key, required this.secs, required this.label, required this.onDone, required this.onCancel});
  final int secs;
  final String label;
  final ValueChanged<int?> onDone;
  final VoidCallback onCancel;
  @override
  State<RestTimeBox> createState() => _RestTimeBoxState();
}

class _RestTimeBoxState extends State<RestTimeBox> {
  late String _d = restSecsDigits(widget.secs);
  late final _c = TextEditingController(text: clockText(widget.secs));
  final _f = FocusNode();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c.selection = TextSelection(baseOffset: 0, extentOffset: _c.text.length);
    _f.addListener(() {
      if (!_f.hasFocus) return _finish();
      // the whole time selected once the box has focus: the first key replaces it (Strong)
      _c.selection = TextSelection(baseOffset: 0, extentOffset: _c.text.length);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _f.requestFocus();
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone(_d.isEmpty ? null : restDigitsSecs(_d).clamp(0, 3600));
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: SizedBox(
          height: 34,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () {
                _done = true;
                widget.onCancel();
              },
            },
            child: Semantics(
              label: widget.label,
              textField: true,
              child: TextField(
                controller: _c,
                focusNode: _f,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  TextInputFormatter.withFunction((old, v) {
                    // whatever is in the box, as digits from the right, shown as m:ss (all selected + a key =
                    // only that key, Backspace at the end drops the last digit)
                    var d = v.text.replaceAll(RegExp(r'[^0-9]'), '');
                    d = d.replaceFirst(RegExp(r'^0+'), '');
                    if (d.length > 4) d = d.substring(0, 4);
                    _d = d;
                    final t = d.isEmpty ? '' : clockText(restDigitsSecs(d));
                    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
                  }),
                ],
                onSubmitted: (_) => _finish(),
                style: AppText.s(17, W.w7, color: AppColors.accentText, tabular: true, h: 1),
                cursorColor: AppColors.accent,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '0:00',
                  filled: true,
                  fillColor: AppColors.accentSoft,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.accent, width: 1.5)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.accent, width: 1.5)),
                ),
              ),
            ),
          ),
        ),
      );
}

class InlineRestPanel extends StatelessWidget {
  const InlineRestPanel({
    super.key,
    required this.title,
    required this.onClose,
    required this.actions,
    this.value,
    this.onChanged,
    this.note,
    this.link,
  });

  final String title;
  final VoidCallback onClose;

  /// null = no stepper (a locked rest, or a running one)
  final int? value;
  final ValueChanged<int>? onChanged;
  final String? note;

  /// a small text action on the left of the buttons ("Use exercise rest (1:30)")
  final (String, VoidCallback)? link;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 4, bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.accentRing)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          Row(children: [
            Expanded(child: Text(title, style: AppText.s(13, W.w8))),
            CaIconBtn(AppIcons.close, plain: true, size: 30, tooltip: 'Close', onTap: onClose),
          ]),
          if (note case final n?) Text(n, style: AppText.s(12.5, W.w5, color: AppColors.text2, h: 1.4)),
          if (value case final v?) Padding(padding: const EdgeInsets.only(right: 4), child: RestStepper(value: v, onChanged: onChanged ?? (_) {})),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Row(spacing: 8, children: [
              if (link case (final t, final f))
                Expanded(
                  child: Hover(
                    onTap: f,
                    builder: (_, h, _) => Text(t, style: AppText.s(12.5, W.w7, color: h ? AppColors.accent : AppColors.accentText)),
                  ),
                )
              else
                const Spacer(),
              ...actions,
            ]),
          ),
        ]),
      );
}

/// Places a popover under its anchor when it fits, else above it (bottom next to the anchor), inside the screen.

/// The rest timer sheet (tracker G48), shared by the live logger and the Edit / Log workout page (Probid 29 Dec:
/// "normal start workout jaisa hi, sabhi me timer"): title, ring with the time left, −15 / Pause / +15, Edit /
/// Reset / Skip, and an optional card under it (the logger's Next up). Phone: the bottom sheet; web: a card.
class RestTimerView extends StatelessWidget {
  const RestTimerView({
    super.key,
    required this.web,
    required this.title,
    required this.sub,
    required this.left,
    required this.max,
    required this.paused,
    required this.onClose,
    required this.onLess,
    required this.onToggle,
    required this.onMore,
    required this.onReset,
    required this.onSkip,
    this.onEdit,
    this.next,
  });

  final bool web, paused;
  final String title, sub;
  final int left, max;
  final VoidCallback onClose, onLess, onToggle, onMore, onReset, onSkip;

  /// null = no Edit button (the coach locked this rest)
  final VoidCallback? onEdit;
  final Widget? next;

  @override
  Widget build(BuildContext context) {
    final p = max == 0 ? 0.0 : (left / max).clamp(0.0, 1.0);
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
      padding: EdgeInsets.fromLTRB(18, web ? 16 : 10, 18, 18 + (web ? 0 : MediaQuery.paddingOf(context).bottom)),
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
              Text(title, style: AppText.s(16, W.w8)),
              CutText(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
            ]),
          ),
          CaIconBtn(AppIcons.close, tooltip: 'Hide (the rest keeps running)', onTap: onClose),
        ]),
        SizedBox(
          width: 220,
          height: 220,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CustomPaint(painter: RestRing(p))),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(clockText(left), style: AppText.s(56, W.w8, ls: -1, h: 1, tabular: true)),
              const SizedBox(height: 6),
              Text(paused ? 'Paused' : 'of ${clockText(max)}', style: AppText.s(13, W.w6, color: AppColors.muted)),
            ]),
          ]),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 14, children: [
          round('−15', 'Take off 15 seconds', onLess),
          round('', paused ? 'Resume' : 'Pause', onToggle, icon: paused ? AppIcons.play : AppIcons.pause, dark: true, size: 68),
          round('+15', 'Add 15 seconds', onMore),
        ]),
        Row(spacing: 8, children: [
          if (onEdit != null) Expanded(child: CaButton('Edit', kind: CaBtnKind.out, icon: AppIcons.edit, onPressed: onEdit)),
          Expanded(child: CaButton('Reset', kind: CaBtnKind.out, icon: AppIcons.restart, onPressed: onReset)),
          Expanded(child: CaButton('Skip', icon: AppIcons.next, onPressed: onSkip)),
        ]),
        ?next,
      ]),
    );
  }
}

/// The ring on the rest timer: the part of the rest still left, from the top, clockwise.
class RestRing extends CustomPainter {
  RestRing(this.p);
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
  bool shouldRepaint(RestRing old) => old.p != p;
}

/// The rest sheet's Next up (Probid 26 Nov): a white card with the exercise number, its name and the set waiting;
/// a green tick and "Finish the workout" when nothing is left ([name] null).
class RestNextCard extends StatelessWidget {
  const RestNextCard({super.key, this.index, this.name, this.line});
  final int? index;
  final String? name, line;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
        child: Row(spacing: 12, children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: name == null ? AppColors.okBg : AppColors.accentSoft, borderRadius: BorderRadius.circular(10)),
            child: name == null
                ? AppIcon(AppIcons.check, size: 18, color: AppColors.okSolid, stroke: 2.6)
                : Text('${(index ?? 0) + 1}', style: AppText.s(16, W.w8, color: AppColors.accentText)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text('NEXT UP', style: AppText.s(10.5, W.w8, color: AppColors.muted, ls: .6)),
              CutText(name ?? 'Finish the workout', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(15, W.w8)),
              if (name != null && line != null)
                CutText(line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w6, color: AppColors.text2)),
            ]),
          ),
        ]),
      );
}
