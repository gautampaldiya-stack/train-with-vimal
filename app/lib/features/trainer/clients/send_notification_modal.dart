import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tooltip.dart';
import '../../library/lib_common.dart' show plural;
import '../client_profile/cp_content_drawers.dart' show drEveryone, DrOpt, DrScrollList;
import '../me/me_common.dart' show meField;

const _titleMax = 50, _bodyMax = 500;

/// Tracker O (Probid 1 Dec): write a notification (title + message, Push and / or In-app) and send it.
/// - [clientId] given: to that one client (client profile → Send notification), with what was sent to them before.
/// - no [clientId]: Clients list → Send notification: "All clients" (a trainer: all his clients) or picked ones,
///   with the last sends below.
Future<void> showSendNotificationModal(BuildContext context, {String? clientId, String clientName = ''}) {
  final ctl = _SendCtl(clientId: clientId);
  ctl.load();
  final one = clientId != null;
  return showAppModal<void>(
    context,
    title: 'Send notification',
    body: one ? 'To $clientName. It shows in the app’s bell and, with Push on, on the phone.' : 'To all your clients or the ones you pick. It shows in the app’s bell and, with Push on, on the phone.',
    icon: AppIcons.bell,
    width: 540,
    content: (ctx) => _SendBody(ctl: ctl, clientName: clientName),
    actions: (ctx) => [
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      ListenableBuilder(
        listenable: ctl,
        builder: (_, _) => AppButton.primary(
          ctl.sendLabel,
          icon: AppIcons.send,
          loading: ctl.sending,
          expand: ctx.isPhone,
          onPressed: ctl.sending ? null : () => ctl.send(ctx, clientName),
        ),
      ),
    ],
  ).whenComplete(ctl.dispose);
}

class _SendCtl extends ChangeNotifier {
  _SendCtl({this.clientId});
  final String? clientId;
  final title = TextEditingController(), body = TextEditingController();
  final picked = ValueNotifier<Set<String>?>(<String>{});
  final q = ValueNotifier('');
  bool push = true, inApp = true, all = true, sending = false, loading = true, disposed = false;
  String? titleErr, bodyErr, otherErr;
  ApiError? error;
  List<Map> clients = const [], history = const [];

  bool get one => clientId != null;
  int get count => one ? 1 : (all ? clients.length : picked.value!.length);
  String get sendLabel => one || count == 0 ? 'Send' : 'Send to ${plural(count, 'client')}';

  void _tell() {
    if (!disposed) notifyListeners();
  }

  Future<void> load() async {
    try {
      if (one) {
        history = [for (final x in await Services.api.get<List>('clients/$clientId/notifications/')) x as Map];
      } else {
        final r = await Services.api.get<Map>('clients/send-notification/');
        clients = [for (final x in (r['clients'] as List? ?? const [])) x as Map];
        history = [for (final x in (r['history'] as List? ?? const [])) x as Map];
      }
      error = null;
    } on ApiError catch (e) {
      error = e;
    }
    loading = false;
    _tell();
  }

  void set(VoidCallback f) {
    f();
    _tell();
  }

  Future<void> send(BuildContext ctx, String clientName) async {
    titleErr = title.text.trim().length < 2 ? 'Write a title.' : null;
    bodyErr = body.text.trim().length < 2 ? 'Write the message.' : null;
    otherErr = !push && !inApp
        ? 'Pick Push, In-app or both.'
        : (!one && !all && picked.value!.isEmpty ? 'Pick at least one client, or choose All clients.' : null);
    if (titleErr != null || bodyErr != null || otherErr != null) return _tell();
    sending = true;
    _tell();
    final data = {
      'title': title.text.trim(),
      'body': body.text.trim(),
      'channels': [if (push) 'push', if (inApp) 'in_app'],
      if (!one) 'all': all,
      if (!one && !all) 'clients': picked.value!.toList(),
    };
    try {
      final r = await Services.api.post<Map>(one ? 'clients/$clientId/notifications/' : 'clients/send-notification/', data);
      if (!ctx.mounted) return;
      final n = (r['sent'] as num?)?.toInt() ?? 1;
      Navigator.of(ctx).pop();
      showToast(ctx, 'Notification sent', sub: one ? '$clientName gets it now' : '${plural(n, 'client')} get it now', kind: ToastKind.ok);
    } on ApiError catch (e) {
      sending = false;
      titleErr = e.field('title');
      bodyErr = e.field('body');
      otherErr = e.field('channels') ?? e.field('clients') ?? (titleErr == null && bodyErr == null ? e.shown : null);
      _tell();
    }
  }

  @override
  void dispose() {
    disposed = true;
    title.dispose();
    body.dispose();
    picked.dispose();
    q.dispose();
    super.dispose();
  }
}

