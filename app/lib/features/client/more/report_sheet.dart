import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:twv/core/safe_notifier.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/sync_bar.dart' show dayWord;
import '../progress/progress_sheets.dart' show pxFooter;

/// Report a problem (Probid 11 Dec 2026). One sheet for both ways in:
/// - More → Report a problem: what it is about, what happened, a photo.
/// - "Report" on changes that did not save ([errors]): the errors are listed as they are, a note is optional.
/// It goes to the management: the admin's bell and email (`POST me/report/`).
class _Rp extends SafeNotifier {
  bool busy = false, attach = false;
  String? cat, photo;
  final text = TextEditingController();
  _Rp() {
    text.addListener(notifyListeners);
  }
  void set(void Function() f) {
    f();
    notifyListeners();
  }
}

/// A photo from the camera or the gallery (web: a file), as a data URL. Null when nothing was picked.
Future<String?> _pickPhoto(BuildContext context) async {
  ImageSource? src = ImageSource.gallery;
  if (context.isPhone) {
    src = null;
    await showActionSheet(context, title: 'Add a photo', [
      MenuEntry('Take a photo', icon: AppIcons.camera, onTap: () => src = ImageSource.camera),
      MenuEntry('Choose from gallery', icon: AppIcons.photo, onTap: () => src = ImageSource.gallery),
    ]);
    if (src == null) return null;
  }
  try {
    final x = await ImagePicker().pickImage(source: src!, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
    if (x == null) return null;
    final b = await x.readAsBytes();
    if (b.length > 10 * 1024 * 1024) {
      if (context.mounted) showToast(context, 'This photo is too big', sub: 'Photos can be up to 10 MB', kind: ToastKind.warn);
      return null;
    }
    final mime = (x.mimeType ?? '').startsWith('image/') ? x.mimeType! : (x.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
    return 'data:$mime;base64,${base64Encode(b)}';
  } catch (_) {
    if (context.mounted) showToast(context, 'Could not open the photos', sub: 'Allow photo access for the app in your phone settings', kind: ToastKind.warn);
    return null;
  }
}

Future<void> showReportSheet(
  BuildContext context, {
  List<OutboxItem> errors = const [],
  String? screenshot,
  String page = '',
  String version = '',
}) {
  final s = _Rp();
  final withErrors = errors.isNotEmpty;
  const cats = [('broken', 'Something is broken'), ('numbers', 'Wrong numbers'), ('idea', 'An idea')];
  bool ready() => withErrors || (s.cat != null && s.text.text.trim().length >= 3);

  Future<void> send(BuildContext ctx) async {
    if (s.busy) return;
    if (!ready()) {
      showToast(context, s.cat == null ? 'Pick what it is about' : 'Tell us what happened', kind: ToastKind.info);
      return;
    }
    s.set(() => s.busy = true);
    try {
      await Services.api.post('me/report/', {
        'category': withErrors ? 'error' : s.cat,
        'text': s.text.text.trim(),
        'page': page,
        'app_version': version,
        if (withErrors)
          'errors': [
            for (final e in errors)
              {
                'label': e.label,
                'day': e.day ?? '',
                'message': e.message,
                'code': '${(e.v['failed'] as Map?)?['code'] ?? ''}',
                'status': (e.v['failed'] as Map?)?['status'] ?? 0,
                'method': e.method,
                'path': e.path,
                'at': '${(e.v['failed'] as Map?)?['at'] ?? ''}',
              },
          ],
        'screenshot': ?(s.photo ?? (s.attach ? screenshot : null)),
      });
    } catch (e) {
      s.set(() => s.busy = false);
      if (context.mounted) {
        showToast(context, 'Report not sent',
            sub: e is ApiError && e.offline ? 'You are offline. Try again when you are back online.' : (e is ApiError ? e.message : 'Try again'),
            kind: ToastKind.err);
      }
      return;
    }
    if (ctx.mounted) Navigator.of(ctx).pop();
    if (context.mounted) showToast(context, 'Thanks, report sent', sub: 'The management has it now and replies by email', kind: ToastKind.ok);
  }

  Widget head(String t) => Text(t, style: AppText.s(11, W.w7, color: AppColors.muted, ls: 0.55));

  Widget errorRow(OutboxItem e) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.badBg, shape: BoxShape.circle),
            child: AppIcon(AppIcons.alert, size: 15, color: AppColors.badText),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${e.label}${e.day == null ? '' : ' · ${dayWord(e.day)}'}', style: AppText.s(14, W.w7)),
              if (e.message.isNotEmpty) Text(e.message, style: AppText.s(12.5, W.w5, color: AppColors.muted, h: 1.35)),
            ]),
          ),
        ]),
      );

  Widget photoRow(BuildContext ctx) {
    if (s.photo != null) {
      final bytes = base64Decode(s.photo!.substring(s.photo!.indexOf(',') + 1));
      return Row(children: [
        ClipRRect(borderRadius: AppRadius.all(10), child: Image.memory(bytes, width: 56, height: 56, fit: BoxFit.cover, gaplessPlayback: true)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Photo added', style: AppText.s(14, W.w7)),
            Text('It is sent with the report', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
          ]),
        ),
        Semantics(
          button: true,
          label: 'Remove photo',
          child: Hover(
            onTap: () => s.set(() => s.photo = null),
            builder: (_, h, _) => Padding(
              padding: const EdgeInsets.all(8),
              child: Text('Remove', style: AppText.s(13, W.w7, color: h ? AppColors.red : AppColors.text2)),
            ),
          ),
        ),
      ]);
    }
    return Semantics(
      button: true,
      label: 'Add a photo',
      child: Hover(
        onTap: () async {
          final p = await _pickPhoto(ctx);
          if (p != null) s.set(() => s.photo = p);
        },
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: h ? AppColors.hover : AppColors.white,
            borderRadius: AppRadius.all(10),
            border: Border.all(color: AppColors.line2),
          ),
          child: Row(children: [
            AppIcon(AppIcons.photo, size: 18, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Add a photo', style: AppText.s(14, W.w7)),
                Text('A screenshot or a photo of the problem', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
              ]),
            ),
            AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.muted),
          ]),
        ),
      ),
    );
  }

  return showAppSheet(
    context,
    title: 'Report a problem',
    sub: withErrors ? 'These errors go to the management as they are' : 'It goes to the management. They reply by email',
    webWidth: 460,
    listen: s,
    owns: [s],
    footerStretch: true,
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (withErrors) ...[
        head('WHAT DID NOT SAVE'),
        for (final e in errors) errorRow(e),
        Container(height: 1, color: AppColors.line, margin: const EdgeInsets.only(top: 4, bottom: 12)),
      ] else ...[
        head('WHAT IS IT ABOUT?'),
        const SizedBox(height: 2),
        // plain rows, one picked (Probid 11 Dec: no pills here)
        for (final (i, c) in cats.indexed)
          Semantics(
            button: true,
            selected: s.cat == c.$1,
            label: c.$2,
            child: Hover(
              onTap: () => s.set(() => s.cat = c.$1),
              builder: (_, h, _) => Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.line))),
                child: Row(children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: s.cat == c.$1 ? AppColors.accent : AppColors.line2, width: s.cat == c.$1 ? 6 : 1.5),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(c.$2, style: AppText.s(14, s.cat == c.$1 ? W.w7 : W.w5))),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 10),
      ],
      Text(withErrors ? 'Add a note (optional)' : 'What happened?', style: AppText.s(12, W.w7, color: AppColors.text2)),
      const SizedBox(height: 6),
      Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line2)),
        child: TextField(
          controller: s.text,
          minLines: 2,
          maxLines: 6,
          maxLength: 2000,
          cursorColor: AppColors.accent,
          style: AppText.s(14, W.w5, h: 1.4),
          decoration: InputDecoration.collapsed(
            hintText: withErrors ? 'What were you doing when it happened?' : 'Tap to describe the problem',
            hintStyle: AppText.s(14, W.w5, color: AppColors.muted),
          ).copyWith(counterText: ''),
        ),
      ),
      const SizedBox(height: 12),
      photoRow(ctx),
      if (!withErrors && screenshot != null && s.photo == null) ...[
        const SizedBox(height: 4),
        CaCheckRow(on: s.attach, onTap: () => s.set(() => s.attach = !s.attach), title: 'Attach a screenshot of this screen', sub: 'Helps the team see the problem'),
      ],
    ]),
    footer: (ctx) => pxFooter((ctx) => [
          CaButton('Cancel', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop()),
          Opacity(
            opacity: ready() ? 1 : .45,
            child: CaButton('Send report', icon: AppIcons.send, loading: s.busy, onPressed: () => send(ctx)),
          ),
        ])(ctx),
  );
}
