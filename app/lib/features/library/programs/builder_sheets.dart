import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../core/widgets/rest_picker.dart';
import 'set_rests.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/badge.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/select.dart';
import '../../trainer/client_profile/cp_content_drawers.dart' show drEveryone, DrOpt, DrOpts, DrScrollList;
import '../../trainer/client_profile/cp_plans_model.dart' show exercisesOf, exName;
import '../../trainer/client_profile/cp_plans_edit.dart' show showExercisePicker;
import '../../trainer/client_profile/cp_plans_parts.dart' show MediaTile;
import '../../trainer/me/me_common.dart' show meField;
import '../lib_common.dart';
import 'builder_model.dart';
import '../../../core/widgets/tooltip.dart';

/// One-field modal: Rename program, Rename day, Add day. Returns the trimmed text.
Future<String?> showNameModal(BuildContext context,
    {required String title, required String sub, required String label, String initial = '', String? placeholder, required String button, AppIconData icon = AppIcons.edit}) async {
  final c = TextEditingController(text: initial);
  final err = ValueNotifier<String?>(null);
  void save(BuildContext ctx) {
    final v = c.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (v.length < 2) {
      err.value = 'Enter at least 2 letters.';
      return;
    }
    Navigator.of(ctx).pop(v);
  }

  final r = await showAppModal<String>(
    context,
    title: title,
    body: sub,
    icon: icon,
    content: (ctx) => ValueListenableBuilder(
      valueListenable: err,
      builder: (_, e, _) => meField(label,
          AppTextField(controller: c, placeholder: placeholder, autofocus: true, onChanged: (_) => err.value = null, onSubmitted: (_) => save(ctx)),
          req: true, error: e, hint: placeholder),
    ),
    actions: (ctx) => [
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      AppButton.primary(button, icon: AppIcons.check, expand: ctx.isPhone, onPressed: () => save(ctx)),
    ],
  );
  disposeLater([c, err]);
  return r;
}