class _SendBody extends StatelessWidget {
  const _SendBody({required this.ctl, required this.clientName});
  final _SendCtl ctl;
  final String clientName;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ctl,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          if (!ctl.one) _who(context),
          AppTextField(
            label: 'Title',
            controller: ctl.title,
            placeholder: 'Gym closed on Sunday',
            error: ctl.titleErr,
            hint: '${ctl.title.text.length} / $_titleMax',
            formatters: [LengthLimitingTextInputFormatter(_titleMax)],
            onChanged: (_) => ctl.set(() => ctl.titleErr = null),
          ),
          AppTextField(
            label: 'Message',
            controller: ctl.body,
            placeholder: 'Write what the client should know',
            error: ctl.bodyErr,
            hint: '${ctl.body.text.length} / $_bodyMax${ctl.push && ctl.body.text.length > 120 ? ' · the phone shows the first lines, the app shows all' : ''}',
            maxLines: 6,
            minLines: 4,
            keyboard: TextInputType.multiline,
            formatters: [LengthLimitingTextInputFormatter(_bodyMax)],
            onChanged: (_) => ctl.set(() => ctl.bodyErr = null),
          ),
          meField(
            'Send by',
            Wrap(spacing: 20, runSpacing: 8, children: [
              _check('Push', 'On the phone', ctl.push, (v) => ctl.set(() => ctl.push = v)),
              _check('In-app', 'In the bell', ctl.inApp, (v) => ctl.set(() => ctl.inApp = v)),
            ]),
          ),
          if (ctl.otherErr != null) Text(ctl.otherErr!, style: AppText.s(12.5, W.w6, color: AppColors.badText)),
          _history(context),
        ]),
      );

  Widget _check(String t, String sub, bool v, ValueChanged<bool> on) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => on(!v),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            AppCheckbox(value: v, size: 18, onChanged: on),
            Text(t, style: AppText.s(13.5, W.w7)),
            Text(sub, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
          ]),
        ),
      );

  Widget _who(BuildContext context) {
    final me = Services.session.me?.role == Role.admin;
    if (ctl.loading) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)));
    if (ctl.error != null) return EmptyState('Could not load your clients', sub: ctl.error!.message, action: AppButton('Try again', onPressed: ctl.load));
    final n = ctl.clients.length;
    return meField(
      'Send to',
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        DrOpt(
          title: me ? 'All clients' : 'All my clients',
          sub: '${plural(n, 'active client')} get it',
          on: ctl.all,
          onTap: () => ctl.set(() {
            ctl.all = true;
            ctl.otherErr = null;
          }),
        ),
        DrOpt(
          title: 'Pick clients',
          sub: ctl.all || ctl.picked.value!.isEmpty ? 'Choose who gets it' : '${plural(ctl.picked.value!.length, 'client')} picked',
          on: !ctl.all,
          onTap: () => ctl.set(() {
            ctl.all = false;
            ctl.otherErr = null;
          }),
        ),
        if (!ctl.all)
          ListenableBuilder(
            listenable: Listenable.merge([ctl.picked, ctl.q]),
            builder: (context, _) {
              final rows = ctl.clients.where((c) => ctl.q.value.isEmpty || '${c['full_name']}'.toLowerCase().contains(ctl.q.value)).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                AppSearchField(placeholder: 'Search clients', icon: AppIcons.search, onChanged: (v) => ctl.q.value = v.trim().toLowerCase()),
                if (rows.isEmpty)
                  Text(n == 0 ? 'You have no active clients yet.' : 'No client matches.', style: AppText.s(13, W.w5, color: AppColors.muted))
                else
                  DrScrollList(rows: 5, [
                    if (rows.length > 1) drEveryone(rows, ctl.picked, searching: ctl.q.value.isNotEmpty),
                    for (final c in rows)
                      () {
                        final id = '${c['id']}', sel = ctl.picked.value!.contains(id);
                        return DrOpt(
                          title: '${c['full_name']}',
                          sub: me ? '${c['trainer'] ?? ''}'.isEmpty ? 'No trainer' : '${c['trainer']}' : null,
                          multi: true,
                          on: sel,
                          thumb: AppAvatar('${c['full_name']}', size: 28, initials: '${c['initials'] ?? ''}', colors: AppColors.avatarCode('${c['avatar_color'] ?? 'c1'}')),
                          onTap: () {
                            ctl.picked.value = sel ? ({...ctl.picked.value!}..remove(id)) : {...ctl.picked.value!, id};
                            ctl.set(() => ctl.otherErr = null);
                          },
                        );
                      }(),
                  ]),
              ]);
            },
          ),
      ]),
    );
  }

  Widget _history(BuildContext context) {
    if (ctl.loading || ctl.error != null && ctl.one) return const SizedBox.shrink();
    final rows = ctl.history;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      Text('Sent before', style: AppText.label),
      if (rows.isEmpty)
        Text(ctl.one ? 'Nothing sent to $clientName yet.' : 'Nothing sent yet.', style: AppText.s(12.5, W.w5, color: AppColors.muted))
      else
        Container(
          constraints: const BoxConstraints(maxHeight: 230),
          decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: AppRadius.all(10)),
          child: ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: rows.length,
            separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.line),
            itemBuilder: (_, i) => _sent(rows[i]),
          ),
        ),
    ]);
  }

  Widget _sent(Map r) {
    final at = DateTime.tryParse('${r['sent_at'] ?? ''}')?.toLocal();
    final chans = [for (final c in (r['channels'] as List? ?? const [])) c == 'push' ? 'Push' : 'In-app'].join(' + ');
    final count = (r['count'] as num?)?.toInt() ?? 1;
    final who = ctl.one ? '' : (count == 1 && '${r['client'] ?? ''}'.isNotEmpty ? 'To ${r['client']}' : 'To ${plural(count, 'client')}');
    final by = '${r['sent_by'] ?? ''}';
    final push = '${r['push'] ?? ''}';
    final line = [
      if (at != null) DateFormat('d MMM, h:mm a').format(at),
      ?(who.isEmpty ? null : who),
      chans,
      ?(by.isEmpty ? null : 'by $by'),
      ?(push == 'skipped' ? 'no phone app' : null),
      ?(ctl.one && r['read'] == true ? 'read' : null),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
        CutText('${r['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w7)),
        CutText('${r['body']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.text2, h: 1.4)),
        Text(line, style: AppText.s(11.5, W.w5, color: AppColors.muted)),
      ]),
    );
  }
}
