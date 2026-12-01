import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../trainer/client_profile/cp_content_drawers.dart' show DrOpt, DrOpts;

/// Tracker Q3 (Probid 1 Dec): swap two days of this week, for this week only.
/// - Client (Train → ⋯ → Swap day, [clientId] null): today with a later day of this week.
/// - Vimal / the coach (client profile → Plans → Workout → Swap days, [clientId]): any two days from today.
/// Swapped days show "Swapped" with Undo until one of them has a workout. Returns true when something changed.
Future<bool?> showSwapDaysSheet(BuildContext context, {String? clientId, String clientName = ''}) {
  final st = _SwapState(clientId)..load();
  final staff = clientId != null;
  return showAppSheet<bool>(
    context,
    title: staff ? 'Swap days' : 'Swap day',
    sub: staff
        ? 'Pick two days of this week. Their workouts trade places for this week only; $clientName’s plan stays the same.'
        : 'Do a later day’s workout today, and today’s on that day. Only for this week; your plan stays the same.',
    listen: st,
    owns: [st],
    builder: (ctx) => st.body(ctx),
    footer: (ctx) => [
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop(st.changed)),
      ListenableBuilder(
        listenable: st,
        builder: (_, _) => AppButton.primary(
          st.label,
          icon: AppIcons.swap,
          loading: st.busy,
          expand: ctx.isPhone,
          onPressed: st.ready && !st.busy ? () => st.save(ctx) : null,
        ),
      ),
    ],
  );
}

class _SwapState extends ChangeNotifier {
  _SwapState(this.clientId);
  final String? clientId;
  bool loading = true, busy = false, changed = false, gone = false;
  String? error;
  List<Map> days = const [];
  final picked = <String>[];

  bool get staff => clientId != null;
  String get base => staff ? 'clients/$clientId/swaps/' : 'me/train/swaps/';
  Map? get today => days.where((d) => !(d['past'] == true) && d['date'] == DateFormat('yyyy-MM-dd').format(DateTime.now())).firstOrNull;

  bool get ready => staff ? picked.length == 2 : picked.length == 1;
  String get label {
    if (!ready) return staff ? 'Swap' : 'Swap';
    final a = _day(picked.first), b = staff ? _day(picked.last) : today;
    if (a == null || b == null) return 'Swap';
    return staff ? 'Swap ${a['weekday']} and ${b['weekday']}' : 'Swap today with ${a['weekday']}';
  }

  Map? _day(String date) => days.where((d) => d['date'] == date).firstOrNull;

  void _tell() {
    if (!gone) notifyListeners();
  }

  @override
  void dispose() {
    gone = true;
    super.dispose();
  }

  Future<void> load() async {
    try {
      final r = await Services.api.get<Map>(base);
      days = [for (final d in (r['days'] as List? ?? const [])) d as Map];
      error = null;
    } on ApiError catch (e) {
      error = e.message;
    }
    loading = false;
    _tell();
  }

  Future<void> save(BuildContext ctx) async {
    busy = true;
    _tell();
    final body = staff ? {'date': picked.first, 'to': picked.last} : {'date': '${today?['date']}', 'to': picked.first};
    try {
      final r = await Services.api.post<Map>(base, body);
      days = [for (final d in (r['days'] as List? ?? const [])) d as Map];
      changed = true;
      picked.clear();
      busy = false;
      _tell();
      if (ctx.mounted) {
        Navigator.of(ctx).pop(true);
        showToast(ctx, 'Days swapped', sub: 'Only for this week', kind: ToastKind.ok);
      }
    } on ApiError catch (e) {
      busy = false;
      _tell();
      if (ctx.mounted) showToast(ctx, 'Could not swap', sub: e.shown, kind: ToastKind.info);
    }
  }