/// "Edit sets and rest": a live line on top, Sets / Rest / RPE steppers, Reps, Tempo and a note. Returns the new values.
Future<Map<String, dynamic>?> showSetsModal(BuildContext context, Map e) async {
  var sets = (e['sets'] as num?)?.toInt() ?? 3, rest = (e['rest_seconds'] as num?)?.toInt() ?? 90, rpe = (e['rpe'] as num?)?.toInt() ?? 0;
  // rest after warm-up / drop sets (null = same as working sets) and the lock (tracker G47)
  int? restWu = (e['rest_warmup_seconds'] as num?)?.toInt(), restDrop = (e['rest_drop_seconds'] as num?)?.toInt();
  var restLock = e['rest_locked'] == true;
  Object? setRests = e['set_rests']; // one set's own rest / extra timer (M75)
  final reps = TextEditingController(text: '${e['reps'] ?? ''}');
  final tempo = TextEditingController(text: '${e['tempo'] ?? ''}');
  final note = TextEditingController(text: '${e['note'] ?? ''}');
  final cardio = isCardio(e);
  final bpmLo = TextEditingController(text: '${e['bpm_min'] ?? ''}');
  final bpmHi = TextEditingController(text: '${e['bpm_max'] ?? ''}');
  final bpmErr = ValueNotifier<String?>(null);
  final line = ValueNotifier('');
  final repsErr = ValueNotifier<String?>(null);
  void upd() => line.value = '$sets × ${reps.text.trim().isEmpty ? '–' : reps.text.trim()}${rpe > 0 ? ' · RPE $rpe' : ''}'
      '${tempo.text.trim().isEmpty ? '' : ' · Tempo ${tempo.text.trim()}'} · Rest ${restShort(rest)}';
  upd();
  final r = await showAppModal<Map<String, dynamic>>(
    context,
    title: exNameOf(e),
    width: 480,
    icon: AppIcons.dumbbell,
    lead: null,
    content: (ctx) => StatefulBuilder(builder: (ctx, set) {
      Widget pair(Widget a, Widget b) => ctx.isPhone
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [a, b])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Expanded(child: a), Expanded(child: b)]);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        ValueListenableBuilder(valueListenable: line, builder: (_, l, _) => Text(l, style: AppText.s(13, W.w6, color: AppColors.muted))),
        pair(
          meField('Sets', LibStepper(value: sets, unit: '', min: 1, max: 12, onChanged: (v) => set(() {
                sets = v;
                upd();
              }))),
          ValueListenableBuilder(
            valueListenable: repsErr,
            builder: (_, er, _) => meField('Reps', AppTextField(controller: reps, placeholder: '8–10', onChanged: (_) {
              repsErr.value = null;
              upd();
            }), hint: 'e.g. 8–10, AMRAP, 45 s', error: er),
          ),
        ),
        pair(
          // rest on minute / second wheels (Probid 17 Nov)
          meField('Rest after each set', RestField(value: rest, maxMinutes: 5, onChanged: (v) => set(() {
                rest = (v ?? rest).clamp(0, 300);
                upd();
              }))),
          meField('RPE (0 = not set)', LibStepper(value: rpe, unit: '', min: 0, max: 10, onChanged: (v) => set(() {
                rpe = v;
                upd();
              }))),
        ),
        pair(
          meField('Rest after a warm-up set', RestField(title: 'Rest after a warm-up set', value: restWu, sameAs: rest, onChanged: (v) => set(() => restWu = v?.clamp(0, 300)))),
          meField('Rest after a drop set', RestField(title: 'Rest after a drop set', value: restDrop, sameAs: rest, onChanged: (v) => set(() => restDrop = v?.clamp(0, 300)))),
        ),
        SetRestsEditor(
          sets: sets,
          value: setRests,
          workRest: rest,
          onChanged: (v) => set(() => setRests = v),
        ),
        Row(spacing: 10, children: [
          AppToggle(value: restLock, onChanged: (v) => set(() => restLock = v)),
          Expanded(
            child: Text(restLock ? 'Rest is locked: the client cannot change it' : 'The client can change the rest in the workout',
                style: AppText.s(13, W.w6, color: AppColors.text2)),
          ),
        ]),
        meField('Tempo (optional)', AppTextField(controller: tempo, placeholder: '3-1-1', onChanged: (_) => upd()), hint: 'e.g. 3-1-1'),
        if (cardio)
          ValueListenableBuilder(
            valueListenable: bpmErr,
            builder: (_, er, _) => meField(
              'Target heart rate (BPM)',
              Row(spacing: 10, children: [
                Expanded(child: AppTextField(controller: bpmLo, placeholder: 'Min, e.g. 120', keyboard: TextInputType.number, onChanged: (_) => bpmErr.value = null)),
                Text('to', style: AppText.s(13, W.w6, color: AppColors.muted)),
                Expanded(child: AppTextField(controller: bpmHi, placeholder: 'Max, e.g. 140', keyboard: TextInputType.number, onChanged: (_) => bpmErr.value = null)),
              ]),
              hint: 'The client sees this range and logs the BPM they reached.',
              error: er,
            ),
          ),
        meField('Note for the client (optional)', AppTextField(controller: note, placeholder: 'e.g. 30° incline only', maxLines: 3, minLines: 2)),
      ]);
    }),
    actions: (ctx) => [
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      AppButton.primary('Update', icon: AppIcons.check, expand: ctx.isPhone, onPressed: () {
        if (reps.text.trim().isEmpty) {
          repsErr.value = 'Enter reps, e.g. 8–10, AMRAP, 45 s.';
          return;
        }
        final lo = int.tryParse(bpmLo.text.trim()), hi = int.tryParse(bpmHi.text.trim());
        if (cardio && ((lo != null && (lo < 30 || lo > 250)) || (hi != null && (hi < 30 || hi > 250)))) {
          bpmErr.value = 'BPM must be 30 to 250.';
          return;
        }
        if (cardio && lo != null && hi != null && hi < lo) {
          bpmErr.value = 'Max must not be below min.';
          return;
        }
        Navigator.of(ctx).pop({
          if (cardio) 'bpm_min': lo,
          if (cardio) 'bpm_max': hi,
          'sets': sets,
          'reps': reps.text.trim(),
          'rest_seconds': rest,
          'rest_warmup_seconds': restWu == null || restWu == rest ? null : restWu,
          'rest_drop_seconds': restDrop == null || restDrop == rest ? null : restDrop,
          'rest_locked': restLock,
          'set_rests': SetRest.toApi(setRests, sets),
          'rpe': rpe == 0 ? null : rpe,
          'tempo': tempo.text.trim(),
          'note': note.text.trim(),
        });
      }),
    ],
  );
  disposeLater([reps, tempo, note, line, repsErr, bpmLo, bpmHi, bpmErr]);
  return r;
}

String exNameOf(Map e) => '${(e['override'] as Map?)?['name'] ?? exDetail(e)['name'] ?? 'Exercise'}';

