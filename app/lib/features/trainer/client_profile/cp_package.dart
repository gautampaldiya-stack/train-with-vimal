import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/badge.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/select.dart';
import '../../../core/widgets/tabs.dart';
import '../../client/package/package_pages.dart' show PackagePlanView;
import '../me/me_common.dart' show meField;
import 'cp_common.dart';
import 'cp_logs.dart' show cpWeeklyLine;
import 'cp_logs_detail.dart' show openCpLog;
import 'cp_logs_parts.dart' show cpOne, cpNum;
import 'cp_model.dart';

/// Client profile → Package (tracker N, D-97; Probid 1 Dec: no library page, the package is built right here like
/// the workout plan editor). The panel shows the running package (week N of M, dates, days left, what it gives,
/// amount paid), the next one (Scheduled), drafts (Schedule in the last 15 days) and past ones.

final _money = NumberFormat.decimalPattern('en_IN');
String moneyText(Object? v) {
  final n = num.tryParse('${v ?? ''}');
  return n == null ? '' : '₹${_money.format(n)}';
}

final _d = DateFormat('d MMM yyyy');
String _date(Object? v) => v == null ? '' : _d.format(DateTime.parse('$v'));
String _wdm(Object? v) => v == null ? '' : DateFormat('EEE d MMM').format(DateTime.parse('$v'));
String _dm(Object? v) => v == null ? '' : DateFormat('d MMM').format(DateTime.parse('$v'));

(String, Tone) packageStatus(String s) => switch (s) {
      'active' => ('Active', Tone.ok),
      'ending_soon' => ('Ending soon', Tone.warn),
      'scheduled' => ('Scheduled', Tone.info),
      'draft' => ('Draft', Tone.neutral),
      _ => ('Completed', Tone.neutral),
    };

class CpPackagePanel extends StatefulWidget {
  const CpPackagePanel(this.c, {super.key, required this.onBuild});
  final CpController c;

  /// Open the builder: null = new package, else edit that one (a draft as a whole; a scheduled or running one:
  /// details and plans, Probid 2 Dec).
  final void Function(Map? draft) onBuild;

  @override
  State<CpPackagePanel> createState() => _CpPackagePanelState();
}

class _CpPackagePanelState extends State<CpPackagePanel> {
  CpController get c => widget.c;
  Map? page;
  ApiError? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Services.api.get<Map>('clients/${c.id}/packages/');
      if (mounted) setState(() => (page = r, error = null));
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  List<Map> _rows(String k) => [for (final x in (page?[k] as List? ?? const [])) x as Map];

  Future<void> _act(String path, {required String ok, String? sub, bool delete = false}) async {
    try {
      final r = delete ? await Services.api.delete<Map>(path) : await Services.api.post<Map>(path, const {});
      if (!mounted) return;
      setState(() => page = r);
      showToast(context, ok, sub: sub, kind: ToastKind.ok);
      c.refresh();
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not do that', sub: e.message, kind: ToastKind.info);
    }
  }

  Future<void> _end(Map p) async {
    final ok = await confirmAction(context,
        title: 'End ${p['name']} today?',
        body: 'Its workout, meal plan, supplements and habits stop today. ${c.first} is told.',
        confirm: 'End package',
        danger: true,
        icon: AppIcons.stop);
    if (ok) _act('clients/${c.id}/packages/${p['id']}/end/', ok: 'Package ended', sub: '${p['name']}');
  }

  Future<void> _remove(Map p) async {
    final draft = p['status'] == 'draft';
    final ok = await confirmAction(context,
        title: draft ? 'Delete this draft?' : 'Remove ${p['name']}?',
        body: draft ? '${p['name']} is not assigned yet.' : 'It has not started. The plans waiting for its start date are taken off too.',
        confirm: draft ? 'Delete draft' : 'Remove package',
        danger: true,
        icon: AppIcons.trash);
    if (ok) _act('clients/${c.id}/packages/${p['id']}/', ok: draft ? 'Draft deleted' : 'Package removed', sub: '${p['name']}', delete: true);
  }


  @override
  Widget build(BuildContext context) {
    if (page == null && error == null) return const CpLoading();
    if (page == null) return CpError(error!.message, onRetry: _load);
    final cur = _rows('current').firstOrNull;
    final next = _rows('up_next');
    final drafts = _rows('drafts');
    final hist = _rows('history');
    final risk = '${page!['at_risk'] ?? ''}';
    final phone = context.isPhone;
    final newBtn = AppButton.primary('New package', icon: AppIcons.plus, expand: phone, onPressed: () => widget.onBuild(null));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 14 : 16, children: [
      if (risk.isNotEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.badBg, borderRadius: AppRadius.all(10)),
          child: Row(spacing: 10, children: [
            AppIcon(AppIcons.alert, size: 16, color: AppColors.badText),
            Expanded(child: Text('At risk · $risk. Set the next package.', style: AppText.s(13, W.w6, color: AppColors.badText))),
          ]),
        ),
      if (cur == null)
        AppCard(
          child: EmptyState('No package running',
              icon: AppIcons.archive,
              sub: next.isNotEmpty
                  ? '${next.first['name']} starts on ${_date(next.first['start_date'])}.'
                  : 'Build ${c.first}\'s package: weeks, price, and the workout, meal plan, supplements and habits in it.',
              action: next.isEmpty ? AppButton.primary('New package', icon: AppIcons.plus, onPressed: () => widget.onBuild(null)) : null),
        )
      else
        _Current(cur, first: c.first, onEdit: () => widget.onBuild(cur), onEnd: () => _end(cur),
            onView: (kind) => showPackageView(context, c, cur, tab: kind)),
      CpColumns(
        leftFlex: 7,
        rightFlex: 5,
        left: [
          CpCard(
            title: 'Up next',
            sub: cur == null ? null : 'Starts the day after ${cur['name']} ends',
            action: cur != null && next.isEmpty ? (phone ? null : newBtn) : null,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
              if (next.isEmpty && drafts.isEmpty)
                Text(cur == null ? 'Nothing next.' : 'No next package yet. Make one now and keep it as a draft; schedule it in the last 15 days.',
                    style: AppText.s(13, W.w5, color: AppColors.muted)),
              for (final p in next)
                _Row(p, onView: () => showPackageView(context, c, p), onTap: () => widget.onBuild(p), actions: [
                  AppButton('Edit', size: BtnSize.sm, onPressed: () => widget.onBuild(p)),
                  AppIconButton(AppIcons.trash, tooltip: 'Remove package', small: true, ghost: true, onPressed: () => _remove(p)),
                ]),
              for (final p in drafts)
                _Row(p, onTap: () => widget.onBuild(p), actions: [
                  if (p['can_schedule'] == true)
                    AppButton.primary('Schedule', size: BtnSize.sm, onPressed: () => _act('clients/${c.id}/packages/${p['id']}/schedule/', ok: 'Package scheduled', sub: '${p['name']}'))
                  else
                    AppButton('Edit', size: BtnSize.sm, onPressed: () => widget.onBuild(p)),
                  AppIconButton(AppIcons.trash, tooltip: 'Delete draft', small: true, ghost: true, onPressed: () => _remove(p)),
                ]),
              if (phone && cur != null && next.isEmpty) newBtn,
            ]),
          ),
        ],
        right: [
          CpCard(
            title: 'Past packages',
            count: hist.length,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: hist.isEmpty
                ? Text('None yet.', style: AppText.s(13, W.w5, color: AppColors.muted))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [for (final p in hist.take(6)) _Row(p, onView: () => showPackageView(context, c, p), onTap: () => widget.onBuild(p))]),
          ),
        ],
      ),
    ]);
  }
}

