import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/services.dart';
import '../../../app/shell/page.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/select.dart';
import '../../../core/widgets/tabs.dart';
import '../../../core/widgets/tooltip.dart';
import '../../../core/widgets/media.dart' show kNoticePictures;
import '../../library/lib_common.dart' show plural;
import '../../library/nutrition/meal_builder_sheets.dart' show NuStep;
import '../../trainer/client_profile/cp_content_drawers.dart' show DrDateBox, DrOpt, DrOpts, DrSwitch, drField;
import '../../trainer/me/me_pick.dart';
import '../emails/emails_common.dart' show EmPicture;
import 'automations_common.dart';

const _titleMax = 140, _bodyMax = 1000;
const _vars = [('{{first_name}}', 'First name'), ('{{coach_name}}', 'Coach name'), ('{{gym_name}}', 'Business name')];
const _chans = [('push', 'Push', 'On the phone'), ('in_app', 'In-app', 'In the bell'), ('email', 'Email', 'To their inbox')];

/// One-page automation (Probid 2 Dec, D-104): no step list. When to send (the trigger with a real date and time
/// picker), who gets it (all clients, a trainer's clients or picked clients), the title and message written here
/// with Push / In-app / Email, and one optional "send again after N days if the client has not responded".
/// Right: a preview with sample names and the whole automation in plain words. Old step automations still open
/// in [AutomationBuilderScreen].
class AutomationSimpleScreen extends StatefulWidget {
  const AutomationSimpleScreen({super.key, required this.id, this.data});
  final String id;

  /// The automation when the caller already loaded it.
  final Map? data;
  @override
  State<AutomationSimpleScreen> createState() => _AutomationSimpleScreenState();
}

class _AutomationSimpleScreenState extends State<AutomationSimpleScreen> {
  String? _id;
  bool get isNew => _id == null;
  bool loading = true, saving = false, dirty = false;
  ApiError? error;

  List<Map> forms = [], trainers = [], clients = [], templates = [];
  String tplName = ''; // the saved message the title / text came from (D-119)
  String image = '', imageUrl = ''; // picture in the email (D-119)
  bool uploading = false;
  final name = TextEditingController(), title = TextEditingController(), body = TextEditingController();
  final picked = ValueNotifier<Set<String>?>(<String>{});
  final q = ValueNotifier('');
  String status = 'draft', trigger = 'every_week', audience = 'all', trainer = '', trainerName = '';
  Map<String, Object?> cfg = auDefaults('every_week');
  Set<String> channels = {'push', 'in_app'};
  int resendDays = 0;
  Map<String, String?> errs = {};
  List<String> problems = [];

  @override
  void initState() {
    super.initState();
    _id = widget.id == 'new' ? null : widget.id;
    load();
  }

