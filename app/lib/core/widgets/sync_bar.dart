import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/services.dart';
import '../../features/client/more/report_sheet.dart';
import '../icons/app_icons.dart';
import '../offline/outbox.dart';
import '../theme/theme.dart';
import 'hover.dart';
import 'overlays.dart';

/// Client app (Probid 7 Dec 2026): what the outbox holds, in one slim bar above the tabs.
/// - writes not saved (server refused or kept failing): "2 changes not saved" · Retry · Details (red)
/// - writes waiting while offline: "Saved offline · 3 changes (today, yesterday)" · they sync when back online
/// - writes waiting while online: "Syncing 3 changes…"
/// Nothing waiting: nothing shown.
class SyncBar extends StatelessWidget {
  const SyncBar({super.key});

  @override
  Widget build(BuildContext context) {
    final o = Services.outbox;
    return ListenableBuilder(
      listenable: Listenable.merge([o.waiting, o.failed, o.online]),
      builder: (context, _) {
        final failed = o.failed.value, waiting = o.waiting.value;
        if (failed.isEmpty && waiting.isEmpty) return const SizedBox.shrink();
        if (failed.isNotEmpty) {
          final n = failed.length;
          return _Bar(
            bg: AppColors.badBg,
            fg: AppColors.badText,
            icon: AppIcons.alert,
            text: '$n change${n == 1 ? '' : 's'} not saved',
            sub: failed.length == 1 ? failed.first.label : null,
            actions: [
              _Act('Details', () => showUnsavedSheet(context)),
              _Act('Retry', () => o.retryAll(), strong: true),
            ],
          );
        }
        final n = waiting.length;
        final days = _days(waiting);
        return _Bar(
          bg: o.online.value ? AppColors.infoBg : AppColors.sub,
          fg: o.online.value ? AppColors.infoText : AppColors.text2,
          icon: o.online.value ? AppIcons.reset : AppIcons.upload,
          text: o.online.value ? 'Syncing $n change${n == 1 ? '' : 's'}…' : 'Saved offline · $n change${n == 1 ? '' : 's'}',
          sub: o.online.value ? null : '${days.isEmpty ? '' : '$days · '}syncs when you are online',
          actions: [if (!o.online.value) _Act('Try now', () => o.flush())],
        );
      },
    );
  }

  /// "today, yesterday" — the days the waiting writes belong to.
  static String _days(List<OutboxItem> items) {
    final out = <String>[];
    for (final it in items) {
      final d = dayWord(it.day);
      if (d.isNotEmpty && !out.contains(d)) out.add(d);
    }
    return out.join(', ');
  }
}

/// "today", "yesterday", "Mon 5 Dec" for a yyyy-MM-dd.
String dayWord(String? ymd) {
  final d = DateTime.tryParse(ymd ?? '');
  if (d == null) return '';
  final n = DateTime.now();
  final t = DateTime(n.year, n.month, n.day);
  final diff = t.difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'today';
  if (diff == 1) return 'yesterday';
  return DateFormat('EEE d MMM').format(d);
}

class _Act {
  const _Act(this.label, this.onTap, {this.strong = false});
  final String label;
  final VoidCallback onTap;
  final bool strong;
}

class _Bar extends StatelessWidget {
  const _Bar({required this.bg, required this.fg, required this.icon, required this.text, this.sub, this.actions = const []});
  final Color bg, fg;
  final AppIconData icon;
  final String text;
  final String? sub;
  final List<_Act> actions;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          color: bg,
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(children: [
            AppIcon(icon, size: 16, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w7, color: fg)),
                if (sub != null && sub!.isNotEmpty) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w5, color: fg)),
              ]),
            ),
            for (final a in actions)
              Hover(
                onTap: a.onTap,
                builder: (_, h, _) => Container(
                  margin: const EdgeInsets.only(left: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: a.strong ? fg : (h ? AppColors.hover : Colors.transparent),
                    borderRadius: AppRadius.all(8),
                  ),
                  child: Text(a.label, style: AppText.s(12.5, W.w7, color: a.strong ? bg : fg)),
                ),
              ),
          ]),
        ),
      );
}

/// Details of the writes that were not saved: each with its day and the server's message, Retry / Discard.
Future<void> showUnsavedSheet(BuildContext context) => showAppSheet(
      context,
      title: 'Not saved',
      sub: 'These changes did not reach the server. Retry, or discard them.',
      webWidth: 440,
      listen: Services.outbox.failed,
      builder: (ctx) {
        final rows = Services.outbox.failed.value;
        if (rows.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text('Everything is saved.', textAlign: TextAlign.center, style: AppText.s(14, W.w6, color: AppColors.text2)),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final r in rows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                    Text('${r.label}${r.day == null ? '' : ' · ${dayWord(r.day)}'}', style: AppText.s(14, W.w7)),
                    Text(r.message, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                  ]),
                ),
                Hover(
                  onTap: () => Services.outbox.discard(r.id),
                  builder: (_, h, _) => Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('Discard', style: AppText.s(13, W.w7, color: h ? AppColors.red : AppColors.text2)),
                  ),
                ),
                Hover(
                  onTap: () => Services.outbox.retry(r.id),
                  builder: (_, h, _) => Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('Retry', style: AppText.s(13, W.w7, color: h ? AppColors.accentHover : AppColors.accent)),
                  ),
                ),
              ]),
            ),
          const SizedBox(height: 4),
          // Report (Probid 11 Dec 2026): the same errors go to the management, with a note and a photo
          Row(children: [
            Expanded(
              child: Hover(
                onTap: () {
                  final route = rows.first.route;
                  Navigator.of(ctx).pop();
                  GoRouter.of(context).go(route);
                },
                builder: (_, h, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('Go to the page', textAlign: TextAlign.center, style: AppText.s(13, W.w6, color: AppColors.accent)),
                ),
              ),
            ),
            Container(width: 1, height: 18, color: AppColors.line),
            Expanded(
              child: Semantics(
                button: true,
                label: 'Report this',
                child: Hover(
                  onTap: () {
                    final items = [...rows];
                    final page = GoRouterState.of(context).uri.path;
                    Navigator.of(ctx).pop();
                    showReportSheet(context, errors: items, page: page);
                  },
                  builder: (_, h, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [
                      AppIcon(AppIcons.flag, size: 14, color: AppColors.accent),
                      Text('Report this', style: AppText.s(13, W.w6, color: AppColors.accent)),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ]);
      },
    );

/// "Saved offline" pill for a card or row whose write is still waiting (Probid 7 Dec 2026).
class OfflinePill extends StatelessWidget {
  const OfflinePill({super.key, this.small = false});
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 6 : 8, vertical: small ? 2 : 3),
        decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(99), border: Border.all(color: AppColors.line2)),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
          AppIcon(AppIcons.upload, size: small ? 11 : 12, color: AppColors.text2),
          Text('Saved offline', style: AppText.s(small ? 10.5 : 11.5, W.w7, color: AppColors.text2)),
        ]),
      );
}

/// Rebuilds [builder] whenever the outbox's waiting list changes, with "is [pathPart] for [day] waiting?".
class OfflineWatch extends StatelessWidget {
  const OfflineWatch({super.key, required this.pathPart, this.day, required this.builder});
  final String pathPart;
  final String? day;
  final Widget Function(BuildContext context, bool waiting) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Services.outbox.waiting,
        builder: (context, _, _) => builder(context, Services.outbox.waits(pathPart, day: day)),
      );
}
