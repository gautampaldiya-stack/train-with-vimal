import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';

/// Activity row tap (M77, Probid 30 Nov): one drawer for every feed (Activity log, client profile → Activity).
/// The server builds the content (`GET activity/<id>/`): a workout shows its exercises and sets (weight × reps, time,
/// BPM vs target), a meal its foods and time, a check-in its answers, a change old → new and who made it.
/// "View client" opens the client profile on the matching tab; [onOpen] does it in place when the profile is open.
Future<void> showActivityDetail(BuildContext context, Map row, {void Function(String tab, String? log)? onOpen}) {
  final load = Services.api.get<Map>('activity/${row['id']}/');
  final client = row['client'] != null && '${row['client']}'.isNotEmpty;
  return showAppDrawer<void>(
    context,
    title: '${row['actor_label'] ?? ''} ${row['verb'] ?? ''}'.trim(),
    sub: _sub(row),
    icon: AppIcons.clock,
    builder: (ctx) => FutureBuilder<Map>(
      future: load,
      builder: (ctx, s) {
        if (s.hasError) {
          final e = s.error;
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Text(e is ApiError ? e.message : 'Could not load this', style: AppText.s(13, W.w5, color: AppColors.muted)),
          );
        }
        if (!s.hasData) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
        return Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: ActivityDetailBody(s.data!));
      },
    ),
    footer: (ctx) => [
      AppButton('Close', expand: ctx.isPhone && !client, onPressed: () => Navigator.of(ctx).pop()),
      if (client)
        AppButton.primary(
          'View client',
          icon: AppIcons.arrowRight,
          expand: ctx.isPhone,
          onPressed: () async {
            final d = await load.catchError((_) => const <String, dynamic>{});
            final tab = '${d['tab'] ?? 'overview'}', log = d['log'] as String?;
            if (!ctx.mounted) return;
            Navigator.of(ctx).pop();
            if (onOpen != null) {
              onOpen(tab, log);
            } else if (context.mounted) {
              context.go(Uri(path: '/clients/${row['client']}', queryParameters: {'tab': tab, 'log': ?log}).toString());
            }
          },
        ),
    ],
  );
}

String _sub(Map row) {
  final t = DateTime.tryParse('${row['created_at']}')?.toLocal();
  return [if ('${row['client_name'] ?? ''}'.isNotEmpty) '${row['client_name']}', if (t != null) DateFormat('EEE, d MMM · h:mm a').format(t)].join(' · ');
}

/// The drawer body: the change (old struck → new), stat tiles, then one block per section (exercise / foods /
/// answers) and the note.
class ActivityDetailBody extends StatelessWidget {
  const ActivityDetailBody(this.d, {super.key});
  final Map d;

  @override
  Widget build(BuildContext context) {
    final change = d['change'] as Map?;
    final stats = ((d['stats'] as List?) ?? const []).cast<Map>();
    final sections = ((d['sections'] as List?) ?? const []).cast<Map>();
    final note = '${d['note'] ?? ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (change != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text('Change', style: AppText.s(12, W.w6, color: AppColors.muted)),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      '${change['from']}'.isEmpty ? '—' : '${change['from']}',
                      style: AppText.s(14, W.w5, color: AppColors.muted).copyWith(decoration: TextDecoration.lineThrough, decorationColor: AppColors.muted),
                    ),
                    const AppIcon(AppIcons.arrowRight, size: 14, color: AppColors.muted),
                    Text('${change['to']}'.isEmpty ? '—' : '${change['to']}', style: AppText.s(14, W.w7, color: AppColors.accentText)),
                  ],
                ),
                Text('By ${d['who']}${'${d['source'] ?? ''}'.isEmpty ? '' : ' · ${d['source']}'}', style: AppText.s(12, W.w5, color: AppColors.muted)),
              ],
            ),
          ),
        if (stats.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in stats)
                Container(
                  constraints: const BoxConstraints(minWidth: 96),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.line),
                    borderRadius: AppRadius.all(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text('${s['label']}', style: AppText.s(11.5, W.w6, color: AppColors.muted)),
                      Text('${s['value']}', style: AppText.s(14, W.w7)),
                    ],
                  ),
                ),
            ],
          ),
        for (final sec in sections) _section(sec),
        if (note.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(10)),
            child: Text(note, style: AppText.s(13, W.w5, color: AppColors.text2, h: 1.4)),
          ),
      ],
    );
  }

  Widget _section(Map sec) {
    final rows = ((sec['rows'] as List?) ?? const []).cast<Map>();
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.line),
        borderRadius: AppRadius.all(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text('${sec['title']}', style: AppText.s(14, W.w7)),
                if ('${sec['sub'] ?? ''}'.isNotEmpty) Text('${sec['sub']}', style: AppText.s(12, W.w5, color: AppColors.muted)),
              ],
            ),
          ),
          for (final r in rows)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 1,
                      children: [
                        Text('${r['label']}', style: AppText.s(13, W.w5, color: AppColors.text2, h: 1.35)),
                        if ('${r['sub'] ?? ''}'.isNotEmpty) Text('${r['sub']}', style: AppText.s(11.5, W.w5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Flexible(
                    child: Text('${r['value']}', textAlign: TextAlign.right, style: AppText.s(13, W.w7, h: 1.35)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
