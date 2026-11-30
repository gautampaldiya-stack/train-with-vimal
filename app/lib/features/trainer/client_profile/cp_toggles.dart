import 'package:flutter/material.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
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

  Future<void> _set(String key, bool? v, String done) async {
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
    if (key == 'water') return t['water'] == true ? 'Water card and reminder on' : 'No water card';
    final on = t[key] == true;
    if (t['${key}_auto'] != false) return t['has_plan'] == true ? 'On with ${pronoun(c)} plan' : 'Off until a plan is assigned';
    return on ? 'Turned on by coach' : 'Turned off by coach';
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
