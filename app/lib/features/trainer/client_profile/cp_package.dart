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
import '../me/me_common.dart' show meField;
import 'cp_common.dart';
import 'cp_content_drawers.dart' show DrOpt, DrOpts;
import 'cp_model.dart';
import 'cp_plans.dart' show CpInfo;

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

  /// Open the builder: null = new package, a draft = edit it.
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

  Future<void> _record(Map p) async {
    final r = await showPackageRecord(context, c: c, p: p);
    if (r != null && mounted) {
      setState(() => page = r);
      showToast(context, 'Package saved', sub: '${p['name']}', kind: ToastKind.ok);
    }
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
            const AppIcon(AppIcons.alert, size: 16, color: AppColors.badText),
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
        _Current(cur, first: c.first, onEdit: () => _record(cur), onEnd: () => _end(cur)),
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
              for (final p in next) _Row(p, actions: [AppButton('Remove', size: BtnSize.sm, onPressed: () => _remove(p))], onTap: () => _record(p)),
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
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [for (final p in hist.take(6)) _Row(p, onTap: () => _record(p))]),
          ),
        ],
      ),
    ]);
  }
}

/// The running package: name + status, service type · week N of M, a progress bar of the days, dates, days left,
/// what it gives, price and amount paid.
class _Current extends StatelessWidget {
  const _Current(this.p, {required this.first, required this.onEdit, required this.onEnd});
  final Map p;
  final String first;
  final VoidCallback onEdit, onEnd;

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
            if (p['converted'] == true) CpInfo('Made from the plans $first already had. Edit details to set the price and payment.'),
          ]),
          Text(
              [if ('${p['service_type'] ?? ''}'.isNotEmpty) '${p['service_type']}', 'Week ${p['week'] ?? 1} of $weeks', if (moneyText(p['price']).isNotEmpty) moneyText(p['price'])]
                  .join(' · '),
              style: AppText.cap),
        ]),
      ),
      if (!phone) AppButton('Edit details', icon: AppIcons.edit, onPressed: onEdit),
      Builder(
        builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'More actions', onPressed: () => showAppMenu(b, width: 220, [
              MenuEntry('Edit details', icon: AppIcons.edit, onTap: onEdit),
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
          const Divider(height: 1, color: AppColors.line),
          Text('WHAT $first GETS'.toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.muted, ls: .6)),
          for (final (ic, l, v) in gives)
            Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
              AppIcon(ic, size: 15, color: AppColors.muted),
              SizedBox(width: 92, child: Text(l, style: AppText.s(13, W.w6, color: AppColors.text2))),
              Expanded(child: Text(v, style: AppText.s(13, W.w6, color: v == 'None' ? AppColors.muted : AppColors.text))),
            ]),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.p, {this.actions = const [], this.onTap});
  final Map p;
  final List<Widget> actions;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final (label, tone) = packageStatus('${p['status']}');
    return Hover(
      onTap: onTap,
      builder: (_, h, _) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(color: h ? AppColors.sub : AppColors.card, border: Border.all(color: AppColors.line), borderRadius: AppRadius.all(10)),
        child: Row(spacing: 10, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('${p['name']}', style: AppText.s(14, W.w7)),
                AppBadge(label, tone: tone, plain: true),
              ]),
              Text('${p['weeks']} weeks · ${_date(p['start_date'])} – ${_date(p['end_date'])}${moneyText(p['amount_paid']).isNotEmpty ? ' · paid ${moneyText(p['amount_paid'])}' : ''}',
                  style: AppText.cap),
            ]),
          ),
          ...actions,
        ]),
      ),
    );
  }
}

// ─────────────────────────────── Edit details (a scheduled / running / past package: its record only)

