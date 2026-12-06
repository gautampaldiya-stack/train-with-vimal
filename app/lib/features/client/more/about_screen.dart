import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:twv/core/widgets/twv_logo.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../auth/sheets.dart' show gymInfo;
import '../progress/progress_screen.dart' show pxLoading;
import 'more_parts.dart';
import '../../../core/widgets/tooltip.dart';

/// About (boards `ClientAbout` phone and `ClientAboutWeb`): app info only (Probid 30 Nov): the app card with the
/// version and the app rows (What's new, Rate the app, Open-source licences). The gym's contact rows are in Help &
/// support, Terms and Privacy policy in Privacy & security.
class ClientAboutScreen extends StatefulWidget {
  const ClientAboutScreen({super.key});
  @override
  State<ClientAboutScreen> createState() => _ClientAboutScreenState();
}

/// The app's own version, the same as `version:` in pubspec.yaml ("1.0.0+1" → "1.0.0 (1)").
const appVersion = '1.0.0 (1)';
const _released = '12 Oct 2026';

const _news = [
  ('Verify your email', 'New accounts confirm their email with a one-tap link.'),
  ('Reset your password', 'Forgot it? Get a link and set a new one in a minute.'),
  ('Health & injuries', 'Tell your coach about injuries and health conditions in setup.'),
  ('Smarter permissions', 'We explain notifications and camera before your phone asks.'),
];

const _licences = [
  ('Flutter', 'BSD-3-Clause · Google'),
  ('Riverpod', 'MIT · Remi Rousselet'),
  ('go_router', 'BSD-3-Clause · Flutter team'),
  ('freezed', 'MIT · Remi Rousselet'),
  ('shared_preferences', 'BSD-3-Clause · Flutter team'),
  ('Plus Jakarta Sans', 'SIL Open Font License'),
  ('unDraw illustrations', 'unDraw licence · Katerina Limpitsouni'),
  ('Exercise pictures', '© Gym visual · gymvisual.com, used with permission'),
];