/// The running package: name + status, service type · week N of M, a progress bar of the days, dates, days left,
/// what it gives, price and amount paid.
class _Current extends StatelessWidget {
  const _Current(this.p, {required this.first, required this.onEdit, required this.onEnd, required this.onView});
  final Map p;
  final String first;
  final VoidCallback onEdit, onEnd;

  /// Workout / meal plan week by week, the same pages the client sees (Probid 19 Dec).
  final void Function(String kind) onView;

  @override
  Widget build(BuildContext context) {
    final phone = context.isPhone;
    final (label, tone) = packageStatus('${p['status']}');
    final weeks = (p['weeks'] as num?)?.toInt() ?? 1;
    final left = (p['days_left'] as num?)?.toInt() ?? 0;
    final total = weeks * 7;
    final done = ((total - left) / total).clamp(0.0, 1.0);
    final plans = (p['plans'] as Map?) ?? const {};
    final habits = [for (final h in (plans['habits'] as List? ?? const [])) '$h'];
    final paid = moneyText(p['amount_paid']);
    final changes = [for (final x in (p['changes'] as List? ?? const [])) x as Map];
    final pending = p['pending'] as Map?;
    final gives = <(AppIconData, String, String)>[
      (AppIcons.dumbbell, 'Workout', (plans['workout'] as Map?)?['name'] as String? ?? 'None'),
      (AppIcons.apple, 'Meal plan', (plans['meal'] as Map?)?['name'] as String? ?? 'None'),
      (AppIcons.pill, 'Supplements', (plans['supplements'] as Map?)?['name'] as String? ?? 'None'),
      (AppIcons.checkCircle, 'Habits', habits.isEmpty ? 'None' : habits.join(', ')),
    ];
    final head = Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
      cpIcon(AppIcons.archive, bg: AppColors.mbGreenBg, fg: AppColors.mbGreenFg, size: 40),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${p['name']}', style: AppText.h3),
            AppBadge(label, tone: tone),
          ]),
          Text(
              [if ('${p['service_type'] ?? ''}'.isNotEmpty) '${p['service_type']}', 'Week ${p['week'] ?? 1} of $weeks', if (moneyText(p['price']).isNotEmpty) moneyText(p['price'])]
                  .join(' · '),
              style: AppText.cap),
        ]),
      ),
      if (!phone) AppButton('Edit package', icon: AppIcons.edit, onPressed: onEdit),
      Builder(
        builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'More actions', onPressed: () => showAppMenu(b, width: 220, [
              MenuEntry('Edit package', icon: AppIcons.edit, onTap: onEdit),
              const MenuEntry.separator(),
              MenuEntry('End package today', icon: AppIcons.stop, danger: true, onTap: onEnd),
            ])),
      ),
    ]);
    Widget stat(String l, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
          Text(l, style: AppText.s(11.5, W.w6, color: AppColors.muted)),
          Text(v, style: AppText.s(14, W.w7, tabular: true)),
        ]);
    return AppCard(
      child: Padding(
        padding: EdgeInsets.all(phone ? 16 : 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          head,
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            ClipRRect(
              borderRadius: AppRadius.all(4),
              child: LinearProgressIndicator(value: done, minHeight: 8, backgroundColor: AppColors.sub, color: tone == Tone.warn ? AppColors.warnText : AppColors.accent),
            ),
            Row(children: [
              Expanded(child: Text('${_date(p['start_date'])} – ${_date(p['end_date'])}', style: AppText.cap)),
              Text(left <= 1 ? 'Ends today' : '$left days left', style: AppText.s(12.5, W.w7, color: tone == Tone.warn ? AppColors.warnText : AppColors.text2)),
            ]),
          ]),
          Wrap(spacing: 28, runSpacing: 12, children: [
            stat('Length', '$weeks weeks'),
            stat('Amount paid', paid.isEmpty ? '–' : paid),
            stat('Paid on', p['paid_on'] == null ? '–' : _date(p['paid_on'])),
            if ('${p['assigned_by_name'] ?? ''}'.isNotEmpty) stat('Set by', '${p['assigned_by_name']}'),
          ]),
          Divider(height: 1, color: AppColors.line),
          Text('WHAT $first GETS'.toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.muted, ls: .6)),
          for (final (i, (ic, l, v)) in gives.indexed)
            Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
              AppIcon(ic, size: 15, color: AppColors.muted),
              SizedBox(width: 92, child: Text(l, style: AppText.s(13, W.w6, color: AppColors.text2))),
              Expanded(child: Text(v, style: AppText.s(13, W.w6, color: v == 'None' ? AppColors.muted : AppColors.text))),
              if (i < 2 && v != 'None') AppButton('Week by week', kind: BtnKind.text, size: BtnSize.sm, onPressed: () => onView(i == 0 ? 'workout' : 'meals')),
            ]),
          if (pending != null) ...[
            Divider(height: 1, color: AppColors.line),
            Text('FROM ${_wdm(pending['on']).toUpperCase()}', style: AppText.s(11.5, W.w8, color: AppColors.accentText, ls: .6)),
            for (final ch in [for (final x in (pending['items'] as List? ?? const [])) x as Map])
              Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                SizedBox(width: 92, child: Text('${ch['label']}', style: AppText.s(13, W.w6, color: AppColors.text2))),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${ch['from']}', style: AppText.s(13, W.w5, color: AppColors.muted)),
                    TextSpan(text: '  →  ', style: AppText.s(13, W.w5, color: AppColors.muted)),
                    TextSpan(text: '${ch['to']}', style: AppText.s(13, W.w7)),
                  ])),
                ),
              ]),
          ],
          if (changes.isNotEmpty) ...[
            Divider(height: 1, color: AppColors.line),
            Text('PLAN CHANGES', style: AppText.s(11.5, W.w8, color: AppColors.muted, ls: .6)),
            for (final ch in changes.reversed.take(5))
              Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                SizedBox(width: 92, child: Text('${ch['label']}', style: AppText.s(13, W.w6, color: AppColors.text2))),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(text: 'was ${ch['from']}', style: AppText.s(13, W.w5, color: AppColors.muted)),
                      TextSpan(text: '  →  now ', style: AppText.s(13, W.w5, color: AppColors.muted)),
                      TextSpan(text: '${ch['to']}', style: AppText.s(13, W.w7)),
                    ])),
                    Text([_dm(ch['on']), if ('${ch['by'] ?? ''}'.isNotEmpty) 'by ${ch['by']}'].join(' · '), style: AppText.cap),
                  ]),
                ),
              ]),
          ],
        ]),
      ),
    );
  }
}

