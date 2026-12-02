import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../app/shell/page.dart';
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
import '../../../core/widgets/tooltip.dart';
import '../forms/forms_common.dart' show FmCheck;
import 'emails_common.dart';
import 'emails_editor.dart';

/// Admin → Emails & alerts (boards `Emails` + `EmailsMobile`, D-52). Three tabs:
/// - Client messages: the list of messages by group with a dot per channel; the editor (one tab per channel, Send by
///   switch, subject / title, message, variables, Reset to default or Delete template, Save); the preview for a sample
///   client and where the message is used. On a narrow screen the list opens the editor as its own view.
/// - Team alerts: which channels each team alert goes out on, quiet hours and the daily digest.
/// - Sender: the name, reply-to email and WhatsApp number clients see.
class EmailsScreen extends StatefulWidget {
  const EmailsScreen({super.key, this.tab});
  final String? tab;
  @override
  State<EmailsScreen> createState() => _EmailsScreenState();
}

class _EmailsScreenState extends State<EmailsScreen> {
  late String tab = switch (widget.tab) { 'alerts' => 'a', 'sender' => 's', _ => 't' };
  List<Map> tpls = [];
  List<Map> alerts = [];
  Map settings = {};
  bool loading = true;
  ApiError? error;

  // Client messages: rows whose On / Off switch is being saved.
  final busy = <String>{};