class _ClientAboutScreenState extends State<ClientAboutScreen> {
  Map<String, dynamic>? gym;
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => error = null);
    final g = await gymInfo();
    if (!mounted) return;
    setState(() => g.isEmpty ? error = 'offline' : gym = g);
  }

  String _s(String k) => '${gym?[k] ?? ''}';

  @override
  Widget build(BuildContext context) {
    if (gym == null) return pxLoading(error, _load, 'the About page');
    final phone = context.isPhone;
    final left = [_appCard()];
    final right = [moSec('App'), _appRows()];
    final made = Padding(
      padding: const EdgeInsets.only(top: 0),
      child: Text('© 2026 ${_s('name').isEmpty ? 'Train With Vimal' : _s('name')} · Made in India',
          textAlign: TextAlign.center, style: AppText.s(11.5, W.w6, color: AppColors.muted)),
    );
    if (phone) {
      return CaPinned(
        head: CaTopBar(title: 'About', backTip: 'Back to More', onBack: () => context.go('/more')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            Padding(padding: const EdgeInsets.only(bottom: 4), child: CaPageTitle('About', sub: '${_s('name')} · Version $appVersion')),
            ...left,
            ...right,
            made,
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
            constraints: const BoxConstraints(maxWidth: caWideW),
            child: LayoutBuilder(builder: (context, box) {
              final two = box.maxWidth >= 680;
              Widget col(List<Widget> w) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: w);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                _head(),
                if (two)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 20, children: [
                    Expanded(child: col(left)),
                    Expanded(child: col([Padding(padding: const EdgeInsets.only(left: 2), child: Text('APP', style: AppText.s(12, W.w8, color: AppColors.muted, ls: 0.48))), ...right.sublist(1)])),
                  ])
                else
                  col([...left, ...right]),
                made,
              ]);
            }),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────── Parts

  Widget _head() => Row(spacing: 10, children: [
        CaBackBtn(tooltip: 'Back to More', onTap: () => context.go('/more')),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
            Text('About', style: AppText.s(21, W.w8, h: 1.2)),
            CutText('${_s('name')} · Version $appVersion', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w6, color: AppColors.muted)),
          ]),
        ),
      ]);

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
        child: child,
      );

  Widget _appCard() => _card(Row(spacing: 12, children: [
        SizedBox(width: 52, height: 52, child: const TwvLogo()),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Text(_s('name'), style: AppText.s(16, W.w8)),
            Text(_s('tagline'), style: AppText.s(12.5, W.w4, color: AppColors.muted, h: 1.4)),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                button: true,
                label: 'Copy the version',
                child: Hover(
                  onTap: _copy,
                  builder: (_, h, _) => Container(
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: h ? AppColors.line : AppColors.sub, borderRadius: BorderRadius.circular(99), border: Border.all(color: AppColors.line)),
                    child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
                      Text('Version $appVersion', style: AppText.s(11.5, W.w7, color: AppColors.text2)),
                      AppIcon(AppIcons.copy, size: 13, color: AppColors.text2),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ]));

  Widget _list(List<Widget> rows) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      );

  Widget _appRows() => _list([
        MoMenuRow(first: true, icon: AppIcons.gift, title: 'What’s new', sub: 'Version $appVersion · $_released', pill: 'New', onTap: _whatsNew),
        MoMenuRow(icon: AppIcons.star, title: 'Rate the app', sub: 'Tell others what you think', onTap: _rate),
        MoMenuRow(icon: AppIcons.code, title: 'Open-source licences', sub: 'Software that helps run this app', onTap: _licencesSheet),
      ]);

  // ─────────────────────────────── Actions

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: '${_s('name')} $appVersion'));
    if (mounted) showToast(context, 'Version copied', sub: '${_s('name')} $appVersion · paste it when you report a problem', kind: ToastKind.ok);
  }

  Future<void> _open(Uri? uri, String title, String sub, String missing) async {
    if (uri == null) {
      showToast(context, missing, sub: 'Ask at the front desk', kind: ToastKind.info);
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (mounted) showToast(context, ok ? title : 'Could not open it', sub: ok ? sub : uri.toString(), kind: ToastKind.info);
  }

  Future<void> _rate() async {
    final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    if (ios) {
      // No App Store page until the iOS app is published.
      showToast(context, 'Opening the store', sub: 'Rate Train With Vimal', kind: ToastKind.info);
      return;
    }
    await _open(Uri.parse('https://play.google.com/store/apps/details?id=com.trainwithvimal.app'), 'Opening the store',
        kIsWeb ? 'Rate Train With Vimal on Google Play or the App Store' : 'Rate Train With Vimal', '');
  }

  Widget _items(List<(String, String)> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        for (final (t, s) in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text(t, style: AppText.s(13.5, W.w8)),
              Text(s, style: AppText.s(12.5, W.w4, color: AppColors.text2, h: 1.45)),
            ]),
          ),
      ]);

  Future<void> _whatsNew() => showAppSheet<void>(
        context,
        title: 'What’s new',
        sub: 'Version $appVersion · $_released',
        footerStretch: true,
        builder: (_) => _items(_news),
        footer: (ctx) => [CaButton('Got it', onPressed: () => Navigator.of(ctx).pop())],
      );

  Future<void> _licencesSheet() => showAppSheet<void>(
        context,
        title: 'Open-source licences',
        sub: 'Thank you to these projects',
        footerStretch: true,
        builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, (t, s)) in _licences.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(border: i == _licences.length - 1 ? null : Border(bottom: BorderSide(color: AppColors.line))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                Text(t, style: AppText.s(13.5, W.w7)),
                Expanded(child: Text(s, textAlign: TextAlign.right, style: AppText.s(12.5, W.w4, color: AppColors.muted))),
              ]),
            ),
        ]),
        footer: (ctx) => [CaButton('Close', kind: CaBtnKind.out, onPressed: () => Navigator.of(ctx).pop())],
      );
}
