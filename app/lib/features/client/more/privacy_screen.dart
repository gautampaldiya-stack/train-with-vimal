import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart' show confirmLogOut;
import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/sheets.dart' show showTermsSheet;
import '../../trainer/me/me_account.dart' show showChangePassword;
import '../home/home_model.dart' show dayShort;
import 'more_model.dart';
import 'more_parts.dart';
import 'more_sheets.dart';

/// More → Privacy & security (Probid 30 Nov): every privacy, data and security option on one page, like a normal
/// app's settings. Who sees your data, photo sharing, usage data, password, where you are logged in, download,
/// terms and privacy policy, delete account.
class ClientPrivacyScreen extends StatefulWidget {
  const ClientPrivacyScreen({super.key});
  @override
  State<ClientPrivacyScreen> createState() => _ClientPrivacyScreenState();
}

class _ClientPrivacyScreenState extends State<ClientPrivacyScreen> {
  final c = MoreController();
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    c.start();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _back() => context.go('/more');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([c, Services.session]),
        builder: (context, _) {
          final d = c.data;
          final body = d == null ? _skeleton() : _content(d);
          if (context.isPhone) {
            return CaPinned(
              head: CaTopBar(title: 'Privacy & security', backTip: 'Back to More', onBack: _back),
              body: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  const CaPageTitle('Privacy & security', sub: 'Your data, your account, your control'),
                  ...body,
                ]),
              ),
            );
          }
          return CaWeb(
            web: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(32, 32, 32, 72),
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: caNarrowW),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                    Row(spacing: 10, children: [
                      CaBackBtn(tooltip: 'Back to More', onTap: _back),
                      const Expanded(child: CaPageTitle('Privacy & security', sub: 'Your data, your account, your control')),
                    ]),
                    ...body,
                  ]),
                ),
              ),
            ),
          );
        },
      );

  List<Widget> _skeleton() => const [Skeleton(child: Column(spacing: 12, children: [SkelCard(lines: 2), SkelCard(lines: 2), SkelCard(lines: 2), SkelCard(lines: 3)]))];

  Widget _list(List<Widget> rows) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      );

  List<Widget> _content(MoData d) {
    final me = Services.session.me!;
    return [
      moSec('Who can see your data'),
      _list([
        moKvs([(d.coachFirst.isEmpty ? 'Your coach' : '${d.coachFirst}, your coach', me.sharePhotos ? 'All your logs and photos' : 'All your logs, no new photos'), ('Gym admin', 'Profile and plan dates')], pad: 10),
      ]),
      moSec('Privacy'),
      _list([
        MoToggleRow(
          first: true,
          icon: AppIcons.camera,
          title: 'Share progress photos with ${d.coachFirst.isEmpty ? 'your coach' : d.coachFirst}',
          sub: 'Turn off to keep new photos only with you',
          on: me.sharePhotos,
          onTap: () {
            final was = me.sharePhotos;
            c.setPrefs({'share_photos': !was});
            showToast(context, was ? 'Photos are private now' : '${d.coachFirst} can see your photos',
                sub: was ? 'New photos stay with you' : 'Check-in photos go to ${d.coachFirst}', kind: ToastKind.info, action: 'Undo',
                onAction: () => c.setPrefs({'share_photos': was}));
          },
        ),
        MoToggleRow(
          icon: AppIcons.pulse,
          title: 'Help improve the app',
          sub: 'Send anonymous usage data, never your logs',
          on: me.usageData,
          onTap: () => c.setPrefs({'usage_data': !me.usageData}),
        ),
      ]),
      moSec('Security'),
      _list([
        MoMenuRow(first: true, icon: AppIcons.lock, title: 'Change password', sub: 'Use at least 8 letters and a number', onTap: () => showChangePassword(context)),
        MoMenuRow(icon: AppIcons.mobile, title: 'Where you are logged in', sub: 'Phones and browsers · log out of others', onTap: _devices),
      ]),
      moSec('Your data'),
      _list([
        MoMenuRow(
          first: true,
          icon: AppIcons.downloadAlt,
          title: _exporting ? 'Preparing your file…' : 'Download my data',
          sub: 'Profile, workouts, food, check-ins and photos · emailed to ${d.email.isEmpty ? 'you' : d.email}',
          onTap: _export,
        ),
        MoMenuRow(icon: AppIcons.shield, title: 'Privacy policy', sub: 'How we keep your data safe', onTap: () => showTermsSheet(context, readOnly: true)),
        MoMenuRow(icon: AppIcons.file, title: 'Terms of use', sub: 'What you agree to', onTap: () => showTermsSheet(context, readOnly: true)),
      ]),
      moSec('Account'),
      _list([
        MoMenuRow(
          first: true,
          icon: AppIcons.trash,
          title: 'Delete my account',
          sub: d.deletionOn == null ? 'Erases everything you logged · 14 days to change your mind' : 'Deletion requested · you can still cancel it on More',
          onTap: d.deletionOn == null ? () => showDeleteSheet(context, c) : () => context.go('/more'),
        ),
      ]),
    ];
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    showToast(context, 'Preparing your data', sub: 'This takes a few seconds', kind: ToastKind.info);
    try {
      final to = await c.exportData();
      if (mounted) showToast(context, 'Your data is on its way', sub: 'Download link sent to $to', kind: ToastKind.ok);
    } catch (e) {
      if (mounted) moFailed(context, e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// Where you are logged in: each phone / browser with Log out, and Log out of all others.
  Future<void> _devices() async {
    final rows = ValueNotifier<List<Map>?>(null);
    Future<void> load() async {
      try {
        final r = await Services.api.get<List>('auth/sessions/');
        rows.value = [for (final x in r) if (x is Map) x];
      } on ApiError catch (e) {
        rows.value = const [];
        if (mounted) moFailed(context, e);
      }
    }

    load();
    await showAppSheet<void>(
      context,
      title: 'Where you are logged in',
      sub: 'Log out of a phone or browser you do not use',
      listen: rows,
      footerStretch: true,
      builder: (ctx) {
        final list = rows.value;
        if (list == null) return const Skeleton(child: Column(children: [SkelRow(first: true), SkelRow(), SkelRow()]));
        final others = list.where((x) => x['this_device'] != true).length;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, s) in list.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.line))),
              child: Row(spacing: 10, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                    Text('${s['device_name'] ?? ''}'.isEmpty ? 'Unknown device' : '${s['device_name']}', style: AppText.s(13.5, W.w7)),
                    Text(
                      [
                        if (s['this_device'] == true) 'This device',
                        if ('${s['city'] ?? ''}'.isNotEmpty) '${s['city']}',
                        if (DateTime.tryParse('${s['last_active_at']}') != null) 'active ${dayShort(DateTime.parse('${s['last_active_at']}').toLocal())}',
                      ].join(' · '),
                      style: AppText.s(12, W.w5, color: AppColors.muted),
                    ),
                  ]),
                ),
                CaButton('Log out', kind: CaBtnKind.out, small: true, expand: false, onPressed: () async {
                  if (s['this_device'] == true) {
                    Navigator.of(ctx).pop();
                    confirmLogOut(context);
                    return;
                  }
                  try {
                    await Services.api.delete('auth/sessions/${s['id']}/');
                    rows.value = [for (final x in list) if (x != s) x];
                    if (mounted) showToast(context, 'Logged out', sub: 'That device needs your password again', kind: ToastKind.ok);
                  } on ApiError catch (e) {
                    if (mounted) moFailed(context, e);
                  }
                }),
              ]),
            ),
          if (others > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: CaButton('Log out of all others', kind: CaBtnKind.out, onPressed: () async {
                try {
                  await Services.api.post<Map>('auth/sessions/logout-others/');
                  rows.value = [for (final x in list) if (x['this_device'] == true) x];
                  if (mounted) showToast(context, 'Logged out of other devices', sub: 'Only this one stays logged in', kind: ToastKind.ok);
                } on ApiError catch (e) {
                  if (mounted) moFailed(context, e);
                }
              }),
            ),
        ]);
      },
      footer: (ctx) => [CaButton('Close', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop())],
    );
    rows.dispose();
  }
}