/// One package in Up next / Past packages (Probid 19 Dec: clearer cards): icon, name + status, weeks · dates · paid,
/// the plans it gives (icon + name each), and a foot with "Week by week" for its workout / meal plan and its actions.
class _Row extends StatelessWidget {
  const _Row(this.p, {this.actions = const [], this.onTap, this.onView});
  final Map p;
  final List<Widget> actions;
  final VoidCallback? onTap;

  /// Opens the package drawer (Workout · Meal plan · Check-ins).
  final VoidCallback? onView;
  @override
  Widget build(BuildContext context) {
    final (label, tone) = packageStatus('${p['status']}');
    final st = '${p['status']}';
    final past = !const {'active', 'ending_soon', 'scheduled', 'draft'}.contains(st);
    final plans = (p['plans'] as Map?) ?? const {};
    final w = (plans['workout'] as Map?)?['name'] as String?;
    final m = (plans['meal'] as Map?)?['name'] as String?;
    final sp = (plans['supplements'] as Map?)?['name'] as String?;
    final habits = (plans['habits'] as List? ?? const []).length;
    Widget give(AppIconData ic, String t) => Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
          AppIcon(ic, size: 13, color: AppColors.muted),
          Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.text2))),
        ]);
    final gives = [
      if (w != null) give(AppIcons.dumbbell, w),
      if (m != null) give(AppIcons.apple, m),
      if (sp != null) give(AppIcons.pill, sp),
      if (habits > 0) give(AppIcons.checkCircle, '$habits habit${habits == 1 ? '' : 's'}'),
    ];
    // one clear button (Probid 19 Dec: two "week by week" links were confusing): the package with its tabs
    final views = [if (onView != null) AppButton('View package', size: BtnSize.sm, icon: AppIcons.eye, onPressed: onView)];
    return Hover(
      onTap: onTap,
      builder: (_, h, _) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
        decoration: BoxDecoration(color: h ? AppColors.outlineHover : AppColors.card, border: Border.all(color: h ? AppColors.line2 : AppColors.line), borderRadius: AppRadius.all(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            cpIcon(past ? AppIcons.archive : AppIcons.calendar,
                bg: past ? AppColors.sub : AppColors.accentSoft, fg: past ? AppColors.text2 : AppColors.accentText, size: 36),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${p['name']}', style: AppText.s(14.5, W.w7)),
                  AppBadge(label, tone: tone, plain: true),
                ]),
                Text('${p['weeks']} weeks · ${_date(p['start_date'])} – ${_date(p['end_date'])}${moneyText(p['amount_paid']).isNotEmpty ? ' · paid ${moneyText(p['amount_paid'])}' : ''}',
                    style: AppText.cap),
              ]),
            ),
            ...actions,
            if (actions.isEmpty && onTap != null) Padding(padding: const EdgeInsets.only(top: 10), child: AppIcon(AppIcons.chevronRight, size: 15, color: AppColors.chevron)),
          ]),
          if (gives.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 48), child: Wrap(spacing: 14, runSpacing: 6, children: gives)),
          if (views.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 48), child: Row(children: views)),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── the builder (opens in the tab, like the workout plan editor)

/// [d] itself when it is a Monday, else the Monday after (a package starts on a Monday, Probid 2 Dec).
DateTime nextMonday(DateTime d) => DateUtils.dateOnly(d).add(Duration(days: (8 - d.weekday) % 7));

class PackageBuilder extends StatefulWidget {
  const PackageBuilder({super.key, required this.c, this.draft, required this.onClose});
  final CpController c;

  /// null = a new package; a draft = edit it as a whole; a scheduled / running one = Edit package (its details and
  /// plans; length and start stay).
  final Map? draft;
  final void Function(bool saved) onClose;

  @override
  State<PackageBuilder> createState() => _PackageBuilderState();
}

class _PackageBuilderState extends State<PackageBuilder> {
  CpController get c => widget.c;
  Map? get src => widget.draft;

  /// Edit package on a scheduled or running one (not a draft).
  bool get editing => src != null && src!['status'] != 'draft';