Future<Map?> showPackageRecord(BuildContext context, {required CpController c, required Map p}) {
  final name = TextEditingController(text: '${p['name'] ?? ''}');
  final amount = TextEditingController(text: p['amount_paid'] == null ? '' : '${num.tryParse('${p['amount_paid']}')?.round() ?? ''}');
  final price = TextEditingController(text: p['price'] == null ? '' : '${num.tryParse('${p['price']}')?.round() ?? ''}');
  final note = TextEditingController(text: '${p['note'] ?? ''}');
  var paidOn = p['paid_on'] == null ? null : DateTime.parse('${p['paid_on']}');
  var busy = false;
  String? err;
  return showAppModal<Map>(
    context,
    title: 'Package details',
    body: 'Name, price and payment are a record only; the plans change in their own tabs.',
    icon: AppIcons.archive,
    width: 480,
    content: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        meField('Package name', AppTextField(controller: name), error: err),
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(child: meField('Price (₹)', AppTextField(controller: price, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]))),
          Expanded(child: meField('Amount paid (₹)', AppTextField(controller: amount, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]))),
        ]),
        meField(
          'Payment date',
          DateBox(paidOn == null ? 'Not paid yet' : _d.format(paidOn!), onTap: () async {
            final t = DateUtils.dateOnly(DateTime.now());
            final v = await showDatePicker(context: ctx, initialDate: paidOn ?? t, firstDate: t.subtract(const Duration(days: 730)), lastDate: t);
            if (v != null) set(() => paidOn = v);
          }),
        ),
        meField('Note (only the team sees it)', AppTextField(controller: note, maxLines: 2, minLines: 2)),
      ]),
    ),
    actions: (ctx) => [
      AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop()),
      StatefulBuilder(
        builder: (ctx, set) => AppButton.primary('Save', icon: AppIcons.check, loading: busy, onPressed: busy
            ? null
            : () async {
                set(() => busy = true);
                try {
                  final r = await Services.api.patch<Map>('clients/${c.id}/packages/${p['id']}/', {
                    'name': name.text.trim(),
                    'price': price.text.trim().isEmpty ? null : price.text.trim(),
                    'amount_paid': amount.text.trim().isEmpty ? null : amount.text.trim(),
                    'paid_on': paidOn == null ? null : DateFormat('yyyy-MM-dd').format(paidOn!),
                    'note': note.text.trim(),
                  });
                  if (ctx.mounted) Navigator.of(ctx).pop(r);
                } on ApiError catch (e) {
                  set(() => busy = false);
                  err = e.fields['name']?.first;
                  if (ctx.mounted) showToast(ctx, 'Could not save', sub: e.message, kind: ToastKind.info);
                }
              }),
      ),
    ],
  ).whenComplete(() {
    name.dispose();
    amount.dispose();
    price.dispose();
    note.dispose();
  });
}

// ─────────────────────────────── the builder (opens in the tab, like the workout plan editor)

class PackageBuilder extends StatefulWidget {
  const PackageBuilder({super.key, required this.c, this.draft, required this.onClose});
  final CpController c;
  final Map? draft;
  final void Function(bool saved) onClose;

  @override
  State<PackageBuilder> createState() => _PackageBuilderState();
}

class _PackageBuilderState extends State<PackageBuilder> {
  CpController get c => widget.c;
  Map? get src => widget.draft;
  late final name = TextEditingController(text: '${src?['name'] ?? ''}');
  late final price = TextEditingController(text: src?['price'] == null ? '' : '${num.tryParse('${src!['price']}')?.round() ?? ''}');
  late final custom = TextEditingController(text: '${src?['weeks'] ?? 12}');
  late final amount = TextEditingController(text: src?['amount_paid'] == null ? '' : '${num.tryParse('${src!['amount_paid']}')?.round() ?? ''}');
  late final note = TextEditingController(text: '${src?['note'] ?? ''}');
  late int weeks = (src?['weeks'] as num?)?.toInt() ?? 12;
  late bool customOn = ![4, 12, 26].contains(weeks);
  late String service = '${src?['service_type'] ?? ''}';
  late String? program = src?['program'] as String?, meal = src?['meal_plan'] as String?, supp = src?['supplement_plan'] as String?;
  late Set<String> habits = {for (final h in (src?['habit_ids'] as List? ?? const [])) '$h'};
  late DateTime start = src?['start_date'] == null ? DateUtils.dateOnly(DateTime.now()) : DateTime.parse('${src!['start_date']}');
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
  String? _name(String k, String? id) => _l(k).where((x) => '${x['id']}' == id).firstOrNull?['name'] as String?;

  Map? get running => [for (final x in (page?['current'] as List? ?? const [])) x as Map].where((x) => x['id'] != src?['id']).firstOrNull;
  Map? get waiting => [for (final x in (page?['up_next'] as List? ?? const [])) x as Map].where((x) => x['id'] != src?['id']).firstOrNull;