/// "Edit for this program": this program's own copy of a library exercise — its name, video (same as the library,
/// another video from the Content library, or a YouTube link), how-to steps and form cues. Returns the new
/// `override` ({} = reset to the library version), or null when closed.
Future<Map?> showEditForProgram(BuildContext context, Map e, {required String program, required String dayHead}) async {
  final lib = exDetail(e);
  final o = Map<String, dynamic>.from((e['override'] as Map?) ?? const {});
  final name = TextEditingController(text: '${o['name'] ?? lib['name'] ?? ''}');
  final yt = TextEditingController(text: '${o['youtube_url'] ?? ''}');
  var video = o['youtube_url'] != null && '${o['youtube_url']}'.isNotEmpty ? 'yt' : (o['video'] != null ? 'cl' : 'lib');
  String? contentId = o['video'] == null ? null : '${o['video']}';
  final steps = [for (final s in (o['how_to'] ?? lib['how_to'] ?? const []) as List) TextEditingController(text: '$s')];
  final cues = [for (final s in (o['form_cues'] ?? lib['form_cues'] ?? const []) as List) TextEditingController(text: '$s')];
  final videos = Services.api.get<Map>('content/', query: {'kind': 'video', 'page_size': 100}).then((r) => [for (final x in r['results'] as List) x as Map]).catchError((_) => <Map>[]);
  final ytErr = ValueNotifier<String?>(null);
  final edited = (e['override'] as Map?)?.isNotEmpty == true;

  Widget lines(StateSetter set, List<TextEditingController> list, String ph, String add) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        for (final (i, c) in list.indexed)
          Row(spacing: 10, children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
              child: Text('${i + 1}', style: AppText.s(11, W.w8, color: AppColors.accentText)),
            ),
            Expanded(child: AppTextField(controller: c, placeholder: ph)),
            AppIconButton(AppIcons.close, tooltip: 'Remove', ghost: true, small: true, onPressed: () => set(() => list.removeAt(i))),
          ]),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(add, kind: BtnKind.text, icon: AppIcons.plus, onPressed: () => set(() => list.add(TextEditingController()))),
        ),
      ]);

  final r = await showAppDrawer<Map>(
    context,
    title: 'Edit for this program',
    sub: '${lib['name']} · $dayHead',
    icon: AppIcons.edit,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        const SizedBox(height: 0),
        _note(TextSpan(children: [
          const TextSpan(text: 'Changes stay inside '),
          TextSpan(text: program, style: AppText.s(12.5, W.w7, color: AppColors.text2)),
          const TextSpan(text: '. The exercise library and other programs keep the original. While it is edited here, library updates skip it in this program.'),
        ])),
        meField('Name in this program', AppTextField(controller: name), hint: 'Library name: ${lib['name']}'),
        meField(
          'Video',
          Container(
            decoration: BoxDecoration(borderRadius: AppRadius.all(10), border: Border.all(color: AppColors.line2)),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DrOpts([
              DrOpt(title: 'Same as library', sub: '${lib['name']}', thumb: const MediaTile(tone: 0, size: 40), on: video == 'lib', onTap: () => set(() => video = 'lib')),
              DrOpt(title: 'Another video from Content library', sub: 'Pick one of your videos', thumb: const MediaTile(tone: 1, size: 40), on: video == 'cl', onTap: () => set(() => video = 'cl')),
              DrOpt(title: 'YouTube link', sub: 'Plays inside the app', thumb: const MediaTile(tone: 2, size: 40), on: video == 'yt', onTap: () => set(() => video = 'yt')),
            ]),
          ),
        ),
        if (video == 'cl')
          FutureBuilder<List<Map>>(
            future: videos,
            builder: (_, s) {
              final list = s.data ?? const <Map>[];
              final cur = list.where((x) => '${x['id']}' == contentId).firstOrNull;
              return meField(
                'Video from Content library',
                list.isEmpty && s.hasData
                    ? Text('No videos in the Content library yet.', style: AppText.s(12.5, W.w5, color: AppColors.muted))
                    : AppSelect(cur == null ? (s.hasData ? 'Pick a video' : 'Loading…') : '${cur['title']}', entries: [
                        for (final x in list) MenuEntry('${x['title']}', selected: '${x['id']}' == contentId, onTap: () => set(() => contentId = '${x['id']}')),
                      ]),
              );
            },
          ),
        if (video == 'yt')
          ValueListenableBuilder(
            valueListenable: ytErr,
            builder: (_, er, _) => meField('YouTube link', AppTextField(controller: yt, placeholder: 'https://youtu.be/…', onChanged: (_) => ytErr.value = null), hint: 'Plays inside the app.', error: er),
          ),
        meField('How to', lines(set, steps, 'Write the step', 'Add step')),
        meField('Form cues', lines(set, cues, 'Write the cue', 'Add cue')),
        Container(
          padding: const EdgeInsets.only(top: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
            Text('Muscles', style: AppText.s(13, W.w6)),
            Expanded(child: Text(exMuscles(e, library: false), style: AppText.s(13, W.w6, color: AppColors.text2))),
            Text('From the library', style: AppText.cap),
          ]),
        ),
        const SizedBox(height: 4),
      ]);
    }),
    footer: (ctx) => [
      if (edited)
        ctx.isPhone
            ? SizedBox(width: double.infinity, child: AppButton('Reset to library', kind: BtnKind.text, onPressed: () => Navigator.of(ctx).pop(<String, dynamic>{})))
            : AppButton('Reset to library', kind: BtnKind.text, onPressed: () => Navigator.of(ctx).pop(<String, dynamic>{})),
      if (!ctx.isPhone) const Spacer(),
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      AppButton.primary('Save for this program', icon: AppIcons.check, expand: ctx.isPhone, onPressed: () {
        final link = yt.text.trim();
        if (video == 'yt' && !RegExp(r'(youtu\.be/|youtube\.com/)').hasMatch(link)) {
          ytErr.value = 'Paste a YouTube link.';
          return;
        }
        final n = name.text.trim();
        final out = <String, dynamic>{
          if (n.isNotEmpty && n != '${lib['name']}') 'name': n,
          if (video == 'cl' && contentId != null) 'video': contentId,
          if (video == 'yt') 'youtube_url': link,
        };
        final st = [for (final c in steps) c.text.trim()].where((s) => s.isNotEmpty).toList();
        final cu = [for (final c in cues) c.text.trim()].where((s) => s.isNotEmpty).toList();
        if (st.join('\n') != ((lib['how_to'] as List?) ?? const []).join('\n')) out['how_to'] = st;
        if (cu.join('\n') != ((lib['form_cues'] as List?) ?? const []).join('\n')) out['form_cues'] = cu;
        Navigator.of(ctx).pop(out);
      }),
    ],
  );
  disposeLater([name, yt, ytErr, ...steps, ...cues]);
  return r;
}

