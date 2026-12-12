import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tabs.dart';
import '../../../core/widgets/tooltip.dart';
import '../../trainer/client_profile/cp_content_drawers.dart' show DrSwitch;
import '../forms/forms_common.dart' show FmNote;
import '../../trainer/me/me_pick.dart';
import 'emails_common.dart';

/// Emails & alerts, simple list (D-104): the Edit drawer and the Preview modal of one message.

/// The icon of a channel on the list row and in the drawer.
const emChannelIcon = {'email': AppIcons.mail, 'push': AppIcons.bell, 'whatsapp': AppIcons.whatsapp, 'in_app': AppIcons.mobile};

Map<String, Map<String, dynamic>> emCopy(Map? m) => {
      for (final c in emChannels)
        c: {'on': false, 'subject': '', 'title': '', 'body': '', ...Map<String, dynamic>.from(jsonDecode(jsonEncode(m?[c] ?? {})) as Map)},
    };

/// The state of one Edit drawer. The body and the footer both listen to it.
class _Ed extends ChangeNotifier {
  _Ed(this.tpl)
      : chans = emCopy(tpl['channels'] as Map?),
        image = '${tpl['image'] ?? ''}',
        imageUrl = '${tpl['image_url'] ?? ''}' {
    ch = chans['push']!['on'] == true ? 'push' : emChannels.firstWhere((c) => chans[c]!['on'] == true, orElse: () => 'email');
    same = _allSame();
    headF.addListener(() => headF.hasFocus ? lastHead = true : null);
    bodyF.addListener(() => bodyF.hasFocus ? lastHead = false : null);
    fill();
  }

  Map tpl;
  Map<String, Map<String, dynamic>> chans;
  late String ch;
  String? headErr, bodyErr;
  bool saving = false, dirty = false, lastHead = false;
  final headC = TextEditingController(), bodyC = TextEditingController();
  final headF = FocusNode(), bodyF = FocusNode();

  Map<String, dynamic> get cur => chans[ch]!;

  /// The picture in the email (D-119): storage path + its link for the preview.
  String image, imageUrl;
  bool uploading = false;

  Future<void> pickImage(BuildContext context) async {
    final f = await pickDocument(ext: const ['jpg', 'jpeg', 'png', 'webp']);
    if (f == null) return;
    uploading = true;
    notifyListeners();
    try {
      final r = await Services.api.upload<Map>('message-images/', FormData.fromMap({'image': MultipartFile.fromBytes(f.$2, filename: f.$1)}));
      image = '${r['path']}';
      imageUrl = '${r['url']}';
      dirty = true;
    } on ApiError catch (e) {
      if (context.mounted) showToast(context, 'Could not add the picture', sub: e.fields['image']?.first ?? e.message, kind: ToastKind.err);
    }
    uploading = false;
    notifyListeners();
  }

  void dropImage() {
    image = imageUrl = '';
    dirty = true;
    notifyListeners();
  }

  /// One text for every channel (Probid / Vimal 12 Dec 2026: "ek baar daalo, sab me same"). On by default when the
  /// channels that are on already say the same thing (a new message has none yet); off = each channel its own.
  late bool same;

  bool _allSame() {
    final on = [for (final c in emChannels) if (chans[c]!['on'] == true) c];
    if (on.isEmpty) return true;
    final b = '${chans[on.first]!['body']}'.trim();
    final heads = {for (final c in on) if (c != 'whatsapp') '${chans[c]![emHeadKey(c)]}'.trim()};
    return on.every((c) => '${chans[c]!['body']}'.trim() == b) && heads.length <= 1;
  }

  /// The channels the shared text is for: the ones that are on (all of them while none is).
  List<String> get onChannels {
    final on = [for (final c in emChannels) if (chans[c]!['on'] == true) c];
    return on.isEmpty ? emChannels : on;
  }

  /// With one text, the shortest limit of the channels that are on (Push allows 120).
  int get bodyLimit => same ? onChannels.map((c) => emBodyLimit[c]!).reduce((a, b) => a < b ? a : b) : emBodyLimit[ch]!;

  void setSame(bool v) {
    same = v;
    if (v) {
      // the text on screen goes to every channel (WhatsApp has no title: Push's title then)
      final body = '${cur['body'] ?? ''}';
      final head = ch == 'whatsapp' ? '${chans['push']!['title'] ?? ''}' : '${cur[emHeadKey(ch)] ?? ''}';
      for (final c in emChannels) {
        chans[c]!['body'] = body;
        if (c != 'whatsapp') chans[c]![emHeadKey(c)] = head;
      }
    }
    dirty = true;
    headErr = bodyErr = null;
    notifyListeners();
  }

