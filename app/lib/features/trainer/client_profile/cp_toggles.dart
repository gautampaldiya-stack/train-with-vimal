import 'package:flutter/material.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../library/lib_common.dart' show LibStepper;
import 'cp_common.dart';
import 'cp_model.dart';
import 'cp_plans_model.dart' show pronoun;

/// Overview card "What X sees" (M72, Probid 30 Nov): Daily check-in, Weekly check-in and Water. Left alone the
/// check-ins follow the plan (no plan = off, so a new client sees no check-in cards: K68); a switch sets it for this
/// client, "Follow plan" goes back. Water gives or ends the gym's water habit. Values from `overview.toggles`.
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
    if (t['${key}_auto'] != false) return t['has_plan'] == true ? 'On with ${pronoun(c)} plan' : 'Off until a plan is assigned';
    return on ? 'Turned on by coach' : 'Turned off by coach';
  }

  static String _litres(Object? ml) {
    final l = ((ml as num?) ?? 3000) / 1000;
    return '${l == l.roundToDouble() ? l.round() : l.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '')} L';
  }

  /// Tracker 79: the client's daily water target, set here (their water habit's own target).
  Future<void> _waterTarget() async {
    var ml = ((t['water_ml'] as num?) ?? 3000).toInt();
    ml = (ml / 250).round() * 250;
    final r = await showAppModal<int>(
      context,
      title: 'Water target',
      body: 'How much ${c.first} should drink a day. Their water card and reminders use it.',
      icon: AppIcons.water,
      width: 420,
      content: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          LibStepper(value: ml.clamp(500, 8000), unit: 'ml', min: 500, max: 8000, step: 250, onChanged: (v) => set(() => ml = v)),
          Text('= ${_litres(ml)} a day', style: AppText.s(12, W.w6, color: AppColors.muted)),
        ]),
      ),
      actions: (ctx) => [
        AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
        AppButton.primary('Save', icon: AppIcons.check, expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop(ml)),
      ],
    );
    if (r != null && mounted) await _set('water_ml', r, 'Water target ${_litres(r)} a day for ${c.first}');
  }

  Widget _row(AppIconData icon, String title, String key) {
    final on = t[key] == true;
    final manual = key != 'water' && t['${key}_auto'] == false;
    return AppRow(
      leading: cpIcon(icon),
      title: title,
      sub: _sub(key),
      trailing: Row(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
        if (manual) CpLink('Follow plan', onTap: _busy != null ? null : () => _set(key, null, '$title follows the plan')),
        if (key == 'water' && on) CpLink('Target', onTap: _busy != null ? null : _waterTarget),
        AppToggle(value: on, onChanged: _busy != null ? null : (v) => _set(key, v, '$title ${v ? 'on' : 'off'} for ${c.first}')),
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