Widget _note(InlineSpan text) => Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(AppRadius.item)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
        const Padding(padding: EdgeInsets.only(top: 2), child: AppIcon(AppIcons.info, size: 15, color: AppColors.muted)),
        Expanded(child: Text.rich(text, style: AppText.s(12.5, W.w5, color: AppColors.text2, h: 1.5))),
      ]),
    );

/// Assign to clients: every client this person can see, ticked = follows this program. "On X" shows another
/// program. Save makes the followers exactly the ticked clients (only the ones listed here).
Future<(int, int)?> showAssignModal(BuildContext context, BuilderModel m) async {
  final opts = Services.api.get<List>('programs/assign-options/');
  final current = Services.api.get<List>('programs/${m.id}/clients/');
  final data = Future.wait([opts, current]);
  final picked = ValueNotifier<Set<String>?>(null);
  final q = ValueNotifier('');
  var saving = false;
  final r = await showAppModal<(int, int)>(
    context,
    title: 'Assign to clients',
    body: '${m.name} · ${plural(m.weeks.length, 'week')}',
    icon: AppIcons.assign,
    width: 500,
    content: (ctx) => FutureBuilder(
      future: data,
      builder: (ctx, s) {
        if (s.hasError) return const EmptyState('Could not load your clients');
        if (!s.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)));
        final all = [for (final x in s.data![0]) x as Map];
        final on = {for (final x in s.data![1]) '${((x as Map)['client'] as Map?)?['id'] ?? x['client']}'};
        picked.value ??= on;
        return ListenableBuilder(
          listenable: Listenable.merge([picked, q]),
          builder: (ctx, _) {
            final rows = all.where((c) => q.value.isEmpty || '${c['full_name']}'.toLowerCase().contains(q.value)).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
              AppSearchField(placeholder: 'Search clients', icon: AppIcons.search, onChanged: (v) => q.value = v.trim().toLowerCase()),
              if (all.isEmpty)
                Text('You have no clients yet.', style: AppText.s(13, W.w5, color: AppColors.muted))
              else if (rows.isEmpty)
                Text('No client matches.', style: AppText.s(13, W.w5, color: AppColors.muted))
              else
                DrScrollList(rows: 6, [
                  if (rows.length > 1) drEveryone(rows, picked, searching: q.value.isNotEmpty),
                  for (final c in rows)
                    () {
                      final id = '${c['id']}', sel = picked.value!.contains(id);
                      final other = '${c['current_program'] ?? ''}';
                      return DrOpt(
                        title: '${c['full_name']}',
                        sub: ['${c['goal'] ?? ''}', '${c['trainer'] ?? ''}'].where((x) => x.isNotEmpty).join(' · '),
                        multi: true,
                        on: sel,
                        thumb: AppAvatar('${c['full_name']}', size: 28, initials: '${c['initials'] ?? ''}', colors: AppColors.avatarCode('${c['avatar_color'] ?? 'c1'}')),
                        end: !sel && other.isNotEmpty && other != m.name ? 'On $other' : null,
                        onTap: () => picked.value = sel ? ({...picked.value!}..remove(id)) : {...picked.value!, id},
                      );
                    }(),
                ]),
              Text('Clients follow this master plan as it is. A trainer can make a custom version for one client from the client page.',
                  style: AppText.s(12, W.w5, color: AppColors.muted)),
            ]);
          },
        );
      },
    ),
    actions: (ctx) => [
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      StatefulBuilder(
        builder: (bctx, set) => ValueListenableBuilder(
          valueListenable: picked,
          builder: (_, p, _) => AppButton.primary(
            p == null || p.isEmpty ? 'Save · no clients' : 'Save · ${plural(p.length, 'client')}',
            icon: AppIcons.check,
            expand: ctx.isPhone,
            loading: saving,
            onPressed: p == null
                ? null
                : () async {
                    set(() => saving = true);
                    try {
                      final res = await Services.api.post<Map>('programs/${m.id}/assign/', {'clients': p.toList()});
                      if (ctx.mounted) Navigator.of(ctx).pop((((res['added'] as num?) ?? 0).toInt(), ((res['removed'] as num?) ?? 0).toInt()));
                    } on ApiError catch (e) {
                      set(() => saving = false);
                      if (ctx.mounted) showToast(ctx, 'Could not save it', sub: e.message, kind: ToastKind.err);
                    }
                  },
          ),
        ),
      ),
    ],
  );
  disposeLater([picked, q]);
  return r;
}