  /// A past package (Past packages, Probid 15 Dec 2026): opens here to look at; Edit unlocks only its record (name,
  /// price, service type, payment, note). Its plans and dates stay as they ran.
  bool get past => src?['status'] == 'completed';
  bool recordEdit = false;
  bool get locked => past && !recordEdit;
  bool get started => editing && src!['status'] != 'scheduled';
  late final name = TextEditingController(text: '${src?['name'] ?? ''}');
  late final price = TextEditingController(text: src?['price'] == null ? '' : '${num.tryParse('${src!['price']}')?.round() ?? ''}');
  late final custom = TextEditingController(text: '${src?['weeks'] ?? 12}');
  late final amount = TextEditingController(text: src?['amount_paid'] == null ? '' : '${num.tryParse('${src!['amount_paid']}')?.round() ?? ''}');
  late final note = TextEditingController(text: '${src?['note'] ?? ''}');
  late int weeks = (src?['weeks'] as num?)?.toInt() ?? 12;
  late bool customOn = ![4, 12, 26].contains(weeks);
  late String service = '${src?['service_type'] ?? ''}';
  /// A plan change of a running package waiting for next Monday (`pending.fields`): the builder shows it picked.
  late final Map wait = ((src?['pending'] as Map?)?['fields'] as Map?) ?? const {};
  late String? program = (wait.containsKey('program') ? wait['program'] : src?['program']) as String?,
      meal = (wait.containsKey('meal_plan') ? wait['meal_plan'] : src?['meal_plan']) as String?,
      supp = (wait.containsKey('supplement_plan') ? wait['supplement_plan'] : src?['supplement_plan']) as String?;
  late Set<String> habits = {for (final h in ((wait['habit_ids'] ?? src?['habit_ids']) as List? ?? const [])) '$h'};
  late DateTime start = src?['start_date'] == null ? nextMonday(DateTime.now()) : DateTime.parse('${src!['start_date']}');
  late bool notify = src?['notify'] != false;