  void touch() => notifyListeners();

  void fill() {
    headC.text = '${cur[emHeadKey(ch)] ?? ''}';
    bodyC.text = '${cur['body'] ?? ''}';
  }

  void channel(String c) {
    ch = c;
    headErr = bodyErr = null;
    fill();
    notifyListeners();
  }

  void edit(String field, String v) {
    if (same) {
      for (final c in emChannels) {
        if (field == 'body') {
          chans[c]!['body'] = v;
        } else if (c != 'whatsapp') {
          chans[c]![emHeadKey(c)] = v;
        }
      }
    }
    cur[field] = v;
    dirty = true;
    if (field == 'body') {
      bodyErr = null;
    } else {
      headErr = null;
    }
    notifyListeners();
  }

  void toggle(bool v) {
    cur['on'] = v;
    dirty = true;
    headErr = bodyErr = null;
    notifyListeners();
  }

  void retire() {
    // The drawer is still sliding out when its future ends: free the fields after that.
    Future.delayed(const Duration(seconds: 1), () {
      headC.dispose();
      bodyC.dispose();
      headF.dispose();
      bodyF.dispose();
      dispose();
    });
  }
}

/// Opens the Edit drawer (title, message, email subject and channels). [onChange] gets the saved or reset message;
/// [onDeleted] runs after a custom message is deleted.
Future<void> showTemplateEditor(BuildContext context, Map tpl, Map settings, {required ValueChanged<Map> onChange, required ValueChanged<Map> onDeleted}) async {
  final ed = _Ed(tpl);
  final custom = tpl['is_custom'] == true;

  Future<void> save(BuildContext ctx) async {
    if (!emChannels.any((c) => ed.chans[c]!['on'] == true)) {
      showToast(ctx, 'Keep one channel on', sub: 'A message needs at least one', kind: ToastKind.err);
      return;
    }
    if (ed.same && '${ed.cur['body']}'.length > ed.bodyLimit) {
      ed.bodyErr = 'Keep it under ${ed.bodyLimit} characters (Push is short), or turn off "Same text on every channel".';
      ed.touch();
      return;
    }
    for (final c in emChannels) {
      final x = ed.chans[c]!;
      if (x['on'] != true) continue;
      final noHead = c == 'email' && '${x['subject']}'.trim().isEmpty;
      final noBody = '${x['body']}'.trim().isEmpty;
      if (noHead || noBody) {
        if (c != ed.ch) ed.channel(c);
        ed.headErr = noHead ? 'Add a subject.' : null;
        ed.bodyErr = noBody ? 'Write the text, or turn this channel off.' : null;
        ed.touch();
        return;
      }
    }
    ed.saving = true;
    ed.touch();
    try {
      final r = await Services.api.patch<Map>('message-templates/${ed.tpl['id']}/', {'channels': ed.chans, 'image': ed.image});
      ed.saving = false;
      ed.dirty = false;
      onChange(r);
      if (!ctx.mounted) return;
      Navigator.of(ctx).pop();
      showToast(context, 'Message saved', sub: '${r['name']}');
    } on ApiError catch (e) {
      ed.saving = false;
      ed.touch();
      if (ctx.mounted) showToast(ctx, 'Could not save', sub: e.fields.values.firstOrNull?.first ?? e.message, kind: ToastKind.err);
    }
  }

  Future<void> reset(BuildContext ctx) async {
    try {
      final r = await Services.api.post<Map>('message-templates/${ed.tpl['id']}/reset/');
      ed.tpl = r;
      ed.chans = emCopy(r['channels'] as Map?);
      ed.image = '${r['image'] ?? ''}';
      ed.imageUrl = '${r['image_url'] ?? ''}';
      ed.dirty = false;
      ed.headErr = ed.bodyErr = null;
      ed.fill();
      ed.touch();
      onChange(r);
      if (ctx.mounted) showToast(ctx, 'Default text restored', sub: '${r['name']}');
    } on ApiError catch (e) {
      if (ctx.mounted) showToast(ctx, 'Could not restore it', sub: e.message, kind: ToastKind.err);
    }
  }

  Future<void> delete(BuildContext ctx) async {
    final ok = await confirmAction(ctx,
        title: 'Delete this message?', body: '${ed.tpl['name']} is removed for good. Automations cannot use it any more.', confirm: 'Delete', danger: true, icon: AppIcons.trash);
    if (!ok || !ctx.mounted) return;
    try {
      await Services.api.delete('message-templates/${ed.tpl['id']}/');
      if (ctx.mounted) Navigator.of(ctx).pop();
      onDeleted(ed.tpl);
    } on ApiError catch (e) {
      if (ctx.mounted) showToast(ctx, 'Could not delete it', sub: e.message, kind: ToastKind.err);
    }
  }

  Widget foot(BuildContext ctx) => ListenableBuilder(
        listenable: ed,
        builder: (_, _) => Row(spacing: 10, children: [
          if (custom)
            AppButton('Delete', icon: AppIcons.trash, kind: BtnKind.textDanger, onPressed: () => delete(ctx))
          else
            AppButton('Reset to default', icon: AppIcons.restart, kind: BtnKind.text, onPressed: () => reset(ctx)),
          Expanded(child: CutText(ed.dirty ? 'Not saved yet' : '', maxLines: 1, textAlign: TextAlign.right, style: AppText.s(12.5, W.w6, color: AppColors.muted))),
          AppButton.primary('Save', icon: AppIcons.check, loading: ed.saving, onPressed: () => save(ctx)),
        ]),
      );

  await showAppDrawer<void>(
    context,
    title: '${tpl['name']}',
    sub: 'Sent: ${tpl['when'] ?? ''}',
    icon: AppIcons.mail,
    wide: true,
    builder: (ctx) => _EdBody(ed: ed, settings: settings),
    footer: (ctx) => [if (ctx.isPhone) foot(ctx) else Expanded(child: foot(ctx))],
  );
  ed.retire();
}