  /// Another package runs (or one waits): this one starts after it, and stays a draft until its last 15 days.
  bool get mustDraft => waiting != null || (running != null && ((running!['days_left'] as num?)?.toInt() ?? 99) > 15);
  DateTime? get forcedStart {
    final last = waiting ?? running;
    return last == null ? null : DateTime.parse('${last['end_date']}').add(const Duration(days: 1));
  }

  DateTime get startShown => forcedStart ?? start;
  DateTime get endShown => startShown.add(Duration(days: 7 * weeks - 1));

  Future<void> _save({required bool draft}) async {
    err = {};
    if (name.text.trim().length < 2) err['name'] = 'Give the package a name.';
    if (weeks < 1 || weeks > 52) err['weeks'] = 'Pick 1 to 52 weeks.';
    if (program == null && meal == null && supp == null && habits.isEmpty) err['plans'] = 'Add at least one plan: workout, meal plan, supplements or habits.';
    if (err.isNotEmpty) return setState(() {});
    setState(() => busy = true);
    final d = DateFormat('yyyy-MM-dd');
    final body = {
      'name': name.text.trim(),
      'weeks': weeks,
      'price': price.text.trim().isEmpty ? null : price.text.trim(),
      'service_type': service,
      'program': program,
      'meal_plan': meal,
      'supplement_plan': supp,
      'habits': habits.toList(),
      if (forcedStart == null) 'start_date': d.format(start),
      'notify': notify,
      'amount_paid': amount.text.trim().isEmpty ? null : amount.text.trim(),
      'paid_on': paidOn == null ? null : d.format(paidOn!),
      'note': note.text.trim(),
    };
    try {
      if (src == null) {
        await Services.api.post('clients/${c.id}/packages/', {...body, 'draft': draft});
      } else {
        await Services.api.patch('clients/${c.id}/packages/${src!['id']}/', body);
        if (!draft) await Services.api.post('clients/${c.id}/packages/${src!['id']}/schedule/', const {});
      }
      if (!mounted) return;
      showToast(context, draft ? 'Saved as a draft' : 'Package assigned',
          sub: draft ? (running != null ? 'Schedule it in the last 15 days of ${running!['name']}' : '${name.text.trim()} is not assigned yet') : '${c.first} · starts ${DateFormat('d MMM').format(startShown)}',
          kind: ToastKind.ok);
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

  @override
  Widget build(BuildContext context) {
    if (loadErr != null) return CpError(loadErr!, onRetry: _load);
    if (opts == null || page == null) return const CpLoading();
    final phone = context.isPhone;
    final assignLabel = forcedStart != null ? 'Schedule package' : 'Assign package';
    final bar = phone
        ? Row(spacing: 8, children: [
            AppButton('Back', icon: AppIcons.chevronLeft, iconOnly: true, onPressed: () => widget.onClose(false)),
            Expanded(child: AppButton('Save as draft', loading: busy, expand: true, onPressed: busy ? null : () => _save(draft: true))),
          ])
        : Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 10, spacing: 8, children: [
            AppButton('Back to package', icon: AppIcons.chevronLeft, onPressed: () => widget.onClose(false)),
            Wrap(spacing: 8, runSpacing: 8, children: [
              AppButton('Cancel', onPressed: busy ? null : () => widget.onClose(false)),
              AppButton('Save as draft', onPressed: busy ? null : () => _save(draft: true)),
              AppButton.primary(assignLabel, icon: AppIcons.check, loading: busy, onPressed: busy || mustDraft ? null : () => _save(draft: false)),
            ]),
          ]);
    final progWeeks = (_l('programs').where((x) => '${x['id']}' == program).firstOrNull?['weeks'] as num?)?.toInt();
    Widget pick(String label, String k, String? v, void Function(String?) on, String none, AppIconData ic) => meField(
        label,
        AppSelect(_name(k, v) ?? none, icon: ic, entries: [
          MenuEntry(none, onTap: () => setState(() => on(null))),
          for (final x in _l(k)) MenuEntry('${x['name']}${x['weeks'] != null ? ' · ${x['weeks']} wk' : ''}', onTap: () => setState(() => on('${x['id']}'))),
        ]));
    final details = CpCard(
      title: 'Package details',
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        meField('Package name', AppTextField(controller: name, placeholder: '3 months · Gym', onChanged: (_) => err.remove('name')), error: err['name'], req: true),
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(child: meField('Price (₹)', AppTextField(controller: price, placeholder: '9000', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]), error: err['price'])),
          Expanded(
            child: meField(
                'Service type',
                AppSelect(service.isEmpty ? 'Pick one' : service, entries: [
                  for (final s in (opts!['service_types'] as List? ?? const [])) MenuEntry('$s', onTap: () => setState(() => service = '$s')),
                ])),
          ),
        ]),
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
      title: 'What comes with it',
      action: const CpInfo('Each plan starts on the package start date, not before.'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        pick('Workout plan', 'programs', program, (v) => program = v, 'No workout plan', AppIcons.dumbbell),
        if (progWeeks != null && weeks > progWeeks)
          Row(spacing: 6, children: [
            CpInfo('The plan has $progWeeks weeks; ${c.first} gets $weeks. The last ${weeks - progWeeks} are empty for you to fill in the Workout tab.'),
            Expanded(child: Text('${weeks - progWeeks} extra weeks, empty to fill', style: AppText.cap)),
          ]),
        pick('Meal plan', 'meal_plans', meal, (v) => meal = v, 'No meal plan', AppIcons.apple),
        pick('Supplements', 'supplement_plans', supp, (v) => supp = v, 'No supplements', AppIcons.pill),
        meField(
          'Habits',
          DrOpts([
            for (final h in _l('habits'))
              DrOpt(
                title: '${h['name']}',
                multi: true,
                on: habits.contains('${h['id']}'),
                onTap: () => setState(() => habits.contains('${h['id']}') ? habits.remove('${h['id']}') : habits.add('${h['id']}')),
              ),
          ]),
          hint: 'They replace ${c.first}\'s habits when the package starts.',
          error: err['plans'],
        ),
      ]),
    );
    final f = DateFormat('EEE, d MMM yyyy');
    final when = CpCard(
      title: 'Start and payment',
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
        meField(
          'Start date',
          DateBox(f.format(startShown), onTap: forcedStart != null
              ? null
              : () async {
                  final t = DateUtils.dateOnly(DateTime.now());
                  final v = await showDatePicker(context: context, initialDate: start.isBefore(t) ? t : start, firstDate: t, lastDate: t.add(const Duration(days: 92)));
                  if (v != null) setState(() => start = v);
                }),
          hint: 'Ends ${f.format(endShown)}. Meals, workouts, habits and supplements start this day, not before.',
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
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(
            child: meField('Amount paid (₹)', AppTextField(controller: amount, placeholder: price.text.isEmpty ? '0' : price.text, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
                error: err['amount_paid'], hint: 'A record only'),
          ),
          Expanded(
            child: meField(
              'Payment date',
              DateBox(paidOn == null ? 'Not paid yet' : DateFormat('d MMM yyyy').format(paidOn!), onTap: () async {
                final t = DateUtils.dateOnly(DateTime.now());
                final v = await showDatePicker(context: context, initialDate: paidOn ?? t, firstDate: t.subtract(const Duration(days: 365)), lastDate: t);
                if (v != null) setState(() => paidOn = v);
              }),
              error: err['paid_on'],
            ),
          ),
        ]),
        meField('Note (only the team sees it)', AppTextField(controller: note, placeholder: 'Anything to remember', maxLines: 2, minLines: 2)),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 14 : 16, children: [
      bar,
      Text(src == null ? 'New package for ${c.first}' : 'Edit draft · ${src!['name']}', style: AppText.h3),
      CpColumns(leftFlex: 7, rightFlex: 5, breakpoint: 860, left: [details, gives], right: [when]),
      if (phone)
        AppButton.primary(mustDraft ? 'Save as draft' : assignLabel, icon: AppIcons.check, expand: true, loading: busy, onPressed: busy ? null : () => _save(draft: mustDraft)),
    ]);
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
  const DateBox(this.text, {super.key, this.onTap});
  final String text;
  final VoidCallback? onTap;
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
            const AppIcon(AppIcons.calendar, size: 16, color: AppColors.muted),
          ]),
        ),
      );
}