  late DateTime? paidOn = src?['paid_on'] == null ? null : DateTime.parse('${src!['paid_on']}');
  Map? opts, page;
  bool busy = false;
  String? loadErr;
  Map<String, String> err = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final t in [name, price, custom, amount, note]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Services.api.get<Map>('packages/options/'), Services.api.get<Map>('clients/${c.id}/packages/')]);
      if (mounted) setState(() => (opts = r[0], page = r[1]));
    } on ApiError catch (e) {
      if (mounted) setState(() => loadErr = e.message);
    }
  }

  List<Map> _l(String k) => [for (final x in (opts?[k] as List? ?? const [])) x as Map];

  Map? get running => editing ? null : [for (final x in (page?['current'] as List? ?? const [])) x as Map].where((x) => x['id'] != src?['id']).firstOrNull;
  Map? get waiting => editing ? null : [for (final x in (page?['up_next'] as List? ?? const [])) x as Map].where((x) => x['id'] != src?['id']).firstOrNull;

  /// Another package runs (or one waits): this one starts after it, and stays a draft until its last 15 days.
  bool get mustDraft => waiting != null || (running != null && ((running!['days_left'] as num?)?.toInt() ?? 99) > 15);
  DateTime? get forcedStart {
    final last = waiting ?? running;
    return last == null ? null : DateTime.parse('${last['end_date']}').add(const Duration(days: 1));
  }

  DateTime get startShown => forcedStart ?? start;
  DateTime get endShown => editing ? DateTime.parse('${src!['end_date']}') : startShown.add(Duration(days: 7 * weeks - 1));

  /// A running package's plan change starts on the next Monday (today on a Monday), Probid 2 Dec.
  DateTime get changeDay => nextMonday(DateTime.now());

  /// The plans picked differ from what the package holds now.
  bool get plansChanged {
    if (!editing) return false;
    final had = [for (final h in (src!['habit_ids'] as List? ?? const [])) '$h'];
    return program != src!['program'] || meal != src!['meal_plan'] || supp != src!['supplement_plan'] || had.length != habits.length || !had.every(habits.contains);
  }

  Future<void> _save({required bool draft}) async {
    err = {};
    if (name.text.trim().length < 2) err['name'] = 'Give the package a name.';
    if (weeks < 1 || weeks > 52) err['weeks'] = 'Pick 1 to 52 weeks.';
    if (!past && program == null && meal == null && supp == null && habits.isEmpty) err['plans'] = 'Add at least one plan: workout, meal plan, supplements or habits.';
    if (err.isNotEmpty) return setState(() {});
    setState(() => busy = true);
    final d = DateFormat('yyyy-MM-dd');
    final changed = plansChanged;
    final body = past
        ? {
            // a past package: only its record (the server keeps the rest as it ran)
            'name': name.text.trim(),
            'price': price.text.trim().isEmpty ? null : price.text.trim(),
            'service_type': service,
            'amount_paid': amount.text.trim().isEmpty ? null : amount.text.trim(),
            'paid_on': paidOn == null ? null : d.format(paidOn!),
            'note': note.text.trim(),
          }
        : {
      'name': name.text.trim(),
      if (!editing) 'weeks': weeks,
      'price': price.text.trim().isEmpty ? null : price.text.trim(),
      'service_type': service,
      'program': program,
      'meal_plan': meal,
      'supplement_plan': supp,
      'habits': habits.toList(),
      if (!editing && forcedStart == null) 'start_date': d.format(start),
      if (!editing) 'notify': notify,
      'amount_paid': amount.text.trim().isEmpty ? null : amount.text.trim(),
      'paid_on': paidOn == null ? null : d.format(paidOn!),
      'note': note.text.trim(),
    };
    try {
      if (src == null) {
        await Services.api.post('clients/${c.id}/packages/', {...body, 'draft': draft});
      } else {
        await Services.api.patch('clients/${c.id}/packages/${src!['id']}/', body);
        if (!editing && !draft) await Services.api.post('clients/${c.id}/packages/${src!['id']}/schedule/', const {});
      }
      if (!mounted) return;
      if (editing) {
        showToast(context, 'Package saved',
            sub: changed ? 'The new plans start on ${DateFormat('EEE, d MMM').format(started ? changeDay : startShown)}' : name.text.trim(), kind: ToastKind.ok);
      } else {
        showToast(context, draft ? 'Saved as a draft' : 'Package assigned',
            sub: draft ? (running != null ? 'Schedule it in the last 15 days of ${running!['name']}' : '${name.text.trim()} is not assigned yet') : '${c.first} · starts ${DateFormat('d MMM').format(startShown)}',
            kind: ToastKind.ok);
      }
      c.refresh();
      widget.onClose(true);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        err = {for (final k in e.fields.keys) k: e.fields[k]!.first};
      });
      showToast(context, 'Could not save', sub: e.message, kind: ToastKind.info);
    }
  }

  /// A past package's plans as they ran (`plans`): one row each, nothing to pick.
  Widget _pastPlans() {
    final pl = (src?['plans'] as Map?) ?? const {};
    final w = pl['workout'] as Map?, m = pl['meal'] as Map?, s = pl['supplements'] as Map?;
    final h = [for (final x in (pl['habits'] as List? ?? const [])) '$x'];
    Widget row(AppIconData ic, String label, String? value, [String? kind]) => Row(spacing: 12, children: [
          cpIcon(ic, size: 32),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text(label, style: AppText.s(12, W.w5, color: AppColors.muted)),
              Text(value ?? 'None', style: AppText.s(13.5, W.w6, color: value == null ? AppColors.text2 : AppColors.text)),
            ]),
          ),
          // what was in it, week by week, and what the client did (Probid 19 Dec)
          if (kind != null && value != null)
            AppButton('Week by week', kind: BtnKind.text, size: BtnSize.sm, onPressed: () => showPackageView(context, c, src!, tab: kind)),
        ]);
    final changes = [for (final x in (src?['changes'] as List? ?? const [])) x as Map];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      row(AppIcons.dumbbell, 'Workout plan', w == null ? null : '${w['name']}${w['weeks'] == null ? '' : ' · ${w['weeks']} weeks'}', 'workout'),
      row(AppIcons.apple, 'Meal plan', m == null ? null : '${m['name']}', 'meals'),
      row(AppIcons.pill, 'Supplements', s == null ? null : '${s['name']}'),
      row(AppIcons.checkCircle, 'Habits', h.isEmpty ? null : h.join(', ')),
      // what changed while it ran (Probid 15 Dec: "ye changes the")
      Divider(height: 1, color: AppColors.line),
      Text('PLAN CHANGES', style: AppText.s(11.5, W.w8, color: AppColors.muted, ls: .6)),
      if (changes.isEmpty) Text('No plan changed while it ran.', style: AppText.s(13, W.w5, color: AppColors.muted)),
      for (final ch in changes.reversed)
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
          SizedBox(width: 92, child: Text('${ch['label']}', style: AppText.s(13, W.w6, color: AppColors.text2))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: 'was ${ch['from']}', style: AppText.s(13, W.w5, color: AppColors.muted)),
                TextSpan(text: '  →  now ', style: AppText.s(13, W.w5, color: AppColors.muted)),
                TextSpan(text: '${ch['to']}', style: AppText.s(13, W.w7)),
              ])),
              Text([_dm(ch['on']), if ('${ch['by'] ?? ''}'.isNotEmpty) 'by ${ch['by']}'].join(' · '), style: AppText.cap),
            ]),
          ),
        ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (loadErr != null) return CpError(loadErr!, onRetry: _load);
    if (opts == null || page == null) return const CpLoading();
    final phone = context.isPhone;
    final assignLabel = editing ? 'Save changes' : (forcedStart != null ? 'Schedule package' : 'Assign package');
    final title = past
        ? (recordEdit ? 'Edit past package · ${src!['name']}' : '${src!['name']} · ended ${_date(src!['end_date'])}')
        : src == null
            ? 'New package for ${c.first}'
            : (editing ? 'Edit package · ${src!['name']}' : 'Edit draft · ${src!['name']}');
    void stopEdit() => setState(() {
          recordEdit = false;
          err = {};
          name.text = '${src!['name'] ?? ''}';
          price.text = src!['price'] == null ? '' : '${num.tryParse('${src!['price']}')?.round() ?? ''}';
          amount.text = src!['amount_paid'] == null ? '' : '${num.tryParse('${src!['amount_paid']}')?.round() ?? ''}';
          note.text = '${src!['note'] ?? ''}';
          service = '${src!['service_type'] ?? ''}';
          paidOn = src!['paid_on'] == null ? null : DateTime.parse('${src!['paid_on']}');
        });
    final bar = past
        ? Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 10, spacing: 8, children: [
            AppButton(phone ? 'Back' : 'Back to package', icon: AppIcons.chevronLeft, onPressed: () => widget.onClose(false)),
            if (!phone)
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (recordEdit) ...[
                  AppButton('Cancel', onPressed: busy ? null : stopEdit),
                  AppButton.primary('Save changes', icon: AppIcons.check, loading: busy, onPressed: busy ? null : () => _save(draft: false)),
                ] else
                  AppButton.primary('Edit', icon: AppIcons.edit, onPressed: () => setState(() => recordEdit = true)),
              ]),
          ])
        : phone
        ? Row(spacing: 8, children: [
            AppButton('Back', icon: AppIcons.chevronLeft, iconOnly: true, onPressed: () => widget.onClose(false)),
            Expanded(
                child: editing
                    ? Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.h3)
                    : AppButton('Save as draft', loading: busy, expand: true, onPressed: busy ? null : () => _save(draft: true))),
          ])
        : Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 10, spacing: 8, children: [
            AppButton('Back to package', icon: AppIcons.chevronLeft, onPressed: () => widget.onClose(false)),
            Wrap(spacing: 8, runSpacing: 8, children: [
              AppButton('Cancel', onPressed: busy ? null : () => widget.onClose(false)),
              if (!editing) AppButton('Save as draft', onPressed: busy ? null : () => _save(draft: true)),
              AppButton.primary(assignLabel, icon: AppIcons.check, loading: busy, onPressed: busy || mustDraft ? null : () => _save(draft: false)),
            ]),
          ]);
    final progWeeks = (_l('programs').where((x) => '${x['id']}' == program).firstOrNull?['weeks'] as num?)?.toInt();
    Widget pick(String label, String k, String? v, void Function(String?) on, String none, AppIconData ic, String search) => meField(
          label,
          PlanList(
            items: _l(k),
            selected: {?v},
            icon: ic,
            none: none,
            search: search,
            onTap: (id) => setState(() {
              on(id);
              err.remove('plans');
            }),
          ),
        );
    final details = CpCard(
      title: 'Package details',
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        meField('Package name', AppTextField(controller: name, enabled: !locked, placeholder: '3 months · In person', onChanged: (_) => err.remove('name')), error: err['name'], req: !locked),
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(child: meField('Price (₹)', AppTextField(controller: price, enabled: !locked, placeholder: '9000', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]), error: err['price'])),
          Expanded(
            child: meField(
                'Service type',
                locked
                    ? DateBox(service.isEmpty ? 'Not set' : service, icon: AppIcons.lock)
                    : AppSelect(service.isEmpty ? 'Pick one' : service, entries: [
                  for (final s in (opts!['service_types'] as List? ?? const [])) MenuEntry('$s', onTap: () => setState(() => service = '$s')),
                ])),
          ),
        ]),
        if (editing)
          meField('Length', DateBox('$weeks weeks · ${_date(src!['start_date'])} – ${_date(src!['end_date'])}', icon: AppIcons.lock),
              hint: past ? 'It ran from ${_date(src!['start_date'])} to ${_date(src!['end_date'])}.' : 'The length and start stay as assigned. To change them, end this package and make a new one.')
        else
          meField(
            'Length',
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final w in [4, 12, 26])
                _Chip('$w weeks', on: !customOn && weeks == w, onTap: () => setState(() => (customOn = false, weeks = w))),
              _Chip('Custom', on: customOn, onTap: () => setState(() => (customOn = true, weeks = int.tryParse(custom.text) ?? weeks))),
              if (customOn)
                SizedBox(
                  width: 130,
                  child: AppTextField(
                    controller: custom,
                    keyboard: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                    suffix: Padding(padding: const EdgeInsets.only(right: 10), child: Text('weeks', style: AppText.cap)),
                    onChanged: (v) => setState(() => (weeks = int.tryParse(v) ?? 0, err.remove('weeks'))),
                  ),
                ),
            ]),
            error: err['weeks'],
          ),
      ]),
    );
    final gives = CpCard(
      title: editing ? 'Plans in this package' : 'What comes with it',
      sub: past
          ? 'The plans ${c.first} had in this package. They can\'t change now.'
          : started
          ? (changeDay.isAfter(endShown)
              ? '${src!['name']} ends before next Monday. Change the plans in the next package.'
              : 'A plan you change here starts on ${DateFormat('EEE, d MMM').format(changeDay)}${DateUtils.isSameDay(changeDay, DateTime.now()) ? ' (today)' : ''}. Until then ${c.first} stays on the current plan; the old one then moves to plan history.')
          : null,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: past ? _pastPlans() : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        if (err['plans'] != null) Text(err['plans']!, style: AppText.s(12.5, W.w6, color: AppColors.badText)),
        // a scheduled / running package: what it gives week by week, as the client sees it (Probid 19 Dec)
        if (editing && (src!['program'] != null || src!['meal_plan'] != null))
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton('View package', kind: BtnKind.outline, size: BtnSize.sm, icon: AppIcons.eye, onPressed: () => showPackageView(context, c, src!)),
          ),
        pick('Workout plan', 'programs', program, (v) => program = v, 'No workout plan', AppIcons.dumbbell, 'Search workout plans'),
        if (!editing && progWeeks != null && weeks > progWeeks)
          Text('The plan has $progWeeks weeks; ${c.first} gets $weeks. The last ${weeks - progWeeks} are empty for you to fill in the Workout tab.',
              style: AppText.s(12.5, W.w5, color: AppColors.infoText)),
        pick('Meal plan', 'meal_plans', meal, (v) => meal = v, 'No meal plan', AppIcons.apple, 'Search meal plans'),
        pick('Supplements', 'supplement_plans', supp, (v) => supp = v, 'No supplements', AppIcons.pill, 'Search supplement plans'),
        meField(
          'Habits',
          PlanList(
            items: _l('habits'),
            selected: habits,
            icon: AppIcons.checkCircle,
            multi: true,
            search: 'Search habits',
            onTap: (id) => setState(() {
              if (id == null) return;
              habits.contains(id) ? habits.remove(id) : habits.add(id);
              err.remove('plans');
            }),
          ),
          hint: habits.isEmpty ? 'No habits picked.' : '${habits.length} picked. They replace ${c.first}\'s habits when the package starts.',
        ),
      ]),
    );
    final f = DateFormat('EEE, d MMM yyyy');
    final when = CpCard(
      title: editing ? 'Payment' : 'Start and payment',
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        if (running != null || waiting != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: mustDraft ? AppColors.warnBg : AppColors.infoBg, borderRadius: AppRadius.all(10)),
            child: Text(
              waiting != null
                  ? '${waiting!['name']} is already next. Keep this one as a draft.'
                  : mustDraft
                      ? '${c.first} is on ${running!['name']} until ${_date(running!['end_date'])}. Save this as a draft; you can schedule it in the last 15 days.'
                      : '${c.first} is on ${running!['name']} until ${_date(running!['end_date'])}. This one starts the day after.',
              style: AppText.s(13, W.w5, color: mustDraft ? AppColors.warnText : AppColors.infoText),
            ),
          ),
        if (!editing) ...[
          meField(
            'Start date',
            DateBox(f.format(startShown), onTap: forcedStart != null
                ? null
                : () async {
                    final first = nextMonday(DateTime.now());
                    final v = await showDatePicker(
                      context: context,
                      initialDate: start.isBefore(first) ? first : start,
                      firstDate: first,
                      lastDate: DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 92)),
                      selectableDayPredicate: (d) => d.weekday == DateTime.monday,
                      helpText: 'Pick a Monday',
                    );
                    if (v != null) setState(() => (start = v, err.remove('start_date')));
                  }),
            hint: forcedStart != null ? 'Ends ${f.format(endShown)}.' : 'Always a Monday. Ends ${f.format(endShown)}.',
            error: err['start_date'],
          ),
          Row(spacing: 12, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Text('Notify ${c.first}', style: AppText.s(14, W.w6)),
                Text('"Your plan starts on ${DateFormat('d MMM').format(startShown)}"', style: AppText.cap),
              ]),
            ),
            AppToggle(value: notify, onChanged: (v) => setState(() => notify = v)),
          ]),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(
            child: meField('Amount paid (₹)', AppTextField(controller: amount, enabled: !locked, placeholder: price.text.isEmpty ? '0' : price.text, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
                error: err['amount_paid'], hint: 'A record only'),
          ),
          Expanded(
            child: meField(
              'Payment date',
              DateBox(paidOn == null ? 'Not paid yet' : DateFormat('d MMM yyyy').format(paidOn!), icon: locked ? AppIcons.lock : AppIcons.calendar, onTap: locked
                  ? null
                  : () async {
                      final t = DateUtils.dateOnly(DateTime.now());
                      final v = await showDatePicker(context: context, initialDate: paidOn ?? t, firstDate: t.subtract(Duration(days: past ? 730 : 365)), lastDate: t);
                      if (v != null) setState(() => paidOn = v);
                    }),
              error: err['paid_on'],
            ),
          ),
        ]),
        meField('Note (only the team sees it)', AppTextField(controller: note, enabled: !locked, placeholder: 'Anything to remember', maxLines: 2, minLines: 2)),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 14 : 16, children: [
      bar,
      if (!(phone && editing) || past) Text(title, style: AppText.h3),
      CpColumns(leftFlex: 7, rightFlex: 5, breakpoint: 860, left: [details, gives], right: [when]),
      if (phone && past)
        recordEdit
            ? Row(spacing: 8, children: [
                Expanded(child: AppButton('Cancel', expand: true, onPressed: busy ? null : stopEdit)),
                Expanded(child: AppButton.primary('Save changes', icon: AppIcons.check, expand: true, loading: busy, onPressed: busy ? null : () => _save(draft: false))),
              ])
            : AppButton.primary('Edit', icon: AppIcons.edit, expand: true, onPressed: () => setState(() => recordEdit = true))
      else if (phone)
        AppButton.primary(mustDraft ? 'Save as draft' : assignLabel, icon: AppIcons.check, expand: true, loading: busy, onPressed: busy ? null : () => _save(draft: mustDraft)),
    ]);
  }
}