class _EdBody extends StatelessWidget {
  const _EdBody({required this.ed, required this.settings});
  final _Ed ed;
  final Map settings;

  void _insertVar(BuildContext context, String v) {
    final ch = ed.ch;
    final head = ed.lastHead && ch != 'whatsapp';
    final ctl = head ? ed.headC : ed.bodyC;
    final limit = head ? emSubjectLimit : ed.bodyLimit;
    final add = '{{$v}}';
    final t = ctl.text, s = ctl.selection;
    final at = s.isValid ? s.start : t.length, end = s.isValid ? s.end : t.length;
    final pre = at > 0 && t[at - 1] != ' ' && t[at - 1] != '\n' ? ' ' : '';
    final next = t.replaceRange(at, end, '$pre$add');
    if (next.length > limit) {
      showToast(context, 'No room for $add', sub: '${head ? (ch == 'email' ? 'Subject' : 'Title') : 'Message'} can be $limit characters', kind: ToastKind.err);
      return;
    }
    ctl.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: at + pre.length + add.length));
    ed.edit(head ? emHeadKey(ch) : 'body', next);
    (head ? ed.headF : ed.bodyF).requestFocus();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ed,
        builder: (context, _) {
          final ch = ed.ch, c = ed.cur, on = c['on'] == true;
          final label = emChannelLabel[ch]!;
          final headLabel = ch == 'email' ? 'Email subject' : 'Title';
          final used = [for (final u in (ed.tpl['used_in'] as List? ?? const [])) u as Map];
          final sentBy = '${ed.tpl['sent_by'] ?? ''}';
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            const SizedBox(height: 2),
            if (ed.tpl['on'] == false) const FmNote(AppIcons.info, 'This message is off, so the app does not send it. Turn it on in the list.'),
            // Channels: one chip a channel with its on / off dot. One text for all, or each channel its own.
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
              Text('Channels', style: AppText.label),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final x in emChannels) _chip(x)]),
            ]),
            DrSwitch(
              title: 'Same text on every channel',
              sub: ed.same
                  ? 'Write it once: every channel that is on sends this text.${ed.onChannels.contains('push') ? ' Push allows ${emBodyLimit['push']} characters.' : ''}'
                  : 'Each channel has its own text. Pick a channel above to write it.',
              value: ed.same,
              onChanged: ed.setSame,
            ),
            DrSwitch(
              title: 'Send by $label',
              sub: on ? 'This message goes out by $label.' : 'Off: not sent by $label.',
              value: on,
              onChanged: ed.toggle,
            ),
            if (on) ...[
              if (ch != 'whatsapp')
                _field(
                  headLabel,
                  AppTextField(
                    key: ValueKey('em-head-$ch'),
                    controller: ed.headC,
                    focusNode: ed.headF,
                    error: ed.headErr,
                    formatters: [LengthLimitingTextInputFormatter(emSubjectLimit)],
                    onChanged: (v) => ed.edit(emHeadKey(ch), v),
                  ),
                  '${ed.headC.text.length} / $emSubjectLimit',
                  ed.headErr,
                ),
              _field(
                'Message',
                AppTextField(
                  key: ValueKey('em-body-$ch'),
                  controller: ed.bodyC,
                  focusNode: ed.bodyF,
                  error: ed.bodyErr,
                  maxLines: 10,
                  minLines: 4,
                  keyboard: TextInputType.multiline,
                  formatters: [LengthLimitingTextInputFormatter(ed.bodyLimit)],
                  onChanged: (v) => ed.edit('body', v),
                ),
                '${ed.bodyC.text.length} / ${ed.bodyLimit}',
                ed.bodyErr,
              ),
              Transform.translate(
                offset: const Offset(0, -6),
                child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Padding(padding: const EdgeInsets.only(right: 2), child: Text('Insert', style: AppText.s(12, W.w5, color: AppColors.muted))),
                  for (final v in emVariables) _varChip(context, v),
                ]),
              ),
            ],
            EmPicture(
              url: ed.imageUrl,
              busy: ed.uploading,
              onPick: () => ed.pickImage(context),
              onRemove: ed.dropImage,
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
              Text('Preview', style: AppText.label),
              EmPreview(
                channel: ch,
                on: on,
                head: '${c[emHeadKey(ch)] ?? ''}',
                body: '${c['body'] ?? ''}',
                sender: '${settings['sender_name'] ?? 'Train With Vimal'}',
                replyTo: '${settings['reply_to_email'] ?? ''}',
                image: ed.imageUrl,
              ),
            ]),
            if (used.isNotEmpty || sentBy.isNotEmpty)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                Text('Where it is used', style: AppText.label),
                for (final u in used)
                  EmUsedRow(name: '${u['name']}', line: '${u['line']}', onTap: () {
                    Navigator.of(context).pop();
                    context.go('/automations/${u['id']}');
                  }),
                if (sentBy.isNotEmpty) FmNote(AppIcons.gear, sentBy),
              ]),
          ]);
        },
      );

  Widget _field(String label, Widget input, String count, String? err) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        Row(children: [
          Expanded(child: Text(label, style: AppText.label)),
          if (err == null) Text(count, style: AppText.s(12, W.w5, color: AppColors.muted)),
        ]),
        input,
      ]);

  Widget _chip(String c) {
    final sel = c == ed.ch, on = ed.chans[c]!['on'] == true;
    return Hover(
      onTap: () => ed.channel(c),
      builder: (_, h, _) => Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: sel ? AppColors.accentSoft : (h ? AppColors.hover : AppColors.card),
          borderRadius: AppRadius.all(999),
          border: Border.all(color: sel ? AppColors.accent : AppColors.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
          AppIcon(emChannelIcon[c]!, size: 15, color: sel ? AppColors.accentText : AppColors.text2),
          Text(emChannelLabel[c]!, style: AppText.s(13, W.w6, color: sel ? AppColors.accentText : AppColors.text)),
          EmDot(on),
        ]),
      ),
    );
  }

  Widget _varChip(BuildContext context, String v) => Hover(
        onTap: () => _insertVar(context, v),
        builder: (_, h, _) => Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: h ? AppColors.accentSoft : AppColors.sub, borderRadius: AppRadius.all(6)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('{{$v}}', style: AppText.mono(11.5, color: h ? AppColors.accentText : AppColors.text2)),
          ]),
        ),
      );
}