/// Assigned clients drawer: who follows this program, Master or Custom; a row opens the client.
/// Returns true for "Change clients" / "Assign clients".
Future<bool?> showClientsDrawer(BuildContext context, BuilderModel m) {
  final rows = Services.api.get<List>('programs/${m.id}/clients/');
  String subOf(int n) => n == 0 ? 'Nobody follows this program yet' : '$n ${n == 1 ? 'follows' : 'follow'} ${m.name}';
  return showAppDrawer<bool>(
    context,
    title: 'Assigned clients',
    sub: subOf(m.clientCount),
    icon: AppIcons.clientsAlt,
    builder: (ctx) => FutureBuilder<List>(
      future: rows,
      builder: (ctx, s) {
        if (s.hasError) return const EmptyState('Could not load the clients');
        if (!s.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)));
        final list = [for (final x in s.data!) x as Map];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (list.isEmpty)
            Padding(padding: const EdgeInsets.all(28), child: Text('Nobody follows this program yet.', textAlign: TextAlign.center, style: AppText.s(13, W.w5, color: AppColors.muted))),
          for (final a in list)
            () {
              final c = (a['client'] as Map?) ?? const {};
              final custom = a['custom'] == true;
              return Hover(
                onTap: () {
                  Navigator.of(ctx).pop();
                  context.go('/clients/${c['id']}?tab=plans');
                },
                builder: (_, h, _) => Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  decoration: BoxDecoration(color: h ? AppColors.hover : null, border: const Border(bottom: BorderSide(color: AppColors.line))),
                  child: Row(spacing: 12, children: [
                    AppAvatar('${c['full_name']}', size: 32, initials: '${c['initials'] ?? ''}', colors: AppColors.avatarCode('${c['avatar_color'] ?? 'c1'}')),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                        Text('${c['full_name']}', style: AppText.s(13.5, W.w7)),
                        Text(['${a['goal'] ?? ''}', '${a['trainer'] ?? ''}'].where((x) => x.isNotEmpty).join(' · '), style: AppText.s(12, W.w5, color: AppColors.muted)),
                      ]),
                    ),
                    AppBadge(custom ? 'Custom' : 'Master', tone: custom ? Tone.warn : Tone.info, plain: true),
                    const AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.muted),
                  ]),
                ),
              );
            }(),
          const SizedBox(height: 14),
          _note(const TextSpan(children: [
            TextSpan(text: 'Master', style: TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: ' follows this plan as it is. '),
            TextSpan(text: 'Custom', style: TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: ' has changes made only for that client, which stay when the master plan is updated.'),
          ])),
          const SizedBox(height: 8),
        ]);
      },
    ),
    footer: (ctx) => [
      if (!ctx.isPhone) Expanded(child: CutText(subOf(m.clientCount), style: AppText.cap, maxLines: 1, overflow: TextOverflow.ellipsis)),
      AppButton('Close', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      if (m.canAssign && !m.archived)
        AppButton.primary(m.clientCount > 0 ? 'Change clients' : 'Assign clients', icon: AppIcons.assign, expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop(true)),
    ],
  );
}