/// A plan picker with search (Probid 2 Dec: a list, not a dropdown): a search box over a box of rows ~240 high,
/// each row the plan's name and its line ("8 weeks · 4 days a week"). One pick (with a `No … plan` row on top) or
/// many (habits). The picked rows come first when it opens.
class PlanList extends StatefulWidget {
  const PlanList({super.key, required this.items, required this.selected, required this.onTap, required this.icon, required this.search, this.none, this.multi = false});
  final List<Map> items;
  final Set<String> selected;
  final void Function(String? id) onTap;
  final AppIconData icon;
  final String search;
  final String? none;
  final bool multi;

  @override
  State<PlanList> createState() => _PlanListState();
}

class _PlanListState extends State<PlanList> {
  final q = TextEditingController();
  late final Set<String> first = {...widget.selected};

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = q.text.trim().toLowerCase();
    final all = [
      ...widget.items.where((x) => first.contains('${x['id']}')),
      ...widget.items.where((x) => !first.contains('${x['id']}')),
    ];
    final rows = t.isEmpty ? all : all.where((x) => '${x['name']} ${x['line'] ?? ''}'.toLowerCase().contains(t)).toList();
    Widget row({required String title, String? line, required bool on, required VoidCallback onTap, bool none = false}) => Hover(
          onTap: onTap,
          builder: (_, h, _) => Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(color: on ? AppColors.accentSoft : (h ? AppColors.sub : null), borderRadius: AppRadius.all(8)),
            child: Row(spacing: 10, children: [
              widget.multi ? AppCheckbox(value: on, onChanged: (_) => onTap()) : AppRadio(selected: on, onTap: onTap),
              if (!none) cpIcon(widget.icon, size: 30),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w6, color: none ? AppColors.text2 : AppColors.text)),
                  if ((line ?? '').isNotEmpty) Text(line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w5, color: AppColors.muted)),
                ]),
              ),
            ]),
          ),
        );
    return Container(
      decoration: BoxDecoration(color: AppColors.card, border: Border.all(color: AppColors.line2), borderRadius: AppRadius.all(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: AppTextField(
            controller: q,
            placeholder: widget.search,
            height: 36,
            prefix: Padding(padding: EdgeInsets.only(left: 10), child: AppIcon(AppIcons.search, size: 15, color: AppColors.muted)),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Divider(height: 1, color: AppColors.line),
        SizedBox(
          height: 236,
          child: ListView(padding: const EdgeInsets.all(6), children: [
            if (widget.none != null && t.isEmpty) row(title: widget.none!, on: widget.selected.isEmpty, none: true, onTap: () => widget.onTap(null)),
            for (final x in rows) row(title: '${x['name']}', line: x['line'] as String?, on: widget.selected.contains('${x['id']}'), onTap: () => widget.onTap('${x['id']}')),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(t.isEmpty ? 'Nothing in the library yet.' : 'No match for "${q.text.trim()}".', textAlign: TextAlign.center, style: AppText.s(13, W.w5, color: AppColors.muted)),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, {required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? AppColors.accentSoft : (h ? AppColors.sub : AppColors.card),
            border: Border.all(color: on ? AppColors.accent : AppColors.line, width: on ? 1.5 : 1),
            borderRadius: AppRadius.all(17),
          ),
          child: Center(widthFactor: 1, child: Text(label, style: AppText.s(13.5, W.w6, color: on ? AppColors.accentText : AppColors.text))),
        ),
      );
}

class DateBox extends StatelessWidget {
  const DateBox(this.text, {super.key, this.onTap, this.icon = AppIcons.calendar});
  final String text;
  final VoidCallback? onTap;
  final AppIconData icon;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: onTap == null ? AppColors.sub : AppColors.white,
            borderRadius: AppRadius.all(AppRadius.input),
            border: Border.all(color: h && onTap != null ? AppColors.lineHover : AppColors.line2),
          ),
          child: Row(spacing: 8, children: [
            Expanded(child: Text(text, style: AppText.s(14, W.w6, color: onTap == null ? AppColors.muted : AppColors.text))),
            AppIcon(icon, size: 16, color: AppColors.muted),
          ]),
        ),
      );
}

// ─────────────────────────────── one package in a drawer (staff)

/// Staff: one package in a wide drawer (Probid 19 Dec): tabs Workout · Meal plan · Check-ins. Workout and meal plan
/// are the client's own week-by-week pages; Check-ins lists the weekly / daily check-ins of the package's dates,
/// each opening its answers (the same drawer as Logs).
Future<void> showPackageView(BuildContext context, CpController c, Map p, {String tab = 'workout'}) => showAppDrawer(
      context,
      title: '${p['name']}',
      sub: '${_date(p['start_date'])} – ${_date(p['end_date'])}',
      wide: true,
      builder: (_) => _PackageView(c: c, p: p, tab: tab),
    );

class _PackageView extends StatefulWidget {
  const _PackageView({required this.c, required this.p, required this.tab});
  final CpController c;
  final Map p;
  final String tab;
  @override
  State<_PackageView> createState() => _PackageViewState();
}

class _PackageViewState extends State<_PackageView> {
  late String tab = widget.tab;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedTabs<String>(
          items: const [TabItem('workout', 'Workout'), TabItem('meals', 'Meal plan'), TabItem('checkins', 'Check-ins')],
          value: tab,
          onChanged: (v) => setState(() => tab = v),
        ),
      ),
      const SizedBox(height: 16),
      if (tab == 'checkins')
        _PackageCheckins(c: widget.c, p: p)
      else
        PackagePlanView(
          key: ValueKey(tab),
          base: 'clients/${widget.c.id}/packages/${p['id']}/',
          kind: tab,
          page: (_, _, children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
    ]);
  }
}