/// Preview modal: the message as a sample client sees it, one tab a channel that is on.
Future<void> showTemplatePreview(BuildContext context, Map tpl, Map settings) {
  final chans = emCopy(tpl['channels'] as Map?);
  final on = [for (final c in emChannels) if (chans[c]!['on'] == true) c];
  var ch = on.contains('push') ? 'push' : (on.firstOrNull ?? 'email');
  return showAppModal<void>(
    context,
    title: '${tpl['name']}',
    body: 'How Sana, a sample client, would see it.',
    icon: AppIcons.eye,
    content: (_) => StatefulBuilder(
      builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        if (on.length > 1)
          SegmentedTabs<String>(
            expand: true,
            items: [for (final c in on) TabItem(c, emChannelLabel[c]!)],
            value: ch,
            onChanged: (v) => set(() => ch = v),
          ),
        EmPreview(
          channel: ch,
          on: on.contains(ch),
          head: '${chans[ch]![emHeadKey(ch)] ?? ''}',
          body: '${chans[ch]!['body'] ?? ''}',
          sender: '${settings['sender_name'] ?? 'Train With Vimal'}',
          replyTo: '${settings['reply_to_email'] ?? ''}',
          image: '${tpl['image_url'] ?? ''}',
        ),
        const SizedBox(height: 4),
      ]),
    ),
  );
}