/// "Copy week to…" (Probid 1 Dec): every other week with a tick (and how many days it has now) plus "A new week".
/// [weeks]: (number, workout days, all days). Returns the picked week numbers; a new week is `weeks.length + 1`.
Future<Set<int>?> showCopyWeekModal(BuildContext context, {required int from, required List<(int, int, int)> weeks}) {
  final picked = ValueNotifier<Set<int>>({});
  final newWeek = weeks.length + 1;
  final others = [for (final w in weeks) if (w.$1 != from) w];
  return showAppModal<Set<int>>(
    context,
    title: 'Copy week $from to…',
    body: 'Its days, exercises, sets and notes go into every week you tick.',
    icon: AppIcons.copy,
    width: 460,
    content: (ctx) => ListenableBuilder(
      listenable: picked,
      builder: (ctx, _) {
        final later = [for (final w in others) if (w.$1 > from) w.$1];
        final allLater = later.isNotEmpty && picked.value.containsAll(later);
        void flip(int n) => picked.value = picked.value.contains(n) ? ({...picked.value}..remove(n)) : {...picked.value, n};
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          DrScrollList(rows: 7, [
            if (later.length > 1)
              DrOpt(
                title: 'All later weeks',
                sub: 'Weeks ${later.first}–${later.last}',
                multi: true,
                on: allLater,
                thumb: const IconTile(AppIcons.calendar, size: 28),
                onTap: () => picked.value = allLater ? ({...picked.value}..removeAll(later)) : {...picked.value, ...later},
              ),
            for (final (n, work, all) in others)
              DrOpt(
                title: 'Week $n',
                sub: all == 0 ? 'Empty' : '${plural(work, 'workout day')}${all > work ? ' · ${plural(all - work, 'rest day')}' : ''} · will be replaced',
                multi: true,
                on: picked.value.contains(n),
                onTap: () => flip(n),
              ),
            DrOpt(title: 'A new week', sub: 'Adds week $newWeek', multi: true, on: picked.value.contains(newWeek), onTap: () => flip(newWeek)),
          ]),
          if (others.isEmpty) Text('This plan has one week. Tick "A new week" to make week 2.', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
        ]);
      },
    ),
    actions: (ctx) => [
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      ListenableBuilder(
        listenable: picked,
        builder: (_, _) => AppButton.primary(picked.value.isEmpty ? 'Copy' : 'Copy to ${plural(picked.value.length, 'week')}',
            icon: AppIcons.copy, expand: ctx.isPhone, onPressed: picked.value.isEmpty ? null : () => Navigator.of(ctx).pop(picked.value)),
      ),
    ],
  ).whenComplete(picked.dispose);
}