class _PackageCheckins extends StatefulWidget {
  const _PackageCheckins({required this.c, required this.p});
  final CpController c;
  final Map p;
  @override
  State<_PackageCheckins> createState() => _PackageCheckinsState();
}

class _PackageCheckinsState extends State<_PackageCheckins> {
  String kind = 'weekly';
  List<Map> rows = [];
  int count = 0, page = 1;
  bool loading = true;
  String? error;

  DateTime get _start => DateTime.parse('${widget.p['start_date']}');
  DateTime get _end {
    final e = DateTime.parse('${widget.p['end_date']}');
    final t = DateUtils.dateOnly(DateTime.now());
    return e.isAfter(t) ? t : e;
  }

  bool get _notStarted => _start.isAfter(DateUtils.dateOnly(DateTime.now()));

  @override
  void initState() {
    super.initState();
    if (!_notStarted) _load();
  }

  Future<void> _load({bool more = false}) async {
    final f = DateFormat('yyyy-MM-dd');
    setState(() => (loading = true, error = null));
    try {
      final j = await Services.api.get<Map>('clients/${widget.c.id}/checkins/', query: {
        'kind': kind,
        'range': 'custom',
        'from': f.format(_start),
        'to': f.format(_end),
        'page': more ? page + 1 : 1,
        'page_size': 50,
      });
      if (!mounted) return;
      setState(() {
        final got = [for (final r in (j['results'] as List? ?? const [])) r as Map];
        rows = more ? [...rows, ...got] : got;
        page = more ? page + 1 : 1;
        count = (j['count'] as num?)?.toInt() ?? rows.length;
        loading = false;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => (error = e.message, loading = false));
    }
  }

  void _open(int i) => openCpLog(context, widget.c, slot: kind, rows: rows, index: i, onChanged: _load);

  String _dailyLine(Map r) => [
        if (r['sleep'] != null) 'Sleep ${cpOne(r['sleep'] as num)} h',
        if ('${r['energy'] ?? ''}'.isNotEmpty) 'Energy ${r['energy']}',
        if ('${r['mood'] ?? ''}'.isNotEmpty) 'Mood ${r['mood']}',
        if (r['steps'] != null) '${cpNum(r['steps'] as num)} steps',
      ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final first = widget.c.first;
    if (_notStarted) {
      return EmptyState('Not started yet', icon: AppIcons.clipboard, sub: 'Check-ins $first sends during this package show here from ${_date(widget.p['start_date'])}.');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
      Row(children: [
        SegmentedTabs<String>(
          items: const [TabItem('weekly', 'Weekly'), TabItem('daily', 'Daily')],
          value: kind,
          onChanged: (v) {
            kind = v;
            _load();
          },
        ),
        const Spacer(),
        if (!loading && error == null) Text('${rows.where((r) => r['id'] != null).length} sent', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
      ]),
      if (loading && rows.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)))
      else if (error != null)
        EmptyState('Could not load the check-ins', icon: AppIcons.alert, sub: error, action: AppButton('Try again', onPressed: _load))
      else if (rows.isEmpty)
        EmptyState('No check-ins', icon: AppIcons.clipboard, sub: 'No ${kind == 'weekly' ? 'weekly' : 'daily'} check-ins were due during this package.')
      else ...[
        Container(
          decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: AppRadius.all(12)),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(children: [
            for (final (i, r) in rows.indexed)
              if (kind == 'weekly')
                AppRow(
                  title: 'Week ${r['week']}',
                  sub: cpWeeklyLine(r),
                  trailing: switch ('${r['status']}') {
                    'to_review' => const AppBadge('To review', tone: Tone.info),
                    'reviewed' => const AppBadge('Reviewed', tone: Tone.ok),
                    _ => const AppBadge('Missed', tone: Tone.bad),
                  },
                  chevron: true,
                  onTap: () => _open(i),
                )
              else
                AppRow(
                  title: cpDay(r['date']),
                  sub: r['id'] == null ? null : (_dailyLine(r).isEmpty ? 'Sent' : _dailyLine(r)),
                  trailing: r['id'] == null ? const AppBadge('Not sent', tone: Tone.bad) : (r['reviewed'] == true ? const AppBadge('Reviewed', tone: Tone.ok) : null),
                  chevron: r['id'] != null,
                  onTap: r['id'] == null ? null : () => _open(i),
                ),
          ]),
        ),
        if (rows.length < count) Align(alignment: Alignment.centerLeft, child: AppButton('Show more', size: BtnSize.sm, onPressed: loading ? null : () => _load(more: true))),
      ],
    ]);
  }
}

