import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/legal.dart';
import '../../../core/widgets/responsive.dart';

/// More → Privacy & security → Privacy policy / Terms of use (Probid 5 Dec): a whole page, not a sheet. The text
/// is the admin's (Settings → General → Privacy & terms).
class ClientLegalScreen extends StatefulWidget {
  const ClientLegalScreen({super.key, required this.kind, this.public = false});

  /// opened from the sign-in pages (`/legal/<kind>`): back goes to where it came from, else to log in
  final bool public;

  /// 'privacy' or 'terms'
  final String kind;
  @override
  State<ClientLegalScreen> createState() => _ClientLegalScreenState();
}

class _ClientLegalScreenState extends State<ClientLegalScreen> {
  LegalDoc? _d;

  String get _title => _d?.title ?? (widget.kind == 'terms' ? 'Terms of use' : 'Privacy policy');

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
    final body = LegalBody(kind: widget.kind, onTitle: (d) => setState(() => _d = d));
    final sub = _d?.updatedText ?? 'Train With Vimal';
    if (context.isPhone) {
      return CaPinned(
        head: CaTopBar(title: _title, backTip: _backTip, onBack: _back),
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
              Container(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
                decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
                child: body,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