/// "Import from a plan" (Probid 1 Dec, tracker Q2): pick a past plan (this client's plans first when [clientId]
/// is given, then the library), a week and a day, tick exercises. Returns copies of the picked rows (sets, reps,
/// rest, notes) with no ids, ready to add to the day being edited.
Future<List<Map>?> showImportExercisesModal(BuildContext context, {String? clientId, String sub = ''}) {
  final st = _ImportState(clientId)..loadPlans();
  return showAppModal<List<Map>>(
    context,
    title: 'Import from a plan',
    body: sub.isEmpty ? 'Pick a plan, a week and a day, then tick the exercises to add.' : sub,
    icon: AppIcons.download,
    width: 520,
    content: (ctx) => ListenableBuilder(listenable: st, builder: (ctx, _) => st.build(ctx)),
    actions: (ctx) => [
      AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop()),
      ListenableBuilder(
        listenable: st,
        builder: (_, _) => AppButton.primary(st.picked.isEmpty ? 'Import' : 'Import ${plural(st.picked.length, 'exercise')}',
            icon: AppIcons.plus, expand: ctx.isPhone, onPressed: st.picked.isEmpty ? null : () => Navigator.of(ctx).pop(st.result())),
      ),
    ],
  ).whenComplete(st.dispose);
}

class _ImportState extends ChangeNotifier {
  _ImportState(this.clientId);
  final String? clientId;
  bool loading = true, loadingTree = false, gone = false;
  String? error;
  List<(String, String, String)> plans = const []; // (key, name, sub); key "c:<assignment>" or "p:<program>"
  String? plan;
  Map? tree;
  int week = 1, day = -1;
  final picked = <int>{};

  void _tell() {
    if (!gone) notifyListeners();
  }

  @override
  void dispose() {
    gone = true;
    super.dispose();
  }

  Future<void> loadPlans() async {
    try {
      final out = <(String, String, String)>[];
      if (clientId != null) {
        final r = await Services.api.get<Map>('clients/$clientId/programs/');
        for (final (k, l) in const [('current', 'Current plan'), ('up_next', 'Up next'), ('history', 'Past plan')]) {
          for (final a in (r[k] as List? ?? const [])) {
            out.add(('c:${a['id']}', '${a['program_name']}', '$l · ${a['weeks']} weeks'));
          }
        }
      }
      final p = await Services.api.get<Map>('programs/', query: {'tab': 'active', 'page_size': 100});
      for (final x in (p['results'] as List? ?? const [])) {
        out.add(('p:${x['id']}', '${x['name']}', 'Library · ${x['weeks']} weeks'));
      }
      plans = out;
    } on ApiError catch (e) {
      error = e.message;
    }
    loading = false;
    _tell();
  }

  Future<void> pickPlan(String key) async {
    plan = key;
    tree = null;
    picked.clear();
    loadingTree = true;
    _tell();
    try {
      tree = key.startsWith('c:')
          ? await Services.api.get<Map>('clients/$clientId/programs/${key.substring(2)}/custom-structure/')
          : await Services.api.get<Map>('programs/${key.substring(2)}/');
      week = 1;
      day = _days.indexWhere((d) => exercisesOf(d).isNotEmpty);
    } on ApiError catch (e) {
      error = e.message;
    }
    loadingTree = false;
    _tell();
  }

  List<Map> get _weeks => [for (final w in (tree?['program_weeks'] as List? ?? const [])) w as Map]..sort((a, b) => (a['number'] as num).compareTo(b['number'] as num));
  List<Map> get _days {
    final w = _weeks.where((x) => x['number'] == week).firstOrNull;
    return [for (final d in (w?['days'] as List? ?? const [])) d as Map]..sort((a, b) => (a['weekday'] as num).compareTo(b['weekday'] as num));
  }

  List<Map> get _rows => day < 0 || day >= _days.length ? const [] : exercisesOf(_days[day]);

  List<Map> result() => [
        for (final (i, e) in _rows.indexed)
          if (picked.contains(i)) (jsonDecode(jsonEncode(e)) as Map)..remove('id')..['superset_group'] = '',
      ];