  @override
  void dispose() {
    for (final c in [name, title, body]) {
      c.dispose();
    }
    picked.dispose();
    q.dispose();
    _pf.dispose();
    _pickScroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await Future.wait<Object>([
        Services.api.get<Map>('forms/', query: {'page_size': '100'}),
        Services.api.get<Map>('trainers/', query: {'page_size': '100'}),
        Services.api.get<Map>('clients/send-notification/'),
        // Emails & alerts messages to start from (admin only: a trainer simply has none to pick)
        Services.api.get<List>('message-templates/').then<Object>((v) => v, onError: (_) => const <Object>[]),
        if (!isNew && widget.data == null) Services.api.get<Map>('automations/$_id/'),
      ]);
      if (!mounted) return;
      setState(() {
        forms = [for (final f in ((r[0] as Map)['results'] as List?) ?? const []) if ((f as Map)['status'] == 'published') f];
        trainers = [for (final t in ((r[1] as Map)['results'] as List?) ?? const []) if ((t as Map)['status'] == 'active') t];
        clients = [for (final c in ((r[2] as Map)['clients'] as List?) ?? const []) c as Map];
        templates = [
          for (final t in r[3] as List)
            if (!const {'access', 'team'}.contains((t as Map)['group'])) t,
        ]..sort((a, b) => (a['is_custom'] == true ? 0 : 1).compareTo(b['is_custom'] == true ? 0 : 1));
        if (!isNew) _fill(widget.data ?? r[4] as Map);
        loading = false;
      });
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          error = e;
          loading = false;
        });
      }
    }
  }

  void _fill(Map d) {
    name.text = '${d['name'] ?? ''}';
    title.text = '${d['title'] ?? ''}';
    body.text = '${d['body'] ?? ''}';
    status = '${d['status'] ?? 'draft'}';
    trigger = '${d['trigger'] ?? ''}'.isEmpty ? 'every_week' : '${d['trigger']}';
    cfg = {...auDefaults(trigger), ...((d['trigger_config'] as Map?) ?? const {}).cast<String, Object?>()};
    audience = '${d['audience'] ?? 'all'}';
    trainer = d['scope_trainer'] == null ? '' : '${d['scope_trainer']}';
    trainerName = '${d['scope_trainer_name'] ?? ''}';
    channels = {for (final c in (d['channels'] as List?) ?? const []) '$c'};
    resendDays = (d['resend_days'] as num?)?.toInt() ?? 0;
    image = '${d['image'] ?? ''}';
    imageUrl = '${d['image_url'] ?? ''}';
    picked.value = {for (final c in (d['audience_clients_detail'] as List?) ?? const []) '${(c as Map)['id']}'};
    // a picked client the coach can no longer see still shows, so saving does not drop them silently
    for (final c in (d['audience_clients_detail'] as List?) ?? const []) {
      if (const {'trainer', 'admin'}.contains((c as Map)['role'])) {
        if (!trainers.any((x) => '${x['id']}' == '${c['id']}')) trainers = [...trainers, c];
      } else if (!clients.any((x) => '${x['id']}' == '${c['id']}')) {
        clients = [...clients, c];
      }
    }
  }

  void _edit(VoidCallback f) => setState(() {
        f();
        dirty = true;
        problems = [];
      });

  // ─────────────────────────────── Words

  String get _who => switch (audience) {
        'trainer' => trainerName.isEmpty ? 'a trainer’s clients' : '$trainerName’s clients',
        'pick' => plural(picked.value!.length, 'picked person', 'picked people'),
        'trainers' => 'all trainers',
        'everyone' => 'all clients and trainers',
        _ => 'all clients',
      };

  /// Trainers in the audience: they only get schedule messages (server `SCHEDULE_TRIGGERS`).
  bool get _staffIn =>
      audience == 'trainers' || audience == 'everyone' || (audience == 'pick' && trainers.any((t) => picked.value!.contains('${t['id']}')));
  static const _schedule = {'every_day', 'every_week', 'on_date'};

  String get _plain {
    final ch = [for (final c in _chans) if (channels.contains(c.$1)) c.$2];
    final by = ch.isEmpty ? 'no channel yet' : ch.join(' and ');
    final t = title.text.trim().isEmpty ? 'your message' : '“${_readable(title.text.trim())}”';
    final again = resendDays > 0 ? ' If the client has not responded after ${plural(resendDays, 'day')}, it goes once more.' : '';
    return '${auStarts(trigger, cfg, formName: _formName)}, $_who get $t by $by.$again';
  }

  String get _formName => '${forms.where((f) => '${f['id']}' == '${cfg['form']}').firstOrNull?['name'] ?? ''}';

  /// {{first_name}} → [first name] in the plain-words line.
  String _readable(String s) => s.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (m) => '[${m[1]!.replaceAll('_', ' ')}]');

  String _sample(String s) => s
      .replaceAll('{{first_name}}', 'Riya')
      .replaceAll('{{coach_name}}', trainerName.isNotEmpty && audience == 'trainer' ? trainerName : 'Aman Verma')
      .replaceAll('{{gym_name}}', 'Train With Vimal');

  // ─────────────────────────────── Page

  @override
  Widget build(BuildContext context) {
    if (loading || error != null) {
      final gone = error?.status == 404;
      return StaffPage(children: [
        _crumb(),
        if (loading)
          Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)))
        else
          AppCard(
            child: EmptyState(gone ? 'This automation is gone' : 'Could not open this automation',
                icon: AppIcons.bolt,
                sub: gone ? 'It may have been deleted.' : error!.message,
                action: AppButton(gone ? 'Back to automations' : 'Try again', onPressed: gone ? () => context.go('/automations') : load)),
          ),
      ]);
    }
    final phone = context.isPhone;
    return StaffPage(children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 12 : 14, children: [_crumb(), _head(phone)]),
      if (problems.isNotEmpty) _problems(),
      LayoutBuilder(builder: (context, c) {
        final two = c.maxWidth >= 900;
        // Desktop: the people list sits on the right under In plain words (Probid 12 Dec 2026)
        final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [_when(phone), _whoCard(listHere: !two), _message(phone)]);
        final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          _preview(),
          _words(),
          if (two && audience == 'pick') _side(_admin ? 'Pick people' : 'Pick clients', [_pickList(maxHeight: 420)]),
        ]);
        if (!two) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [main, side]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [Expanded(child: main), SizedBox(width: 340, child: side)]);
      }),
    ]);
  }

  Widget _crumb() => Row(spacing: 6, children: [
        Hover(
          onTap: _cancel,
          builder: (_, h, _) => Text('Automations', style: AppText.s(13, W.w5, color: h ? AppColors.text : AppColors.muted)),
        ),
        AppIcon(AppIcons.chevronRight, size: 13, color: AppColors.chevron),
        Flexible(child: CutText(isNew ? 'New automation' : 'Edit automation', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w6))),
      ]);

  Widget _head(bool phone) {
    final w = MediaQuery.sizeOf(context).width;
    final size = phone ? 17.0 : (w * 0.02).clamp(20.0, 28.0);
    final head = name.text.trim().isEmpty ? (isNew ? 'New automation' : 'Automation') : name.text.trim();
    final on = AppButton.primary(status == 'on' ? 'Save and keep on' : 'Turn on', icon: AppIcons.bolt, loading: saving, expand: phone, onPressed: saving ? null : () => _save(turnOn: true));
    final cancel = AppButton('Cancel', expand: phone, onPressed: _cancel);
    final draft = AppButton('Save as draft', expand: phone, onPressed: saving ? null : () => _save(turnOn: false));
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
      Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(head, style: AppText.h1.copyWith(fontSize: size)),
        auBadge(status),
      ]),
      Text('When it goes, who gets it and what it says, on one page.', style: AppText.sub.copyWith(fontSize: phone ? 12 : 13)),
    ]);
    if (phone) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        text,
        on,
        Row(spacing: 8, children: [Expanded(child: cancel), Expanded(child: draft)]),
      ]);
    }
    return Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.end, children: [
      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: text),
      Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [cancel, draft, on]),
    ]);
  }

  Widget _problems() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: AppColors.warnBg, borderRadius: AppRadius.all(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
          Padding(padding: EdgeInsets.only(top: 1), child: AppIcon(AppIcons.alert, size: 16, color: AppColors.warnText)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
              Text('Not ready to turn on', style: AppText.s(13.5, W.w7, color: AppColors.warnText)),
              for (final p in problems) Text(p, style: AppText.s(13, W.w5, color: AppColors.warnText)),
            ]),
          ),
        ]),
      );

  Widget _card(String head, String sub, List<Widget> children) {
    final phone = context.isPhone;
    return AppCard(
      padding: EdgeInsets.symmetric(horizontal: phone ? 14 : 18, vertical: phone ? 14 : 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 12 : 14, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
          Text(head, style: AppText.s(15, W.w8)),
          Text(sub, style: AppText.descSm),
        ]),
        ...children,
      ]),
    );
  }

  // ─────────────────────────────── When

  Widget _when(bool phone) {
    final t = auTrigger(trigger);
    final fields = auFields[trigger] ?? const [];
    Widget sized(double w, Widget child) => phone ? child : SizedBox(width: w, child: child);
    void set(String k, Object? v) => _edit(() => cfg[k] = v);
    final nf = auNumbers[trigger];
    final settings = <Widget>[
      if (fields.contains('plan'))
        sized(
          300,
          drField(
            'Which plan',
            SegmentedTabs<String>(
              expand: phone,
              items: const [TabItem('any', 'Any plan'), TabItem('program', 'Program'), TabItem('meal_plan', 'Meal plan')],
              value: '${cfg['plan_type'] ?? 'any'}',
              onChanged: (v) => set('plan_type', v),
            ),
          ),
        ),
      if (fields.contains('day'))
        sized(
          364,
          drField(
            'Day',
            Row(spacing: phone ? 4 : 6, children: [
              for (final (i, d) in const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].indexed)
                Expanded(
                  child: Hover(
                    onTap: () => set('weekday', i),
                    builder: (_, h, _) {
                      final on = (cfg['weekday'] as num?)?.toInt() == i;
                      return Container(
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: on ? AppColors.accent : AppColors.card,
                          borderRadius: AppRadius.all(8),
                          border: Border.all(color: on ? AppColors.accent : (h ? AppColors.lineHover : AppColors.line2)),
                        ),
                        child: Text(d, style: AppText.s(phone ? 12 : 12.5, W.w6, color: on ? AppColors.onAccent : AppColors.text2)),
                      );
                    },
                  ),
                ),
            ]),
          ),
        ),
      if (fields.contains('date'))
        sized(
          220,
          drField(
            'Date',
            DrDateBox(DateTime.tryParse('${cfg['date'] ?? ''}'), placeholder: 'Pick a date', onPick: (d) => set('date', DateFormat('yyyy-MM-dd').format(d))),
            error: errs['date'],
          ),
        ),
      if (fields.contains('time')) sized(180, drField('Time', _timeBox())),
      if (nf != null)
        sized(260, () {
          final v = (cfg[nf.$1] as num?)?.toInt() ?? nf.$4;
          return drField(
            nf.$2,
            NuStep(
              value: v == 0 && auOnTheDay.contains(trigger) ? 'On the day' : '$v',
              unit: v == 0 && auOnTheDay.contains(trigger) ? '' : nf.$3,
              number: v.toDouble(),
              min: nf.$4.toDouble(),
              max: nf.$5.toDouble(),
              onSet: (x) => set(nf.$1, x.round().clamp(nf.$4, nf.$5)),
              onLess: v > nf.$4 ? () => set(nf.$1, (v - nf.$6).clamp(nf.$4, nf.$5)) : null,
              onMore: v < nf.$5 ? () => set(nf.$1, (v + nf.$6).clamp(nf.$4, nf.$5)) : null,
            ),
          );
        }()),
      if (fields.contains('form'))
        sized(
          280,
          drField(
            'Form',
            AppSelect(_formName.isEmpty ? 'Choose a form' : _formName, entries: [
              for (final f in forms) MenuEntry('${f['name']}', icon: AppIcons.clipboard, selected: '${f['id']}' == '${cfg['form']}', onTap: () => set('form', '${f['id']}')),
            ]),
          ),
        ),
    ];
    return _card('When to send', 'Pick what starts it. Dates and times are in your time zone.', [
      AppTextField(
        label: 'Automation name',
        controller: name,
        placeholder: 'e.g. Sunday plan reminder',
        error: errs['name'],
        formatters: [LengthLimitingTextInputFormatter(100)],
        onChanged: (_) => _edit(() => errs = {...errs, 'name': null}),
      ),
      drField(
        'Send it',
        AppSelect(t == null ? 'Pick what starts it' : t.$2, icon: t == null ? AppIcons.bolt : t.$5, entries: [
          for (final g in auGroups) ...[
            MenuEntry.header(g.$2),
            for (final x in auTriggers)
              if (x.$4 == g.$1)
                MenuEntry(x.$2, icon: x.$5, sub: x.$3, selected: x.$1 == trigger, onTap: () => _edit(() {
                      trigger = x.$1;
                      cfg = auDefaults(x.$1);
                    })),
          ],
        ]),
      ),
      if (settings.isNotEmpty)
        phone
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: settings)
            : Wrap(spacing: 16, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.end, children: settings),
      if (auTriggerNotes[trigger] case final n?) Text(n, style: AppText.s(12.5, W.w5, color: AppColors.text2)),
    ]);
  }

  TimeOfDay get _time {
    final p = '${cfg['time'] ?? '09:00'}'.split(':');
    return TimeOfDay(hour: int.tryParse(p.first) ?? 9, minute: p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  Widget _timeBox() => Hover(
        onTap: () async {
          final v = await showTimePicker(
            context: context,
            initialTime: _time,
            helpText: 'Send at',
            builder: (ctx, child) => Theme(
              data: Theme.of(ctx).copyWith(
                timePickerTheme: TimePickerThemeData(
                  dayPeriodColor: AppColors.accentSoft,
                  dayPeriodTextColor: AppColors.accentText,
                  hourMinuteColor: AppColors.sub,
                  hourMinuteTextColor: AppColors.text,
                  dialBackgroundColor: AppColors.sub,
                ),
              ),
              child: child!,
            ),
          );
          if (v != null) _edit(() => cfg['time'] = '${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}');
        },
        builder: (_, h, _) => Container(
          height: 36,
          padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
          decoration: BoxDecoration(color: AppColors.card, borderRadius: AppRadius.all(AppRadius.input), border: Border.all(color: h ? AppColors.lineHover : AppColors.line2)),
          child: Row(spacing: 8, children: [
            Expanded(child: Text(auClock(cfg['time']), style: AppText.s(13.5, W.w6))),
            AppIcon(AppIcons.clock, size: 15, color: AppColors.muted),
          ]),
        ),
      );

  // ─────────────────────────────── Who

  bool get _admin => Services.session.me?.role == Role.admin; // only the admin sends to trainers

  /// Pick people (Probid 12 Dec 2026, "ache se"): search, All / Trainers / Clients filter, select all shown, and
  /// roomy rows (avatar, name, role line, tick) with a soft fill when picked. Trainers only for the admin.
  final _pf = ValueNotifier('all'); // pick list filter: all / trainers / clients
  final _pickScroll = ScrollController();

  Widget _pickList({double maxHeight = 300}) {
    final admin = _admin;
    final staff = [if (admin) for (final t in trainers) {...t, 'role': 'trainer'}];
    final people = [...staff, ...clients];
    return ListenableBuilder(
      listenable: Listenable.merge([picked, q, _pf]),
      builder: (context, _) {
        final kind = admin ? _pf.value : 'clients';
        final pool = switch (kind) { 'trainers' => staff, 'clients' => clients, _ => people };
        final shown = pool.where((c) => q.value.isEmpty || '${c['full_name']}'.toLowerCase().contains(q.value)).toList();
        final ids = {for (final c in shown) '${c['id']}'};
        final all = ids.isNotEmpty && picked.value!.containsAll(ids);
        final n = picked.value!.length;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          AppSearchField(placeholder: admin ? 'Search clients and trainers' : 'Search clients', icon: AppIcons.search, onChanged: (v) => q.value = v.trim().toLowerCase()),
          if (admin)
            SegmentedTabs<String>(
              expand: true,
              items: [
                TabItem('all', 'All', count: people.length),
                TabItem('trainers', 'Trainers', count: staff.length),
                TabItem('clients', 'Clients', count: clients.length),
              ],
              value: _pf.value,
              onChanged: (v) => _pf.value = v,
            ),
          Row(children: [
            Expanded(
              child: Text(n == 0 ? 'Nobody picked yet' : '${plural(n, admin ? 'person' : 'client', admin ? 'people' : null)} picked',
                  style: AppText.s(12.5, W.w6, color: n == 0 ? AppColors.muted : AppColors.accentText)),
            ),
            if (shown.length > 1)
              Hover(
                onTap: () {
                  picked.value = all ? ({...picked.value!}..removeAll(ids)) : {...picked.value!, ...ids};
                  _edit(() {});
                },
                builder: (_, h, _) => Text(all ? 'Clear these' : 'Select all ${shown.length}',
                    style: AppText.s(12.5, W.w7, color: h ? AppColors.accentHover : AppColors.accentText)),
              ),
          ]),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(people.isEmpty ? 'There is nobody active yet.' : 'Nobody matches.', textAlign: TextAlign.center, style: AppText.s(13, W.w5, color: AppColors.muted)),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Scrollbar(
                controller: _pickScroll,
                thumbVisibility: shown.length * 58 > maxHeight,
                child: ListView.separated(
                  controller: _pickScroll,
                  shrinkWrap: true,
                  padding: EdgeInsets.only(right: shown.length * 58 > maxHeight ? 12 : 0),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (_, i) => _personRow(shown[i]),
                ),
              ),
            ),
        ]);
      },
    );
  }

  Widget _personRow(Map c) {
    final id = '${c['id']}', sel = picked.value!.contains(id);
    final coach = c['role'] == 'trainer';
    final sub = coach ? 'Trainer' : ('${c['trainer'] ?? ''}'.isEmpty ? 'Client' : 'Client · coach ${c['trainer']}');
    void flip() {
      picked.value = sel ? ({...picked.value!}..remove(id)) : {...picked.value!, id};
      _edit(() {});
    }

    return Hover(
      onTap: flip,
      builder: (_, h, _) => Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: sel ? AppColors.accentSoft : (h ? AppColors.hover : null),
          borderRadius: AppRadius.all(10),
          border: Border.all(color: sel ? AppColors.accent.withValues(alpha: .35) : AppColors.line),
        ),
        child: Row(spacing: 10, children: [
          AppAvatar('${c['full_name']}', size: 26, initials: '${c['initials'] ?? ''}', colors: AppColors.avatarCode('${c['avatar_color'] ?? 'c1'}')),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, spacing: 0, children: [
              CutText('${c['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w7)),
              CutText(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w5, color: coach ? AppColors.accentText : AppColors.muted)),
            ]),
          ),
          AppCheckbox(value: sel, size: 18, onChanged: (_) => flip()),
        ]),
      ),
    );
  }

  Widget _whoCard({bool listHere = true}) {
    final n = clients.length, nt = trainers.length;
    final admin = _admin;
    return _card('Who gets it', admin ? 'Only active people get it.' : 'Only active clients get it.', [
      DrOpts([
        DrOpt(title: 'All clients', sub: plural(n, 'active client'), on: audience == 'all', onTap: () => _edit(() => audience = 'all')),
        if (admin) ...[
          DrOpt(title: 'All trainers', sub: plural(nt, 'active trainer'), on: audience == 'trainers', onTap: () => _edit(() => audience = 'trainers')),
          DrOpt(
            title: 'Clients and trainers',
            sub: '${plural(n, 'client')} + ${plural(nt, 'trainer')}',
            on: audience == 'everyone',
            onTap: () => _edit(() => audience = 'everyone'),
          ),
        ],
        DrOpt(
          title: 'A trainer’s clients',
          sub: audience == 'trainer' && trainerName.isNotEmpty ? trainerName : 'Pick the trainer',
          on: audience == 'trainer',
          onTap: () => _edit(() => audience = 'trainer'),
        ),
        DrOpt(
          title: admin ? 'Pick people' : 'Pick clients',
          sub: picked.value!.isEmpty ? 'Choose who gets it' : '${plural(picked.value!.length, admin ? 'person' : 'client', admin ? 'people' : null)} picked',
          on: audience == 'pick',
          onTap: () => _edit(() => audience = 'pick'),
        ),
      ]),
      if (_staffIn && !_schedule.contains(trigger))
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: AppColors.warnBg, borderRadius: AppRadius.all(10)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: AppIcon(AppIcons.info, size: 15, color: AppColors.warnText)),
            Expanded(
              child: Text('Trainers get it only with Every day, Every week or On a date. Pick one of those in When to send, or send it to clients only.',
                  style: AppText.s(12.5, W.w5, color: AppColors.warnText, h: 1.4)),
            ),
          ]),
        ),
      if (audience == 'trainer')
        drField(
          'Trainer',
          AppSelect(trainer.isEmpty ? 'Choose a trainer' : trainerName, entries: [
            for (final t in trainers)
              MenuEntry('${t['full_name']}', selected: '${t['id']}' == trainer, onTap: () => _edit(() {
                    trainer = '${t['id']}';
                    trainerName = '${t['full_name']}';
                  })),
          ]),
        ),
      if (audience == 'pick' && listHere) _pickList(),
    ]);
  }

  // ─────────────────────────────── Message

  void _insert(String v) {
    final c = title.selection.isValid && _lastFocus == title ? title : body;
    final sel = c.selection.isValid ? c.selection : TextSelection.collapsed(offset: c.text.length);
    c.value = TextEditingValue(text: c.text.replaceRange(sel.start, sel.end, v), selection: TextSelection.collapsed(offset: sel.start + v.length));
    _edit(() {});
  }

  TextEditingController? _lastFocus;

  /// A saved message (Emails & alerts) fills the title, the text and its channels; it can still be changed here.
  void _useTemplate(Map t) {
    final ch = (t['channels'] as Map?) ?? const {};
    String pick(List<String> order, String key) {
      for (final c in order) {
        final v = '${(ch[c] as Map?)?[key] ?? ''}'.trim();
        if (v.isNotEmpty) return v;
      }
      return '';
    }

    final was = (title.text, body.text, {...channels}, tplName, image, imageUrl);
    final head = pick(['push', 'in_app'], 'title').isNotEmpty ? pick(['push', 'in_app'], 'title') : pick(['email'], 'subject');
    final text = pick(['in_app', 'push', 'email', 'whatsapp'], 'body');
    final on = {for (final c in _chans) if ((ch[c.$1] as Map?)?['on'] == true) c.$1};
    _edit(() {
      title.text = head.length > _titleMax ? head.substring(0, _titleMax) : head;
      body.text = text.length > _bodyMax ? text.substring(0, _bodyMax) : text;
      if (on.isNotEmpty) channels = on;
      tplName = '${t['name']}';
      if ('${t['image'] ?? ''}'.isNotEmpty) {
        image = '${t['image']}';
        imageUrl = '${t['image_url'] ?? ''}';
      }
      errs = {...errs, 'title': null, 'body': null, 'channels': null};
    });
    showToast(context, 'Message filled in', sub: 'From ${t['name']} · you can still change it here', action: 'Undo', onAction: () {
      if (!mounted) return;
      _edit(() {
        title.text = was.$1;
        body.text = was.$2;
        channels = was.$3;
        tplName = was.$4;
        image = was.$5;
        imageUrl = was.$6;
      });
    });
  }

  Widget _savedPick() => drField(
        'Use a saved message',
        AppSelect(
          tplName.isEmpty ? 'Pick a message from Emails & alerts' : tplName,
          icon: AppIcons.mail,
          entries: [
            if (templates.any((t) => t['is_custom'] == true)) const MenuEntry.header('Your messages'),
            for (final t in templates.where((t) => t['is_custom'] == true))
              MenuEntry('${t['name']}', icon: AppIcons.mail, selected: '${t['name']}' == tplName, onTap: () => _useTemplate(t)),
            if (templates.any((t) => t['is_custom'] != true)) const MenuEntry.header('Built-in'),
            for (final t in templates.where((t) => t['is_custom'] != true))
              MenuEntry('${t['name']}', icon: AppIcons.mail, selected: '${t['name']}' == tplName, onTap: () => _useTemplate(t)),
          ],
        ),
      );

  Widget _message(bool phone) => _card('Message', 'Write it here, or start from a saved message. The parts in {{ }} are filled in for each person.', [
        if (templates.isNotEmpty) _savedPick(),
        Focus(
          onFocusChange: (f) => f ? _lastFocus = title : null,
          child: AppTextField(
            label: 'Title',
            controller: title,
            placeholder: 'Hi {{first_name}}, your week is ready',
            error: errs['title'],
            hint: '${title.text.length} / $_titleMax',
            formatters: [LengthLimitingTextInputFormatter(_titleMax)],
            onChanged: (_) => _edit(() => errs = {...errs, 'title': null}),
          ),
        ),
        Focus(
          onFocusChange: (f) => f ? _lastFocus = body : null,
          child: AppTextField(
            label: 'Message',
            controller: body,
            placeholder: 'Coach {{coach_name}} has set your plan for this week. Open the app to see it.',
            error: errs['body'],
            hint: '${body.text.length} / $_bodyMax',
            maxLines: 7,
            minLines: 4,
            keyboard: TextInputType.multiline,
            formatters: [LengthLimitingTextInputFormatter(_bodyMax)],
            onChanged: (_) => _edit(() => errs = {...errs, 'body': null}),
          ),
        ),
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Add:', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
          for (final v in _vars)
            Hover(
              onTap: () => _insert(v.$1),
              builder: (_, h, _) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: h ? AppColors.accentSoft : AppColors.sub, borderRadius: AppRadius.all(99)),
                child: Text(v.$2, style: AppText.s(12.5, W.w6, color: AppColors.accentText)),
              ),
            ),
        ]),
        EmPicture(url: imageUrl, busy: uploading, onPick: _pickImage, onRemove: () => _edit(() => image = imageUrl = '')),
        drField(
          'Send by',
          Wrap(spacing: 20, runSpacing: 10, children: [
            for (final c in _chans)
              Hover(
                onTap: () => _edit(() {
                  channels.contains(c.$1) ? channels.remove(c.$1) : channels.add(c.$1);
                }),
                builder: (_, _, _) => Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                  AppCheckbox(value: channels.contains(c.$1), size: 18, onChanged: (_) => _edit(() {
                        channels.contains(c.$1) ? channels.remove(c.$1) : channels.add(c.$1);
                      })),
                  Text(c.$2, style: AppText.s(13.5, W.w7)),
                  Text(c.$3, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                ]),
              ),
          ]),
          error: errs['channels'],
        ),
        DrSwitch(
          title: 'Send again if there is no response',
          sub: 'Goes once more after the days below, unless the client sends a form or logs something first.',
          value: resendDays > 0,
          onChanged: (v) => _edit(() => resendDays = v ? 2 : 0),
        ),
        if (resendDays > 0)
          SizedBox(
            width: phone ? double.infinity : 260,
            child: drField(
              'Send again after',
              NuStep(
                value: '$resendDays',
                unit: resendDays == 1 ? 'day' : 'days',
                number: resendDays.toDouble(),
                min: 1,
                max: 30,
                onSet: (x) => _edit(() => resendDays = x.round().clamp(1, 30)),
                onLess: resendDays > 1 ? () => _edit(() => resendDays--) : null,
                onMore: resendDays < 30 ? () => _edit(() => resendDays++) : null,
              ),
            ),
          ),
      ]);

  // ─────────────────────────────── Side

  Widget _side(String head, List<Widget> children) => AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [Text(head, style: AppText.s(14, W.w8)), ...children]),
      );

  Widget _preview() {
    final t = _sample(title.text.trim()), b = _sample(body.text.trim());
    final empty = t.isEmpty && b.isEmpty;
    return _side('Preview', [
      Text('How Riya sees it', style: AppText.s(12, W.w5, color: AppColors.muted)),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.accent, borderRadius: AppRadius.all(7)),
            child: const AppIcon(AppIcons.bell, size: 15, color: AppColors.onAccent),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
              Text(empty ? 'Your title shows here' : (t.isEmpty ? 'No title yet' : t), style: AppText.s(13.5, W.w7, color: empty ? AppColors.muted : AppColors.text)),
              Text(empty ? 'And the message under it.' : b, maxLines: 6, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w5, color: AppColors.text2, h: 1.45)),
            ]),
          ),
        ]),
      ),
      if (imageUrl.isNotEmpty && (kNoticePictures || channels.contains('email')))
        ClipRRect(
          borderRadius: AppRadius.all(10),
          child: Image.network(imageUrl, height: 120, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
        ),
      if (channels.contains('email'))
        Text(imageUrl.isNotEmpty ? 'Email: the title is the subject; the picture and the message are in the email.' : 'Email: the title is the subject, the message is the email.',
            style: AppText.s(12, W.w5, color: AppColors.muted, h: 1.4)),
    ]);
  }

  Widget _words() => _side('In plain words', [
        Text(_plain, style: AppText.s(13.5, W.w5, h: 1.5)),
      ]);

  // ─────────────────────────────── Save

  Map<String, Object?> get _data => {
        'name': name.text.trim(),
        'simple': true,
        'trigger': trigger,
        'trigger_config': cfg,
        'title': title.text.trim(),
        'body': body.text.trim(),
        'channels': [for (final c in _chans) if (channels.contains(c.$1)) c.$1],
        'resend_days': resendDays,
        'audience': audience,
        'scope_trainer': audience == 'trainer' && trainer.isNotEmpty ? trainer : null,
        'audience_clients': audience == 'pick' ? picked.value!.toList() : <String>[],
        'image': image,
      };

  Future<void> _pickImage() async {
    final f = await pickDocument(ext: const ['jpg', 'jpeg', 'png', 'webp']);
    if (f == null || !mounted) return;
    setState(() => uploading = true);
    try {
      final r = await Services.api.upload<Map>('message-images/', FormData.fromMap({'image': MultipartFile.fromBytes(f.$2, filename: f.$1)}));
      if (!mounted) return;
      _edit(() {
        image = '${r['path']}';
        imageUrl = '${r['url']}';
      });
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not add the picture', sub: e.fields['image']?.first ?? e.message, kind: ToastKind.err);
    }
    if (mounted) setState(() => uploading = false);
  }

  Future<void> _save({required bool turnOn}) async {
    if (name.text.trim().length < 2) return setState(() => errs = {...errs, 'name': 'Name the automation.'});
    setState(() => saving = true);
    final wasNew = isNew;
    try {
      var r = isNew ? await Services.api.post<Map>('automations/', _data) : await Services.api.patch<Map>('automations/$_id/', _data);
      _id = '${r['id']}';
      if (turnOn) r = await Services.api.post<Map>('automations/$_id/turn-on/');
      if (!turnOn && r['status'] == 'on') r = await Services.api.post<Map>('automations/$_id/save-draft/');
      if (!mounted) return;
      setState(() {
        status = '${r['status']}';
        saving = false;
        dirty = false;
        problems = [];
      });
      showToast(context, turnOn ? 'Automation is on' : 'Saved as draft', sub: turnOn ? _plain : 'Turn it on when it is ready', kind: ToastKind.ok);
      // like the step builder: stay on it (a new one gets its own address)
      if (wasNew) context.go('/automations/$_id');
    } on ApiError catch (e) {
      if (!mounted) return;
      final probs = [for (final p in (e.fields['problems'] as List?) ?? const []) '$p'];
      setState(() {
        saving = false;
        problems = probs;
        errs = {for (final k in ['name', 'title', 'body', 'channels', 'trigger_config', 'audience_clients']) k: e.fields[k]?.first};
      });
      final shown = ['name', 'title', 'body', 'channels'].any((k) => errs[k] != null);
      if (probs.isEmpty && !shown) showToast(context, 'Could not save', sub: errs['audience_clients'] ?? errs['trigger_config'] ?? e.message, kind: ToastKind.err);
      if (probs.isNotEmpty && !isNew && mounted) setState(() => status = 'draft');
    }
  }

  Future<void> _cancel() async {
    if (dirty) {
      final ok = await confirmAction(context,
          title: 'Leave without saving?', body: 'Your changes to this automation are not saved.', confirm: 'Leave', danger: true, icon: AppIcons.alert);
      if (!ok || !mounted) return;
    }
    context.go('/automations');
  }
}

/// `/automations/<id>`: a one-page automation opens [AutomationSimpleScreen], an old step one its old builder
/// (Probid 2 Dec: old automations keep running and keep their editor). `?starter=` still opens the old builder.
class AutomationOpen extends StatefulWidget {
  const AutomationOpen({super.key, required this.id, this.starter, required this.oldBuilder});
  final String id;
  final String? starter;
  final Widget Function() oldBuilder;
  @override
  State<AutomationOpen> createState() => _AutomationOpenState();
}

class _AutomationOpenState extends State<AutomationOpen> {
  Map? data;
  ApiError? error;

  @override
  void initState() {
    super.initState();
    if (widget.id != 'new') _load();
  }

  Future<void> _load() async {
    try {
      final r = await Services.api.get<Map>('automations/${widget.id}/');
      if (mounted) setState(() => data = r);
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.id == 'new') return widget.starter != null ? widget.oldBuilder() : const AutomationSimpleScreen(id: 'new');
    if (error != null) return widget.oldBuilder(); // it shows the same "gone / try again" card
    if (data == null) {
      return StaffPage(children: [Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)))]);
    }
    return data!['simple'] == true ? AutomationSimpleScreen(id: widget.id, data: data) : widget.oldBuilder();
  }
}
