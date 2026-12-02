import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import 'cp_common.dart';
import 'cp_model.dart';

/// "Riya asked to delete her account" bar on the client profile (D-108). The coach only sees it; the admin also gets
/// Keep account (cancels the request, the client is told) and Delete now (types the client's name first).
Widget? cpDeletionBar(BuildContext context, CpController c, {required bool admin}) {
  final asked = c.detail['deletion_requested_at'];
  if (asked == null) return null;
  final on = c.detail['deletes_on'] == null ? null : DateTime.parse('${c.detail['deletes_on']}');
  final first = c.name.split(' ').first;
  final text = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
    Text('$first asked to delete their account', style: AppText.s(13.5, W.w7, color: AppColors.badText)),
    Text(
      on == null ? 'Their data goes in 14 days unless they cancel.' : 'Their data goes on ${cpDm(c.detail['deletes_on'])} unless they cancel.',
      style: AppText.s(12.5, W.w5, color: AppColors.text2, h: 1.4),
    ),
  ]);
  final buttons = [
    AppButton('Keep account', size: BtnSize.sm, onPressed: () => _keep(context, c)),
    AppButton('Delete now', size: BtnSize.sm, kind: BtnKind.danger, icon: AppIcons.trash, onPressed: () => _erase(context, c)),
  ];
  return Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
    decoration: BoxDecoration(color: AppColors.moBadBox, borderRadius: AppRadius.all(12), border: Border.all(color: AppColors.moBadLine)),
    child: context.isPhone && admin
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [text, Row(spacing: 8, children: [for (final b in buttons) Expanded(child: b)])])
        : Row(spacing: 10, children: [Expanded(child: text), if (admin) ...buttons]),
  );
}

Future<void> _keep(BuildContext context, CpController c) async {
  final ok = await confirmAction(context,
      title: 'Keep ${c.name}’s account?',
      body: 'Their request to delete is cancelled and they get a notice. Nothing is deleted.',
      confirm: 'Keep account');
  if (!ok) return;
  try {
    await Services.api.post('clients/${c.id}/keep/');
    if (!context.mounted) return;
    showToast(context, 'Account kept', sub: '${c.name} was told', kind: ToastKind.ok);
    c.refresh();
  } on ApiError catch (e) {
    if (context.mounted) showToast(context, 'Could not keep it', sub: e.message, kind: ToastKind.err);
  }
}

Future<void> _erase(BuildContext context, CpController c) async {
  final typed = TextEditingController();
  final busy = ValueNotifier(false);
  String norm(String s) => s.trim().split(RegExp(r'\s+')).join(' ').toLowerCase();
  bool match() => norm(typed.text) == norm(c.name);
  final done = await showAppModal<bool>(
    context,
    title: 'Delete ${c.name}’s account now?',
    body: 'Workouts, food logs, check-ins, photos and their login are deleted for good. This cannot be undone.',
    icon: AppIcons.trash,
    danger: true,
    content: (ctx) => AppTextField(
      controller: typed,
      label: 'Type ${c.name} to confirm',
      placeholder: c.name,
      autofocus: true,
    ),
    actions: (ctx) {
      final del = ListenableBuilder(
        listenable: Listenable.merge([typed, busy]),
        builder: (_, _) => AppButton('Delete now', kind: BtnKind.danger, loading: busy.value, expand: ctx.isPhone,
            onPressed: !match() ? null : () async {
              busy.value = true;
              try {
                await Services.api.post('clients/${c.id}/erase/', {'confirm': typed.text});
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } on ApiError catch (e) {
                busy.value = false;
                if (ctx.mounted) showToast(ctx, 'Could not delete', sub: e.message, kind: ToastKind.err);
              }
            }),
      );
      final cancel = AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop(false));
      return ctx.isPhone ? [Row(spacing: 8, children: [Expanded(child: cancel), Expanded(child: del)])] : [cancel, del];
    },
  );
  if (done != true || !context.mounted) return;
  showToast(context, 'Account deleted', sub: '${c.name} and their data are gone', kind: ToastKind.ok);
  context.go('/clients');
}