  Widget build(BuildContext ctx) {
    if (loading) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5)));
    if (error != null) return EmptyState('Could not load the plans', sub: error);
    if (plans.isEmpty) return Text('No plans yet.', style: AppText.s(13, W.w5, color: AppColors.muted));
    final p = plans.where((x) => x.$1 == plan).firstOrNull;
    const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final days = _days;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      meField('Plan', AppSelect(p == null ? 'Pick a plan' : p.$2, entries: [
        for (final (k, n, s) in plans) MenuEntry(n, sub: s, selected: k == plan, onTap: () => pickPlan(k)),
      ])),
      if (loadingTree) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5))),
      if (tree != null && !loadingTree) ...[
        Row(spacing: 10, children: [
          Expanded(
            child: meField('Week', AppSelect('Week $week', entries: [
              for (final w in _weeks)
                MenuEntry('Week ${w['number']}', selected: w['number'] == week, onTap: () {
                  week = (w['number'] as num).toInt();
                  day = _days.indexWhere((d) => exercisesOf(d).isNotEmpty);
                  picked.clear();
                  _tell();
                }),
            ])),
          ),
          Expanded(
            child: meField('Day', AppSelect(day < 0 || day >= days.length ? 'Pick a day' : '${names[(days[day]['weekday'] as num).toInt()]} · ${'${days[day]['name'] ?? ''}'.isEmpty ? 'Workout' : days[day]['name']}', entries: [
              for (final (i, d) in days.indexed)
                if (exercisesOf(d).isNotEmpty)
                  MenuEntry('${names[(d['weekday'] as num).toInt()]} · ${'${d['name'] ?? ''}'.isEmpty ? 'Workout' : d['name']}', sub: plural(exercisesOf(d).length, 'exercise'), selected: i == day, onTap: () {
                    day = i;
                    picked.clear();
                    _tell();
                  }),
            ])),
          ),
        ]),
        if (_rows.isEmpty)
          Text('No exercises on this day.', style: AppText.s(13, W.w5, color: AppColors.muted))
        else
          DrScrollList(rows: 6, [
            if (_rows.length > 1)
              DrOpt(
                title: 'All exercises',
                sub: plural(_rows.length, 'exercise'),
                multi: true,
                on: picked.length == _rows.length,
                onTap: () {
                  picked.length == _rows.length ? picked.clear() : picked.addAll([for (var i = 0; i < _rows.length; i++) i]);
                  _tell();
                },
              ),
            for (final (i, e) in _rows.indexed)
              DrOpt(
                title: exName(e),
                sub: '${e['sets']} × ${e['reps']}${(e['note'] ?? '').toString().isEmpty ? '' : ' · ${e['note']}'}',
                multi: true,
                on: picked.contains(i),
                onTap: () {
                  picked.contains(i) ? picked.remove(i) : picked.add(i);
                  _tell();
                },
              ),
          ]),
      ],
    ]);
  }
}


/// Exercise alternatives (Q5, Probid 1 Dec): up to 4 other exercises the client may do instead, like the food
/// swap in meals. Shown in the logger's Skip sheet as one-tap choices. Returns the new list, or null when unchanged.
Future<List<Map>?> showAlternativesModal(BuildContext context, Map e) async {
  final list = <Map>[for (final a in (e['alternatives_detail'] as List? ?? const [])) a as Map];
  final before = [for (final a in list) '${a['id']}'].join(',');
  final ok = await showAppModal<bool>(
    context,
    title: 'Alternatives for ${exName(e)}',
    body: 'Up to 4. The client can do one of these instead from Skip in the workout.',
    icon: AppIcons.swap,
    width: 480,
    content: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        if (list.isEmpty) Text('No alternatives yet.', style: AppText.s(13, W.w5, color: AppColors.muted)),
        for (final a in list)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(10)),
            child: Row(spacing: 8, children: [
              const AppIcon(AppIcons.swap, size: 15, color: AppColors.muted),
              Expanded(child: Text('${a['name'] ?? ''}', style: AppText.s(14, W.w6))),
              AppIconButton(AppIcons.close, tooltip: 'Remove', small: true, ghost: true, onPressed: () => set(() => list.remove(a))),
            ]),
          ),
        if (list.length < 4)
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton('Add alternative', icon: AppIcons.plus, size: BtnSize.sm, onPressed: () async {
              final picked = await showExercisePicker(ctx,
                  title: 'Add alternative',
                  sub: 'Instead of ${exName(e)}',
                  single: true,
                  need: 1,
                  have: {'${e['exercise']}', for (final a in list) '${a['id']}'},
                  alt: true);
              final p = picked?.firstOrNull;
              if (p == null || '${p['id']}' == '${e['exercise']}' || list.any((a) => '${a['id']}' == '${p['id']}')) return;
              set(() => list.add(p));
            }),
          ),
      ]),
    ),
    actions: (ctx) => [
      AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop()),
      AppButton.primary('Save', icon: AppIcons.check, onPressed: () => Navigator.of(ctx).pop(true)),
    ],
  );
  if (ok != true || [for (final a in list) '${a['id']}'].join(',') == before) return null;
  return list;
}

/// Puts [list] (from [showAlternativesModal]) on exercise row [e].
void setAlternatives(Map e, List<Map> list) {
  e['alternatives'] = [for (final a in list) '${a['id']}'];
  e['alternatives_detail'] = list;
}
