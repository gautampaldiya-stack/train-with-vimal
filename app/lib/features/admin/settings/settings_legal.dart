import 'package:flutter/material.dart';

import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/legal.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/tabs.dart';
import 'settings_common.dart';

/// Settings → General → Privacy & terms (Probid 5 Dec): the admin edits the Privacy policy and Terms of use pages
/// every client sees (More → Privacy & security) and the sign-in pages link.
class LegalPagesCard extends StatefulWidget {
  const LegalPagesCard({super.key});
  @override
  State<LegalPagesCard> createState() => _LegalPagesCardState();
}

class _LegalPagesCardState extends State<LegalPagesCard> {
  final _docs = <String, LegalDoc>{};

  @override
  void initState() {
    super.initState();
    for (final k in const ['privacy', 'terms']) {
      LegalDoc.load(k).then((d) {
        if (mounted) setState(() => _docs[k] = d);
      }).catchError((_) {});
    }
  }

  Future<void> _edit(String kind) async {
    final d = _docs[kind] ?? await LegalDoc.load(kind).catchError((_) => LegalDoc({'kind': kind, 'title': kind == 'terms' ? 'Terms of use' : 'Privacy policy', 'body': ''}));
    if (!mounted) return;
    final saved = await showLegalEditor(context, d);
    if (saved != null && mounted) setState(() => _docs[kind] = saved);
  }

  static String _sub(LegalDoc? d) => d == null ? 'Edit the page' : (d.updated == null ? 'Default text · not edited yet' : d.updatedText);

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Text('Privacy & terms', style: AppText.s(14.5, W.w8)),
          Text('Pages your clients read in the app and on the sign-in page.', style: AppText.s(12.5, W.w5, color: AppColors.muted, h: 1.4)),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
            StLinkRow(icon: AppIcons.shield, title: 'Privacy policy', sub: _sub(_docs['privacy']), onTap: () => _edit('privacy')),
            StLinkRow(icon: AppIcons.file, title: 'Terms of use', sub: _sub(_docs['terms']), onTap: () => _edit('terms')),
          ]),
        ]),
      );
}

/// Write / Preview drawer for one legal page. Returns the saved page, or null when closed.
Future<LegalDoc?> showLegalEditor(BuildContext context, LegalDoc d) {
  final e = _LegalEdit(d.body);
  Future<void> save(BuildContext ctx) async {
    if (e.saving) return;
    e.update(() => e.saving = true);
    try {
      final r = await LegalDoc.save(d.kind, e.text.text);
      if (!ctx.mounted) return;
      Navigator.of(ctx).pop(r);
      if (context.mounted) showToast(context, '${d.title} saved', sub: 'Clients see the new text now', kind: ToastKind.ok);
    } on ApiError catch (x) {
      e.update(() {
        e.saving = false;
        e.error = x.field('body') ?? x.message;
        e.tab = 'w';
      });
    }
  }

  return showAppDrawer<LegalDoc>(
    context,
    title: d.title,
    sub: d.updatedText,
    icon: d.kind == 'terms' ? AppIcons.file : AppIcons.shield,
    wide: true,
    builder: (ctx) => ListenableBuilder(
      listenable: e,
      builder: (ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        const SizedBox(height: 4),
        SegmentedTabs<String>(
          items: const [TabItem('w', 'Write'), TabItem('p', 'Preview')],
          value: e.tab,
          onChanged: (v) => e.update(() => e.tab = v),
        ),
        if (e.tab == 'w') ...[
          Text('Start a line with "## " for a heading and "- " for a point. A blank line starts a new paragraph.',
              style: AppText.s(12.5, W.w5, color: AppColors.muted, h: 1.4)),
          AppTextField(controller: e.text, maxLines: 28, minLines: 16, error: e.error, keyboard: TextInputType.multiline, onChanged: (_) {
            if (e.error != null) e.update(() => e.error = null);
          }),
        ] else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
            child: e.text.text.trim().isEmpty ? Text('Nothing written yet.', style: AppText.s(13, W.w5, color: AppColors.muted)) : LegalText(e.text.text),
          ),
      ]),
    ),
    footer: (ctx) => [
      AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop()),
      ListenableBuilder(
        listenable: e,
        builder: (_, _) => AppButton.primary('Save page', icon: AppIcons.check, loading: e.saving, onPressed: () => save(ctx)),
      ),
    ],
  ).whenComplete(e.dispose);
}

class _LegalEdit extends ChangeNotifier {
  _LegalEdit(String body) : text = TextEditingController(text: body);
  final TextEditingController text;
  String tab = 'w';
  bool saving = false;
  String? error;

  void update(VoidCallback f) {
    f();
    notifyListeners();
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }
}