  Future<void> undo(BuildContext ctx, Map d) async {
    final id = (d['swap'] as Map?)?['id'];
    if (id == null) return;
    busy = true;
    _tell();
    try {
      final r = await Services.api.delete<Map>('$base$id/');
      days = [for (final x in (r['days'] as List? ?? const [])) x as Map];
      changed = true;
      if (ctx.mounted) showToast(ctx, 'Swap undone', sub: '${d['weekday']} and ${(d['swap'] as Map)['with_weekday']} are back to the plan', kind: ToastKind.ok);
    } on ApiError catch (e) {
      if (ctx.mounted) showToast(ctx, 'Could not undo', sub: e.shown, kind: ToastKind.info);
    }
    busy = false;
    _tell();
  }

  Widget body(BuildContext ctx) {
    if (loading) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)));
    if (error != null) return EmptyState('Could not load this week', sub: error);
    final t = today;
    final swapped = [for (final d in days) if (d['swap'] != null && '${d['date']}'.compareTo('${(d['swap'] as Map)['with']}') < 0) d];
    String dm(Map d) => DateFormat('d MMM').format(DateTime.parse('${d['date']}'));
    // two rest days can't trade places: nothing would change
    final one = staff ? (picked.length == 1 ? _day(picked.first) : null) : t;
    bool restPair(Map d) => one != null && one['date'] != d['date'] && one['workout'] != true && d['workout'] != true;
    bool free(Map d) => d['past'] != true && d['logged'] != true && d['swap'] == null && !restPair(d);
    final rows = staff
        ? [for (final d in days) if (d['past'] != true) d]
        : [for (final d in days) if (t != null && '${d['date']}'.compareTo('${t['date']}') > 0) d];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      if (swapped.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          Text('Swapped this week', style: AppText.label),
          for (final d in swapped)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: AppRadius.all(10)),
              child: Row(spacing: 10, children: [
                const AppIcon(AppIcons.swap, size: 16, color: AppColors.accentText),
                Expanded(
                  child: Text('${d['weekday']} (now ${d['name']}) ↔ ${(d['swap'] as Map)['with_weekday']} (now ${_day('${(d['swap'] as Map)['with']}')?['name'] ?? ''})',
                      style: AppText.s(13, W.w6, color: AppColors.accentText)),
                ),
                if (!staff && (d['swap'] as Map)['by_coach'] == true)
                  Text('By your coach', style: AppText.s(12, W.w6, color: AppColors.accentText))
                else
                  AppButton('Undo', size: BtnSize.sm, onPressed: busy ? null : () => undo(ctx, d)),
              ]),
            ),
        ]),
      if (!staff && t != null && t['swap'] != null)
        Text('Today is already swapped. Undo it to swap again.', style: AppText.s(13, W.w5, color: AppColors.muted))
      else if (!staff && t != null && t['logged'] == true)
        Text('You have a workout logged today, so today can’t be swapped.', style: AppText.s(13, W.w5, color: AppColors.muted))
      else if (rows.isEmpty)
        Text(staff ? 'No days left this week.' : 'Today is the last day of this week, so there is nothing to swap with.', style: AppText.s(13, W.w5, color: AppColors.muted))
      else ...[
        if (!staff && t != null) Text('Today, ${t['weekday']}: ${t['name']}. Swap with:', style: AppText.s(13.5, W.w6)),
        if (staff) Text('Pick two days', style: AppText.label),
        DrOpts([
          for (final d in rows)
            DrOpt(
              title: '${d['weekday']} ${dm(d)}',
              sub: '${d['name']}${d['logged'] == true ? ' · workout logged' : ''}${d['swap'] != null ? ' · swapped' : ''}',
              multi: staff,
              on: picked.contains('${d['date']}'),
              disabled: !free(d),
              onTap: () {
                final k = '${d['date']}';
                if (picked.contains(k)) {
                  picked.remove(k);
                } else {
                  if (!staff) picked.clear();
                  if (staff && picked.length == 2) picked.removeAt(0);
                  picked.add(k);
                }
                _tell();
              },
            ),
        ]),
      ],
    ]);
  }
}
