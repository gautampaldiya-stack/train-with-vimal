import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/services.dart';
import '../api/api_error.dart';
import '../theme/theme.dart';

/// Privacy policy and Terms of use (Probid 5 Dec): one page each, the text from the server (`legal/<kind>/`), which
/// the admin edits in Settings → General → Privacy & terms. Plain text: "## " = heading, "- " = bullet, a blank line
/// = new paragraph.

class LegalDoc {
  LegalDoc(Map<String, dynamic> j)
      : kind = '${j['kind'] ?? ''}',
        title = '${j['title'] ?? ''}',
        body = '${j['body'] ?? ''}',
        updated = DateTime.tryParse('${j['updated'] ?? ''}');
  final String kind, title, body;
  final DateTime? updated;

  String get updatedText => updated == null ? 'Train With Vimal' : 'Last updated ${DateFormat('d MMM y').format(updated!)}';

  static Future<LegalDoc> load(String kind) async => LegalDoc(await Services.api.get<Map<String, dynamic>>('legal/$kind/'));

  static Future<LegalDoc> save(String kind, String body) async =>
      LegalDoc(await Services.api.put<Map<String, dynamic>>('legal/$kind/', {'body': body}));
}

/// The page text: headings, paragraphs and bullets.
class LegalText extends StatelessWidget {
  const LegalText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final kids = <Widget>[];
    final para = <String>[];
    void flush() {
      if (para.isEmpty) return;
      kids.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(para.join(' '), style: AppText.s(14, W.w4, color: AppColors.text2, h: 1.6)),
      ));
      para.clear();
    }

    for (final raw in text.split('\n')) {
      final l = raw.trimRight();
      if (l.trim().isEmpty) {
        flush();
      } else if (l.startsWith('## ') || l.startsWith('# ')) {
        flush();
        kids.add(Padding(
          padding: EdgeInsets.only(top: kids.isEmpty ? 0 : 10, bottom: 6),
          child: Text(l.replaceFirst(RegExp(r'^#+ '), ''), style: AppText.s(16, W.w8, ls: -0.2)),
        ));
      } else if (l.startsWith('- ') || l.startsWith('• ')) {
        flush();
        kids.add(Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(width: 5, height: 5, decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)),
            ),
            Expanded(child: Text(l.substring(2), style: AppText.s(14, W.w4, color: AppColors.text2, h: 1.6))),
          ]),
        ));
      } else {
        para.add(l.trim());
      }
    }
    flush();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids);
  }
}

/// Loads one legal page and shows it, with a loading and an error state.
class LegalBody extends StatefulWidget {
  const LegalBody({super.key, required this.kind, required this.onTitle});
  final String kind;
  final void Function(LegalDoc d) onTitle;
  @override
  State<LegalBody> createState() => _LegalBodyState();
}

class _LegalBodyState extends State<LegalBody> {
  LegalDoc? _d;
  ApiError? _e;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _e = null);
    try {
      final d = await LegalDoc.load(widget.kind);
      if (!mounted) return;
      setState(() => _d = d);
      widget.onTitle(d);
    } on ApiError catch (e) {
      if (mounted) setState(() => _e = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d != null) return LegalText(d.body);
    if (_e != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(spacing: 10, children: [
          Text(_e!.offline ? 'You are offline. Connect to read this page.' : 'Could not load this page.',
              textAlign: TextAlign.center, style: AppText.s(13.5, W.w5, color: AppColors.muted)),
          TextButton(onPressed: _load, child: Text('Try again', style: AppText.s(13.5, W.w7, color: AppColors.accentText))),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.accent))),
    );
  }
}
