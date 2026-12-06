import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/legal.dart';
import '../../../core/widgets/responsive.dart';
import '../../auth/sheets.dart' show gymInfo;

/// More → Privacy & security → Privacy policy / Terms of use (Probid 5 Dec): a whole page, not a sheet. The text
/// is the admin's (Settings → General → Privacy & terms).
class ClientLegalScreen extends StatefulWidget {
  const ClientLegalScreen({super.key, required this.kind, this.public = false});

  /// opened from the sign-in pages (`/legal/<kind>`): back goes to where it came from, else to log in
  final bool public;

  /// 'privacy' or 'terms'; 'delete' = the public "Delete your account" page the stores ask for (a web address that
  /// says how to delete the account and its data, open without the app or a login)
  final String kind;
  @override
  State<ClientLegalScreen> createState() => _ClientLegalScreenState();
}

class _ClientLegalScreenState extends State<ClientLegalScreen> {
  LegalDoc? _d;

  bool get _delete => widget.kind == 'delete';
  String get _title => _delete ? 'Delete your account' : _d?.title ?? (widget.kind == 'terms' ? 'Terms of use' : 'Privacy policy');

  void _back() {
    if (!widget.public) return context.go('/more/privacy');
    context.canPop() ? context.pop() : context.go('/login');
  }

  String get _backTip => widget.public ? 'Back' : 'Back to Privacy & security';

  @override
  Widget build(BuildContext context) {
    final page = _page(context);
    // the sign-in pages have no app shell around them
    return widget.public ? Material(color: AppColors.white, child: SafeArea(child: page)) : page;
  }

  Widget _page(BuildContext context) {
    final body = _delete ? const _DeleteHow() : LegalBody(kind: widget.kind, onTitle: (d) => setState(() => _d = d));
    final sub = _delete ? 'How to remove your account and your data' : _d?.updatedText ?? 'Train With Vimal';
    // a plain white page, no card around the text (Probid 6 Dec)
    return ColoredBox(color: AppColors.white, child: _layout(context, body, sub));
  }

  Widget _layout(BuildContext context, Widget body, String sub) {
    if (context.isPhone) {
      return CaPinned(
        head: CaTopBar(title: _title, backTip: _backTip, onBack: _back, bg: AppColors.white),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
            CaPageTitle(_title, sub: sub),
            body,
          ]),
        ),
      );
    }
    return CaWeb(
      web: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 32, 32, 72),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: caNarrowW),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              Row(spacing: 10, children: [
                CaBackBtn(tooltip: _backTip, onTap: _back),
                Expanded(child: CaPageTitle(_title, sub: sub)),
              ]),
              body,
            ]),
          ),
        ),
      ),
    );
  }
}

/// How to delete the account, and what goes and what stays. The gym's email comes from Settings → Gym profile.
class _DeleteHow extends StatelessWidget {
  const _DeleteHow();

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: gymInfo(),
        builder: (context, snap) {
          final g = snap.data ?? const {};
          final name = '${g['name'] ?? ''}'.isEmpty ? 'Train With Vimal' : '${g['name']}';
          final email = '${g['email'] ?? ''}';
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            LegalText([
              '## In the app',
              '- Log in to $name on your phone or on this website.',
              '- Clients: open More (My account), then Privacy & security, then Delete account.',
              '- Coaches: open My profile, then Account, then Ask to delete my account.',
              '- You have 14 days to change your mind: log in and tap Cancel deletion.',
              '',
              '## Without the app',
              if (email.isNotEmpty) 'Write to $email from the email address of your account and ask us to delete it. We do it within 14 days.' else 'Write to the gym from the email address of your account and ask us to delete it. We do it within 14 days.',
              '',
              '## What is deleted',
              '- Your profile, login and devices.',
              '- Workouts, meals, habits, check-ins, body measurements and progress photos.',
              '- Messages and notes between you and your coach.',
              '',
              '## What we keep',
              '- One line in the gym’s activity log: your name, the date, and the packages you paid for. The gym needs it for its accounts.',
            ].join('\n')),
            if (Services.session.me == null)
              Align(alignment: Alignment.centerLeft, child: CaButton('Log in to delete my account', expand: false, onPressed: () => context.go('/login'))),
          ]);
        },
      );
}