  // Sender
  final nameC = TextEditingController(), replyC = TextEditingController(), waC = TextEditingController();
  Map<String, String?> sErr = {};
  bool sSaving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final c in [nameC, replyC, waC]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    try {
      final r = await Future.wait([
        Services.api.get<List>('message-templates/'),
        Services.api.get<List>('team-alerts/'),
        Services.api.get<Map>('settings/notifications/'),
      ]);
      if (!mounted) return;
      setState(() {
        tpls = [for (final x in r[0] as List) x as Map];
        alerts = [for (final x in r[1] as List) x as Map];
        settings = r[2] as Map;
        error = null;
        loading = false;
        nameC.text = '${settings['sender_name'] ?? ''}';
        replyC.text = '${settings['reply_to_email'] ?? ''}';
        waC.text = '${settings['whatsapp_number'] ?? ''}';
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

  // ─────────────────────────────── Client messages: actions

  /// Access and Team messages (sign-in, invites) always go out: no Off for them.
  static bool _locked(Map t) => t['group'] == 'access' || t['group'] == 'team';

  void _replace(Map r) {
    if (!mounted) return;
    setState(() => tpls = [for (final x in tpls) x['key'] == r['key'] ? r : x]);
  }

  Future<void> _switch(Map t, bool v) async {
    final key = '${t['key']}';
    if (busy.contains(key)) return;
    setState(() {
      busy.add(key);
      t['on'] = v;
    });
    try {
      final r = await Services.api.patch<Map>('message-templates/${t['id']}/', {'on': v});
      if (!mounted) return;
      setState(() => busy.remove(key));
      _replace(r);
      showToast(context, v ? 'Message turned on' : 'Message turned off',
          sub: v ? '${t['name']} goes out again' : 'The app will not send ${t['name']}', action: 'Undo', onAction: () => _switch(r, !v));
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        busy.remove(key);
        t['on'] = !v;
      });
      showToast(context, 'Could not change it', sub: e.fields.values.firstOrNull?.first ?? e.message, kind: ToastKind.err);
    }
  }

  void _edit(Map t) => showTemplateEditor(context, t, settings, onChange: _replace, onDeleted: _deleted);

  void _deleted(Map t) {
    if (!mounted) return;
    setState(() => tpls = [for (final x in tpls) if (x['key'] != t['key']) x]);
    showToast(context, 'Message deleted', sub: '${t['name']}', action: 'Undo', onAction: () => _undoDelete(t));
  }

  Future<void> _undoDelete(Map t) async {
    final chans = t['channels'] as Map;
    try {
      await Services.api.post<Map>('message-templates/', {
        'key': t['key'],
        'name': t['name'],
        'group': t['group'],
        'channels': [for (final c in emChannels) if ((chans[c] as Map?)?['on'] == true) c],
        'texts': chans,
      });
      await load();
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not bring it back', sub: e.message, kind: ToastKind.err);
    }
  }

  Future<void> _new() async {
    final r = await showNewTemplate(context);
    if (r == null || !mounted) return;
    setState(() => tpls = [...tpls, r]);
    showToast(context, 'Message created', sub: 'Write the text, then use it in an automation');
    _edit(r);
  }

  // ─────────────────────────────── Page

  @override
  Widget build(BuildContext context) {
    final compact = compactTop(context);
    return StaffPage(
      onRefresh: load,
      header: PageTop(
              title: 'Emails & alerts',
              subWrap: true,
              sub: switch (tab) {
                'a' => 'Alerts for you and your trainers when something happens.',
                's' => 'Who clients see as the sender of emails and WhatsApp messages.',
                _ => 'The messages clients and trainers get, per channel. Change the words once and every send uses them.',
              },
              actions: [
                AppButton('Automations', icon: AppIcons.bolt, iconOnly: compact, tooltip: 'Automations', onPressed: () => context.go('/automations')),
                if (tab == 't') AppButton.primary('New template', icon: AppIcons.plus, iconOnly: compact, tooltip: 'New template', onPressed: _new),
              ],
            ),
      children: [
        Transform.translate(
            offset: const Offset(0, -6),
            child: UnderlineTabs<String>(
              pillCounts: true,
              gap: context.isPhone ? 20 : 24,
              items: [
                TabItem('t', 'Client messages', count: tpls.length),
                TabItem('a', 'Team alerts', count: alerts.length),
                const TabItem('s', 'Sender'),
              ],
              value: tab,
              onChanged: (v) => setState(() => tab = v),
            ),
          ),
        if (error != null && tpls.isEmpty)
          AppCard(child: EmptyState('Could not load Emails & alerts', sub: error!.message, action: AppButton('Try again', onPressed: load)))
        else if (loading && tpls.isEmpty)
          const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)))
        else
          LayoutBuilder(
            builder: (context, box) => switch (tab) {
              'a' => _alertsTab(box.maxWidth),
              's' => _senderTab(box.maxWidth),
              _ => _messagesTab(box.maxWidth),
            },
          ),
      ],
    );
  }

  // ─────────────────────────────── Client messages: one simple list (D-104)

  Widget _messagesTab(double cw) {
    if (tpls.isEmpty) {
      return AppCard(
        child: EmptyState('No messages yet', icon: AppIcons.mail, sub: 'Write a message once, then use it in any automation.', action: AppButton.primary('New template', icon: AppIcons.plus, onPressed: _new)),
      );
    }
    final phone = cw < 680;
    final groups = [
      for (final g in emGroups) (g.$2, [for (final t in tpls) if (t['group'] == g.$1) t]),
    ].where((g) => g.$2.isNotEmpty).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      for (final g in groups)
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(children: [
                Expanded(child: Text(g.$1.toUpperCase(), style: AppText.over)),
                Text('${g.$2.length}', style: AppText.s(12, W.w6, color: AppColors.muted)),
              ]),
            ),
            for (final t in g.$2) _row(t, phone),
          ]),
        ),
    ]);
  }

  /// One message: name, when it goes, channel icons, On / Off, Preview and Edit.
  Widget _row(Map t, bool phone) {
    final off = t['on'] == false;
    final locked = _locked(t);
    final chans = (t['channels'] as Map?) ?? const {};
    final icons = Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
      for (final c in emChannels)
        AppTooltip(
          message: '${emChannelLabel[c]} · ${(chans[c] as Map?)?['on'] == true ? 'on' : 'off'}',
          child: AppIcon(emChannelIcon[c]!, size: 16, color: (chans[c] as Map?)?['on'] == true && !off ? AppColors.accent : AppColors.line2),
        ),
    ]);
    final toggle = locked
        ? AppTooltip(message: 'Sign-in and team messages always go out', child: Text('Always on', style: AppText.s(12, W.w6, color: AppColors.muted)))
        : AppTooltip(message: off ? 'Turn on' : 'Turn off', child: AppToggle(value: !off, onChanged: busy.contains(t['key']) ? null : (v) => _switch(t, v)));
    final preview = AppIconButton(AppIcons.eye, tooltip: 'Preview', ghost: true, small: true, onPressed: () => showTemplatePreview(context, t, settings));
    final edit = AppButton('Edit', icon: AppIcons.edit, size: BtnSize.sm, onPressed: () => _edit(t));
    final words = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
      Row(spacing: 6, children: [
        Flexible(child: CutText('${t['name']}', maxLines: 1, style: AppText.s(13.5, W.w7, color: off ? AppColors.muted : AppColors.text))),
        if (t['is_custom'] == true) const AppBadge('Custom', tone: Tone.info, plain: true),
        if (off) const AppBadge('Off', plain: true),
      ]),
      Text('${t['when'] ?? ''}', maxLines: phone ? 2 : 1, overflow: TextOverflow.ellipsis, style: AppText.s(12, W.w5, color: AppColors.muted)),
    ]);
    return Hover(
      onTap: () => _edit(t),
      builder: (_, h, _) => Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: phone ? 12 : 10),
        decoration: BoxDecoration(color: h ? AppColors.hover : null, border: const Border(top: BorderSide(color: AppColors.line))),
        child: phone
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Expanded(child: words), toggle]),
                Row(spacing: 8, children: [icons, const Spacer(), preview, edit]),
              ])
            : Row(spacing: 16, children: [Expanded(child: words), icons, toggle, Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [preview, edit])]),
      ),
    );
  }

  // ─────────────────────────────── Team alerts

  Widget _alertsTab(double cw) {
    final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      _quietCard(),
      // Daily digest card hidden for now (Gautam 2026-10-23); it comes back with the Daily summary design.
      // _digestCard(),
    ]);
    if (cw < 820) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [_alertsCard(cw), side]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [Expanded(child: _alertsCard(cw)), SizedBox(width: 320, child: side)]);
  }

  bool get _allOn => alerts.isNotEmpty && alerts.every((a) => emChannels.every((c) => (a['channels'] as Map?)?[c] == true));

  Widget _alertsCard(double cw) {
    final phone = cw < 600;
    final cell = phone ? 50.0 : 92.0;
    final enable = AppButton(_allOn ? 'All channels on' : 'Enable all', size: BtnSize.sm, onPressed: _enableAll);
    Widget headCell(String t) => SizedBox(
          width: cell,
          child: Text(t, textAlign: TextAlign.center, maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: AppText.s(phone ? 10 : 12, W.w6, color: AppColors.text2)),
        );
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
          child: Builder(builder: (_) {
            final words = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text('Who gets notified, where', style: AppText.s(15, W.w8)),
              Text('Goes to you and the assigned trainer. Client messages are in the first tab.', style: AppText.s(12.5, W.w5, color: AppColors.muted, h: 1.4)),
            ]);
            // `.em-alh` wraps on a phone: the button goes under the words
            return phone
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [words, enable])
                : Row(spacing: 12, children: [Expanded(child: words), enable]);
          }),
        ),
        Container(
          color: AppColors.tableHead,
          padding: EdgeInsets.fromLTRB(phone ? 14 : 12, 9, phone ? 6 : 0, 9),
          child: Row(children: [
            Expanded(child: Text('Event', style: AppText.s(12, W.w6, color: AppColors.text2))),
            for (final c in emChannels) headCell(emChannelLabel[c]!),
          ]),
        ),
        for (final a in alerts)
          Container(
            padding: EdgeInsets.fromLTRB(phone ? 14 : 12, 8, phone ? 6 : 0, 8),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                  Text('${a['label']}', style: AppText.s(13.5, W.w7)),
                  Text('${a['description'] ?? ''}', style: AppText.s(12, W.w5, color: AppColors.muted)),
                ]),
              ),
              for (final c in emChannels)
                SizedBox(
                  width: cell,
                  child: Center(
                    child: AppTooltip(
                      message: '${a['label']} by ${emChannelLabel[c]}',
                      child: Hover(onTap: () => _toggleAlert(a, c), builder: (_, _, _) => FmCheck(on: (a['channels'] as Map?)?[c] == true, square: true)),
                    ),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }

  Future<void> _toggleAlert(Map a, String c) async {
    final before = Map<String, dynamic>.from(a['channels'] as Map);
    final next = {...before, c: before[c] != true};
    setState(() => a['channels'] = next);
    try {
      await Services.api.patch<Map>('team-alerts/${a['id']}/', {'channels': next});
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => a['channels'] = before);
      showToast(context, 'Could not change it', sub: e.message, kind: ToastKind.err);
    }
  }

  Future<void> _enableAll() async {
    if (_allOn) return;
    try {
      final r = await Services.api.post<List>('team-alerts/enable-all/');
      if (!mounted) return;
      setState(() => alerts = [for (final x in r) x as Map]);
      showToast(context, 'All channels on');
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not change it', sub: e.message, kind: ToastKind.err);
    }
  }

  Future<void> _patchSettings(Map<String, dynamic> body) async {
    final before = Map.of(settings);
    setState(() => settings = {...settings, ...body});
    try {
      final r = await Services.api.patch<Map>('settings/notifications/', body);
      if (mounted) setState(() => settings = r);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => settings = before);
      showToast(context, 'Could not save it', sub: e.message, kind: ToastKind.err);
    }
  }

  static String _hm(String v) => v.length >= 5 ? v.substring(0, 5) : v;

  static String _clock(String hm) {
    final p = hm.split(':');
    final h = int.tryParse(p.first) ?? 0, m = p.length > 1 ? p[1] : '00';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m ${h < 12 ? 'am' : 'pm'}';
  }

  Widget _timeSelect(String label, String key) {
    final cur = _hm('${settings[key] ?? '00:00'}');
    final times = [for (var i = 0; i < 48; i++) '${(i ~/ 2).toString().padLeft(2, '0')}:${i.isEven ? '00' : '30'}'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      Text(label, style: AppText.label),
      AppSelect(_clock(cur), entries: [
        for (final t in times) MenuEntry(_clock(t), selected: t == cur, onTap: () => _patchSettings({key: t})),
      ]),
    ]);
  }

  Widget _quietCard() {
    final on = settings['quiet_hours_on'] == true;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        emSideHead('Quiet hours', end: AppTooltip(message: on ? 'Turn quiet hours off' : 'Turn quiet hours on', child: AppToggle(value: on, onChanged: (v) => _patchSettings({'quiet_hours_on': v})))),
        Text('No push or WhatsApp at night. Emails wait in a queue.', style: AppText.s(12, W.w5, color: AppColors.muted, h: 1.5)),
        if (on)
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            Expanded(child: _timeSelect('From', 'quiet_start')),
            Expanded(child: _timeSelect('To', 'quiet_end')),
          ]),
      ]),
    );
  }

  // ignore: unused_element
  Widget _digestCard() {
    final d = '${settings['digest'] ?? 'off'}';
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        emSideHead('Daily digest'),
        SegmentedTabs<String>(
          expand: true,
          items: const [TabItem('off', 'Off'), TabItem('daily', 'Daily'), TabItem('weekly', 'Weekly')],
          value: d,
          onChanged: (v) => _patchSettings({'digest': v}),
        ),
        Text(
          d == 'off'
              ? 'No digest email.'
              : 'One email at 8:00 am with check-ins to review, at-risk clients and plans ending${d == 'weekly' ? ', every Monday.' : '.'}',
          style: AppText.s(12, W.w5, color: AppColors.muted, h: 1.5),
        ),
      ]),
    );
  }

  // ─────────────────────────────── Sender

  Widget _senderTab(double cw) {
    final form = AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: cw < 600 ? 14 : 18, vertical: cw < 600 ? 14 : 16),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
          child: Row(spacing: 12, children: [
            IconTile(AppIcons.send, size: 44, radius: 11, iconSize: 22, bg: AppColors.hbTones[0].$1, fg: AppColors.hbTones[0].$2),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Text('Sender identity', style: AppText.s(16, W.w7)),
                Text('Shown on every email and WhatsApp message to clients', style: AppText.s(12.5, W.w6, color: AppColors.muted)),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.all(cw < 600 ? 14 : 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            _sField(emReq('From name'), nameC, 'sender_name', 'Your gym or coaching name'),
            _sField(Text('Reply-to email', style: AppText.label), replyC, 'reply_to_email', 'Client replies to emails land here', keyboard: TextInputType.emailAddress),
            _sField(Text('WhatsApp display number', style: AppText.label), waC, 'whatsapp_number', 'Shown in the WhatsApp chat header', keyboard: TextInputType.phone),
          ]),
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: cw < 600 ? 14 : 18, vertical: 12),
          decoration: const BoxDecoration(
            color: AppColors.hbSaveBg,
            border: Border(top: BorderSide(color: AppColors.line)),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.card)),
          ),
          child: Row(children: [const Spacer(), AppButton.primary('Save', icon: AppIcons.check, loading: sSaving, onPressed: _saveSender)]),
        ),
      ]),
    );
    final see = AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        emSideHead('Clients see'),
        ListenableBuilder(
          listenable: Listenable.merge([nameC, replyC]),
          builder: (_, _) => Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.hbPhone, borderRadius: AppRadius.all(16)),
            child: EmMail(
              sender: nameC.text.trim().isEmpty ? 'Train With Vimal' : nameC.text.trim(),
              line: 'reply to ${replyC.text.trim()}',
              subject: 'Weekly check-in time, Sana',
              body: 'It takes 2 minutes: your weight, measurements and how the week went.',
            ),
          ),
        ),
      ]),
    );
    if (cw < 760) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [form, see]);
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [Expanded(child: form), SizedBox(width: 340, child: see)]),
      ),
    );
  }

  Widget _sField(Widget label, TextEditingController c, String key, String hint, {TextInputType? keyboard}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        label,
        AppTextField(controller: c, keyboard: keyboard, error: sErr[key], onChanged: (_) {
          if (sErr[key] != null) setState(() => sErr = {...sErr, key: null});
        }),
        if (sErr[key] == null) Text(hint, style: AppText.s(12, W.w5, color: AppColors.muted)),
      ]);

  Future<void> _saveSender() async {
    if (nameC.text.trim().isEmpty) return setState(() => sErr = {...sErr, 'sender_name': 'Add the name clients see.'});
    setState(() => sSaving = true);
    try {
      final r = await Services.api.patch<Map>('settings/notifications/', {
        'sender_name': nameC.text.trim(),
        'reply_to_email': replyC.text.trim(),
        'whatsapp_number': waC.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        settings = r;
        sSaving = false;
        sErr = {};
        waC.text = '${r['whatsapp_number'] ?? ''}';
      });
      showToast(context, 'Sender settings saved', sub: 'Used on every email and WhatsApp message');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        sSaving = false;
        sErr = {for (final k in ['sender_name', 'reply_to_email', 'whatsapp_number']) k: e.fields[k]?.first};
      });
      if (sErr.values.every((v) => v == null)) showToast(context, 'Could not save', sub: e.message, kind: ToastKind.err);
    }
  }
}
