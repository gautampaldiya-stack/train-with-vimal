import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tabs.dart';
import '../../../core/widgets/type_number.dart';
import '../../library/lib_common.dart' show LibStepper;
import 'cp_common.dart';
import 'cp_model.dart';
import 'cp_plans_model.dart' show pronoun;

/// Overview card "What X sees" (M72, Probid 30 Nov): Daily check-in, Weekly check-in and Water. A new client
/// starts with all three off (Probid 11 Dec 2026); a switch asks first, then sets it for this client. Water gives or
/// ends the gym's water habit. Values from `overview.toggles`.
class CpToggles extends StatefulWidget {
  const CpToggles(this.c, {super.key});
  final CpController c;
  @override
  State<CpToggles> createState() => _CpTogglesState();
}

class _CpTogglesState extends State<CpToggles> {
  CpController get c => widget.c;
  String? _busy;

  Map get t => (c.overview['toggles'] as Map?) ?? const {};

  Future<void> _set(String key, Object? v, String done) async {
    if (_busy != null) return; // one change at a time
    setState(() => _busy = key);
    try {
      await Services.api.patch<Map>('clients/${c.id}/', {key: v});
      await c.refresh();
      if (mounted) showToast(context, done, kind: ToastKind.ok);
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not save', sub: e.message, kind: ToastKind.info);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  String _sub(String key) {
    if (key == 'water') return t['water'] == true ? 'Water card and reminder on · ${_litres(t['water_ml'])} a day' : 'No water card';
    final on = t[key] == true;
    final set = t['${key}_set'];
    // check-ins go only while a plan runs (Probid 19 Dec): they start with the plan and stop when the package ends
    final starts = DateTime.tryParse('${t['starts_on'] ?? ''}');
    if (set == false) return 'Off · turn it on when ${c.first} should see it';
    if (t['has_plan'] != true) {
      return starts == null ? 'Starts when a plan is assigned' : 'Starts with ${pronoun(c)} plan on ${DateFormat('EEE d MMM').format(starts)}';
    }
    // a client from before 11 Dec 2026 can still follow the plan; a new client starts off
    if (t['${key}_auto'] != false) return 'On with ${pronoun(c)} plan · stops when the package ends';
    return on ? 'On · ${c.first} sees it · stops when the package ends' : 'Off · turn it on when ${c.first} should see it';
  }

  static String _litres(Object? ml) {
    final l = ((ml as num?) ?? 3000) / 1000;
    return '${l == l.roundToDouble() ? l.round() : l.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '')} L';
  }

  /// The unit the coach last typed the water target in (ml or L), kept while the app is open.
  static bool _inLitres = false;

  /// Tracker 79: the client's daily water target, set here (their water habit's own target). The coach picks the
  /// unit, ml or L (Probid 11 Dec 2026); it is saved in ml either way.
  Future<void> _waterTarget() async {
    var ml = ((t['water_ml'] as num?) ?? 3000).toInt();
    ml = ((ml / 250).round() * 250).clamp(500, 8000);
    var litres = _inLitres;
    String lText(int v) {
      final l = v / 1000;
      return l == l.roundToDouble() ? '${l.round()}' : l.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '');
    }

    final r = await showAppModal<int>(
      context,
      title: 'Water target',
      body: 'How much ${c.first} should drink a day. Their water card and reminders use it.',
      icon: AppIcons.water,
      width: 420,
      content: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          SegmentedTabs<bool>(
            expand: true,
            items: const [TabItem(false, 'Millilitres (ml)'), TabItem(true, 'Litres (L)')],
            value: litres,
            onChanged: (v) => set(() => litres = v),
          ),
          if (!litres)
            LibStepper(value: ml, unit: 'ml', min: 500, max: 8000, step: 250, onChanged: (v) => set(() => ml = v))
          else
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(borderRadius: AppRadius.all(AppRadius.input), border: Border.all(color: AppColors.line2)),
              child: Row(spacing: 8, children: [
                AppIconButton(AppIcons.minus, tooltip: 'Less', small: true, onPressed: ml > 500 ? () => set(() => ml = (ml - 250).clamp(500, 8000)) : null),
                Expanded(
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 5, children: [
                    TypeNumber(
                      value: ml / 1000,
                      text: lText(ml),
                      min: .5,
                      max: 8,
                      name: 'litres',
                      style: AppText.s(16, W.w8, tabular: true),
                      // typed litres are kept to the nearest 50 ml
                      onChanged: (v) => set(() => ml = ((v * 1000 / 50).round() * 50).clamp(500, 8000)),
                    ),
                    Text('L', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
                  ]),
                ),
                AppIconButton(AppIcons.plus, tooltip: 'More', small: true, onPressed: ml < 8000 ? () => set(() => ml = (ml + 250).clamp(500, 8000)) : null),
              ]),
            ),
          Text(litres ? '= $ml ml a day' : '= ${_litres(ml)} a day', style: AppText.s(12, W.w6, color: AppColors.muted)),
        ]),
      ),
      actions: (ctx) => [
        AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
        AppButton.primary('Save', icon: AppIcons.check, expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop(ml)),
      ],
    );
    _inLitres = litres;
    if (r != null && mounted) await _set('water_ml', r, 'Water target ${_litres(r)} a day for ${c.first}');
  }

  /// A switch asks first (Probid 11 Dec 2026): it changes what the client sees on their app at once.
  Future<void> _flip(String title, String key, bool v) async {
    if (_busy != null) return;
    final what = key == 'water' ? 'water card and its reminders' : '${title.toLowerCase()} card and its reminders';
    final ok = await confirmAction(
      context,
      title: 'Turn ${v ? 'on' : 'off'} $title for ${c.first}?',
      body: v
          ? '${c.first} will see the $what on ${pronoun(c)} app.'
          : 'The $what will be hidden on ${c.first}’s app. What ${c.first} already logged stays.',
      confirm: v ? 'Turn on' : 'Turn off',
      icon: v ? AppIcons.check : AppIcons.alert,
    );
    if (ok && mounted) await _set(key, v, '$title ${v ? 'on' : 'off'} for ${c.first}');
  }

  Widget _row(AppIconData icon, String title, String key) {
    final on = t[key] == true;
    return AppRow(
      leading: cpIcon(icon),
      title: title,
      sub: _sub(key),
      trailing: Row(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
        if (key == 'water' && on) CpLink('Target', onTap: _busy != null ? null : _waterTarget),
        AppToggle(value: on, onChanged: _busy != null ? null : (v) => _flip(title, key, v)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => CpCard(
        title: 'What ${c.first} sees',
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
        child: Column(children: [
          _row(AppIcons.clipboard, 'Daily check-in', 'daily_checkin'),
          _row(AppIcons.calendar, 'Weekly check-in', 'weekly_checkin'),
          _row(AppIcons.water, 'Water', 'water'),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Text('Off hides the card and its reminders on ${c.first}’s app.', style: AppText.s(12, W.w5, color: AppColors.muted)),
          ),
        ]),
      );
}
