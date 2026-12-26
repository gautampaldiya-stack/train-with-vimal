import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/badge.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/select.dart';
import '../../../core/widgets/tabs.dart';
import '../../../core/widgets/tooltip.dart';
import '../../trainer/client_profile/cp_content_drawers.dart' show DrSwitch, drField;
import '../../client/checkins/checkins_model.dart' show CkQ, shownQs, compareLine, kidsIn, topQs;
import '../../client/checkins/checkins_answers.dart';
import '../../client/checkins/checkins_parts.dart' show CkChoice, CkDate, CkFollowUp, CkPhone, CkScaleAnswer, DashedBox;
import 'options_editor.dart';
import '../../../core/data/country_codes.dart';
import '../../../core/widgets/country_picker.dart';

/// Shared bits of Forms & check-ins and the Form builder (boards `Forms` / `FormBuilder` and their Mobile boards,
/// D-50): form kinds and answer types with their icons, the status badge, the Create form modal, the fillable
/// client preview and the question editor.

/// (key, label, Create form line, Form type menu label)
const formKinds = [
  ('onboarding', 'Onboarding questionnaire', 'Goal, history, diet and schedule. Filled in once after registration.', 'Onboarding'),
  ('weekly', 'Weekly check-in', 'Weight, measurements and how the week went. Sent on a schedule.', 'Weekly check-ins'),
  ('daily', 'Daily check-in', 'A 30-second morning pulse: weight, sleep and energy.', 'Daily check-ins'),
  ('survey', 'Survey / feedback', 'Program feedback, ratings and quick polls.', 'Surveys'),
  ('waiver', 'Waiver / consent', 'Statements the client agrees to before starting.', 'Waivers'),
];

String kindLabel(String k) => formKinds.firstWhere((x) => x.$1 == k, orElse: () => formKinds[3]).$2;

AppIconData kindIcon(String k) => switch (k) {
      'onboarding' => AppIcons.usersAlt,
      'weekly' => AppIcons.calendarAlt,
      'daily' => AppIcons.sun,
      'survey' => AppIcons.star,
      'waiver' => AppIcons.shield,
      _ => AppIcons.clipboard,
    };

/// `.hb-ic` tone per kind (t1 blue, t2 green, t3 orange, t4 purple; the "All forms" row is green).
(Color, Color) kindTone(String k) => AppColors.hbTones[const {'onboarding': 0, 'weekly': 1, 'daily': 2, 'survey': 3, 'waiver': 0}[k] ?? 1];

/// The 10 answer types (`QT`), API key → label.
const qTypes = [
  ('short', 'Short answer'),
  ('long', 'Long answer'),
  ('number', 'Number'),
  ('single', 'Single choice'),
  ('multiple', 'Multiple choice'),
  ('dropdown', 'Dropdown'),
  ('scale', 'Scale'),
  ('yes_no', 'Yes / No'),
  ('photo', 'Photo upload'),
  ('measures', 'Body measurements'),
  ('date', 'Date'),
  ('phone', 'Phone number'),
];
const choiceTypes = {'single', 'multiple', 'dropdown'};

/// The answer types a form of [kind] can ask: a daily check-in never asks photos or body measurements, they
/// belong to the weekly one (Probid 22 Dec; the server says the same).
List<(String, String)> qTypesFor(String? kind) =>
    kind == 'daily' ? [for (final t in qTypes) if (t.$1 != 'photo' && t.$1 != 'measures') t] : qTypes;

String qTypeLabel(String t) => qTypes.firstWhere((x) => x.$1 == t, orElse: () => qTypes.first).$2;

AppIconData qTypeIcon(String t) => switch (t) {
      'long' => AppIcons.qLong,
      'number' => AppIcons.qNumber,
      'single' => AppIcons.qSingle,
      'multiple' => AppIcons.qMulti,
      'dropdown' => AppIcons.qDropdown,
      'scale' => AppIcons.qScale,
      'yes_no' => AppIcons.checkCircle,
      'photo' => AppIcons.camera,
      'measures' => AppIcons.ruler,
      'date' => AppIcons.calendar,
      'phone' => AppIcons.phone,
      _ => AppIcons.qShort,
    };

String questionsLabel(int n) => '$n ${n == 1 ? 'question' : 'questions'}';

/// "18 Sep"; "just now" within a minute; "today, 4:12 pm".
String fmWhen(Object? iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '—';
  final now = DateTime.now();
  if (now.difference(d).inSeconds < 60) return 'just now';
  if (DateUtils.isSameDay(now, d)) return 'today, ${DateFormat('h:mm a').format(d).toLowerCase()}';
  return DateFormat(d.year == now.year ? 'd MMM' : 'd MMM yyyy').format(d);
}

/// Published (green) · Draft (amber, also a published form with unpublished changes) · Archived (grey).
(String, Tone) formStatus(Map f) {
  if (f['status'] == 'archived') return ('Archived', Tone.neutral);
  if (f['status'] == 'draft' || f['has_draft'] == true) return ('Draft', Tone.warn);
  return ('Published', Tone.ok);
}

/// One question in the builder (API shape `QuestionSerializer`). [key] stays the same while it moves.
class FmQ {
  FmQ(Map j)
      : id = (j['id'] as num?)?.toInt(),
        text = '${j['text'] ?? ''}',
        type = '${j['type'] ?? 'short'}',
        options = [for (final o in (j['options'] as List?) ?? const []) '$o'],
        scaleLabels = [for (final o in (j['scale_labels'] as List?) ?? const []) '$o'],
        other = j['allow_other'] == true,
        suggestions = [for (final o in (j['suggestions'] as List?) ?? const []) '$o'],
        allowSkip = j['allow_skip'] != false,
        settings = {...((j['settings'] as Map?) ?? const {}).cast<String, dynamic>()},
        help = '${j['help_text'] ?? ''}',
        required = j['required'] == true,
        metric = '${j['metric'] ?? ''}',
        profileKey = '${j['profile_key'] ?? ''}',
        key = UniqueKey();
  FmQ.blank(this.type)
      : id = null,
        text = '',
        options = [],
        scaleLabels = [],
        other = false,
        suggestions = [],
        allowSkip = true,
        settings = {},
        help = '',
        required = true,
        metric = '',
        profileKey = '',
        key = UniqueKey();

  int? id;
  String text, type, help, metric, profileKey;
  List<String> options, scaleLabels, suggestions;
  bool other, required, allowSkip;
  /// Question.settings: number input / limits / quick pick, choice style + subtitles, measurement units / required.
  Map<String, dynamic> settings;

  /// Set by the editor of a Yes / No question: its follow-ups as they now are (null = not touched).
  List<FmQ>? kids;
  final Key key;

  /// Fills a client profile field (the onboarding questionnaire): its answer type and options stay as they are.
  bool get keyed => profileKey.isNotEmpty;
  bool get choice => choiceTypes.contains(type);

  /// A duplicate (asNew) is a new question: no id, no profile field and no `uid`, so it holds no follow-ups.
  FmQ copy({bool asNew = false}) {
    final c = FmQ({...toJson(), if (asNew) 'id': null, if (asNew) 'profile_key': ''});
    if (asNew) c.settings.remove('uid');
    return c;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'type': type,
        'options': options,
        'scale_labels': scaleLabels,
        'allow_other': other,
        'suggestions': suggestions,
        'allow_skip': allowSkip,
        'settings': settings,
        'help_text': help,
        'required': required,
        'metric': metric,
        'profile_key': profileKey,
      };

  /// "4 options + Other" on a choice question.
  String get optionsLine => choice
      ? '${options.length} options${other ? ' + Other' : ''}'
      : type == 'measures'
          ? (options.isEmpty ? 'The client\'s tracked measurements' : '${options.length} measurements')
          : type == 'scale'
              ? '${settings['from'] ?? 1}–${settings['to'] ?? 5}${other ? ' + Other' : ''}'
              : '';
}

/// `.hb-ic.sm` tile of a form kind.
class KindTile extends StatelessWidget {
  const KindTile(this.kind, {super.key, this.size = 30});
  final String kind;
  final double size;
  @override
  Widget build(BuildContext context) {
    final t = kindTone(kind);
    return IconTile(kindIcon(kind), size: size, bg: t.$1, fg: t.$2, radius: 8, iconSize: 16);
  }
}

/// `.fm-qi`: grey tile (28) or bare small icon of an answer type.
class QTypeIcon extends StatelessWidget {
  const QTypeIcon(this.type, {super.key, this.small = false, this.color});
  final String type;
  final bool small;
  final Color? color;
  @override
  Widget build(BuildContext context) => small
      ? AppIcon(qTypeIcon(type), size: 13, color: color ?? AppColors.muted)
      : IconTile(qTypeIcon(type), size: 28, bg: AppColors.sub, fg: color ?? AppColors.text2, radius: 7, iconSize: 15);
}

/// `.pk-chk`: round (one choice) or square (many) tick.
class FmCheck extends StatelessWidget {
  const FmCheck({super.key, required this.on, this.square = false});
  final bool on, square;
  @override
  Widget build(BuildContext context) => Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: on ? AppColors.accent : AppColors.card,
          shape: square ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: square ? AppRadius.all(6) : null,
          border: Border.all(color: on ? AppColors.accent : AppColors.line2, width: 1.5),
        ),
        child: on ? const Center(child: AppIcon(AppIcons.check, size: 12, color: AppColors.onAccent)) : null,
      );
}

/// `.hb-note`: grey note with an icon.
class FmNote extends StatelessWidget {
  const FmNote(this.icon, this.text, {super.key});
  final AppIconData icon;
  final String text;
  @override
  // Plain icon + text, no grey box (Probid 13 Dec: never put text in a grey box inside a card).
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: AppIcon(icon, size: 16, color: AppColors.muted)),
          Expanded(child: Text(text, style: AppText.s(12, W.w5, color: AppColors.text2, h: 1.45))),
        ]);
}

// ─────────────────────────────── Create form

/// `Create form` modal: kind, name, Template / Blank form. Returns the new form (detail) or null.
Future<Map?> showCreateForm(BuildContext context) {
  var kind = 'weekly';
  var start = 'template';
  var typed = false;
  final name = TextEditingController(text: kindLabel(kind));
  String? error;
  var saving = false;
  return showAppModal<Map>(
    context,
    title: 'Create form',
    body: 'Pick what it is for, then add the questions',
    icon: AppIcons.clipboard,
    width: 540,
    content: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        drField(
          'What kind of form?',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, k) in formKinds.indexed)
              Hover(
                onTap: () => set(() {
                  kind = k.$1;
                  if (!typed) name.text = k.$2;
                }),
                builder: (_, h, _) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 9),
                  decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.line))),
                  child: Row(spacing: 10, children: [
                    FmCheck(on: kind == k.$1),
                    KindTile(k.$1),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                        Text(k.$2, style: AppText.s(13.5, W.w7, color: h ? AppColors.accentText : AppColors.text)),
                        Text(k.$3, style: AppText.s(12, W.w5, color: AppColors.muted, h: 1.4)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
        drField(
          'Name',
          AppTextField(controller: name, error: error, onChanged: (_) => typed = true),
        ),
        drField(
          'Start from',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            SegmentedTabs<String>(
              expand: true,
              items: const [TabItem('template', 'Template'), TabItem('blank', 'Blank form')],
              value: start,
              onChanged: (v) => set(() => start = v),
            ),
            Text(start == 'template' ? 'Starts with our standard questions. You can change every one of them.' : 'Starts empty. You add every question yourself.',
                style: AppText.s(12, W.w5, color: AppColors.muted)),
          ]),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.end, spacing: 8, children: [
          if (!ctx.isPhone) AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop()),
          Expanded(
            flex: ctx.isPhone ? 1 : 0,
            child: AppButton.primary('Continue to builder', trailingIcon: AppIcons.chevronRight, loading: saving, expand: ctx.isPhone, onPressed: () async {
              final n = name.text.trim();
              if (n.length < 2) return set(() => error = 'Enter a form name.');
              set(() {
                saving = true;
                error = null;
              });
              try {
                final r = await Services.api.post<Map>('forms/', {'name': n, 'type': kind, 'start': start});
                if (ctx.mounted) Navigator.of(ctx).pop(r);
              } on ApiError catch (e) {
                set(() {
                  saving = false;
                  error = e.fields['name']?.first ?? e.message;
                });
              }
            }),
          ),
        ]),
      ]),
    ),
  );
}

// ─────────────────────────────── Preview

/// `Preview` drawer: the form as the client sees it, and it can be filled in. Nothing is saved.
Future<void> showFormPreview(BuildContext context, {required String name, required List<FmQ> questions}) => showAppDrawer(
      context,
      title: name,
      sub: 'Client preview · ${questionsLabel(questions.length)}',
      icon: AppIcons.eye,
      builder: (_) => _Preview(questions),
      footer: (ctx) => [AppButton.primary('Close', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop())],
    );

class _Preview extends StatefulWidget {
  const _Preview(this.qs);
  final List<FmQ> qs;
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  /// The answers typed in the preview, by question index (never sent).
  final ans = <int, Object?>{};
  final _texts = <int, TextEditingController>{};

  @override
  void dispose() {
    for (final t in _texts.values) {
      t.dispose();
    }
    super.dispose();
  }

  /// The questions as the client app reads them, so the preview uses the client's own answer widgets (M76: "admin
  /// preview client jaisa").
  late final cks = [
    for (final (i, q) in widget.qs.indexed)
      CkQ({
        ...q.toJson(),
        'id': i,
        // the rows the client app gets from the server for a measurements question (no last values in a preview)
        if (q.type == 'measures') 'measures': _measureRows(q),
      }),
  ];

  static List<Map<String, dynamic>> _measureRows(FmQ q) {
    final units = (q.settings['units'] as Map?) ?? const {};
    final req = (q.settings['required'] as List?) ?? const [];
    return [
      for (final (k, l) in measureKeys)
        if (q.options.isEmpty ? defaultMeasures.contains(k) : q.options.contains(k))
          {'key': k, 'label': l, 'unit': k == 'body_fat' ? '%' : (k == 'muscle_mass' ? 'kg' : (units[k] == 'in' ? 'in' : 'cm')), 'required': req.contains(k)},
    ];
  }

  @override
  Widget build(BuildContext context) {
    final shown = shownQs(cks, (q) => ans[q.id]);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        for (final (i, q) in topQs(shown).indexed) _q(q, n: i + 1, kids: kidsIn(shown, q)),
        if (widget.qs.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.tableHead, borderRadius: AppRadius.all(10), border: Border.all(color: AppColors.line)),
            child: Text('This form has no questions yet.', style: AppText.s(13, W.w5, color: AppColors.muted)),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: AppColors.sub, borderRadius: AppRadius.all(8)),
          child: Row(spacing: 8, children: [
            AppIcon(AppIcons.eye, size: 16, color: AppColors.muted),
            Expanded(child: Text('This is how the client sees it. Answers typed here are not saved; follow-ups show as you answer.', style: AppText.s(12.5, W.w6, color: AppColors.muted))),
          ]),
        ),
      ]),
    );
  }

  void _set(CkQ q, Object? v) => setState(() => ans[q.id] = v);

  /// The client's empty photo slots (checkins_form), up to 3 a row; nothing can be added in a preview.
  List<Widget> _photoSlots(CkQ q) {
    final names = q.slots;
    final per = names.length == 1 ? 2 : (names.length == 4 ? 2 : 3);
    Widget slot(String name) => DashedBox(
          color: AppColors.tickRing,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: AppColors.caWebBg, borderRadius: BorderRadius.circular(12)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 3, children: [
              Container(
                width: 34,
                height: 34,
                margin: const EdgeInsets.only(bottom: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.line)),
                child: AppIcon(AppIcons.camera, size: 17, color: AppColors.text2),
              ),
              Text(name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w8)),
              Text('Tap to add', textAlign: TextAlign.center, style: AppText.s(10.5, W.w6, color: AppColors.muted)),
            ]),
          ),
        );
    return [
      for (var r = 0; r < names.length; r += per)
        Row(spacing: 8, children: [
          for (var i = r; i < r + per; i++)
            Expanded(child: i < names.length ? AspectRatio(aspectRatio: 4 / 3, child: slot(names[i])) : const SizedBox()),
        ]),
      Text('Only your coach sees these photos.', style: AppText.s(12.5, W.w4, color: AppColors.muted, h: 1.45)),
    ];
  }

  /// A question card, its shown follow-ups inside it under the answer (D-128); [n] = its number.
  Widget _q(CkQ q, {int n = 0, List<CkQ>? kids}) {
    final v = ans[q.id];
    final answer = <Widget>[
      if (q.type == 'scale') CkScaleAnswer(q: q, value: v, onChanged: (n) => _set(q, n), lg: true),
      if (q.isChoice || q.type == 'multiple') CkChoice(q: q, value: v, onChanged: (x) => _set(q, x)),
      if (q.type == 'date') CkDate(q: q, value: v, onPick: (d) => _set(q, d)),
      if (q.type == 'phone') CkPhone(q: q, value: v, onChanged: (x) => _set(q, x)),
      if (q.type == 'number') CkNumberAnswer(q: q, value: v, onChanged: (n) => _set(q, n), compare: compareLine(q, cks, (x) => ans[x.id])),
      if (q.type == 'short' || q.type == 'long')
        CkTextAnswer(
          q: q,
          controller: _texts[q.id] ??= TextEditingController(),
          onChanged: () => _set(q, _texts[q.id]!.text.trim().isEmpty ? null : _texts[q.id]!.text.trim()),
        ),
      if (q.type == 'measures') CkMeasuresAnswer(q: q, value: v, onChanged: (m) => _set(q, m)),
      if (q.type == 'photo') ..._photoSlots(q),
    ];
    if (kids == null) return CkFollowUp(key: ValueKey(q.id), q: q, children: answer);
    // the client's question card (checkins_form): number and text, Optional tag, help line, then the answer
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('$n. ${q.text}', style: AppText.s(17, W.w8, h: 1.3)),
            if (!q.required)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(5)),
                child: Text('Optional', style: AppText.s(10.5, W.w7, color: AppColors.text2)),
              ),
          ]),
          if (q.help.isNotEmpty) Text(q.help, style: AppText.s(12.5, W.w4, color: AppColors.muted)),
        ]),
        ...answer,
        for (final k in kids) _q(k),
      ]),
    );
  }
}

// ─────────────────────────────── Question editor

/// "New question / Placed at the end of the form" or "Edit question / Question i of N". Returns the saved
/// question, or null on Cancel.
/// Progress tags a question can carry (`Question.metric`, D-88): its answer also goes to the client's weigh-ins,
/// profile or measurements. Number questions: body numbers; 1–5 scales: how the day felt.
List<(String, String)> questionTags(String type) => switch (type) {
      'number' => const [
          // no Body fat: the app works it out from waist, neck (and hips) and height (Probid 1 Dec)
          ('weight', 'Weight (kg)'), ('height', 'Height (cm)'), ('muscle_mass', 'Muscle mass (kg)'),
          ('waist', 'Waist (cm)'), ('hips', 'Hips (cm)'), ('chest', 'Chest (cm)'), ('abdomen', 'Abdomen (cm)'), ('neck', 'Neck (cm)'),
          ('bicep_l', 'Left bicep (cm)'), ('bicep_r', 'Right bicep (cm)'), ('thigh_l', 'Left thigh (cm)'), ('thigh_r', 'Right thigh (cm)'),
          ('calf_l', 'Left calf (cm)'), ('calf_r', 'Right calf (cm)'), ('sleep_hours', 'Sleep (hours)'),
          // filled from the Steps habit and saved there too (D-128)
          ('steps', 'Steps'),
        ],
      'scale' => const [('energy', 'Energy'), ('mood', 'Mood'), ('hunger', 'Hunger'), ('soreness', 'Soreness'), ('sleep_hours', 'Sleep')],
      _ => const [],
    };

/// Body measurements a "Body measurements" question can ask (`MEASURES`), and the ones a client tracks by default.
const measureKeys = [
  ('neck', 'Neck'), ('chest', 'Chest'), ('abdomen', 'Abdomen'), ('waist', 'Waist'), ('hips', 'Hips'), ('bicep_l', 'Left bicep'),
  ('bicep_r', 'Right bicep'), ('thigh_l', 'Left thigh'), ('thigh_r', 'Right thigh'), ('calf_l', 'Left calf'), ('calf_r', 'Right calf'),
  ('body_fat', 'Body fat %'), ('muscle_mass', 'Muscle mass'),
];
const defaultMeasures = {'waist', 'hips', 'chest', 'bicep_l', 'bicep_r', 'body_fat'};

String tagLabel(String metric) => metric.isEmpty
    ? 'None'
    : metric == 'body_fat'
    ? 'Body fat (%)' // an older question may still carry it
    : [...questionTags('number'), ...questionTags('scale')].firstWhere((x) => x.$1 == metric, orElse: () => (metric, metric)).$2;

/// [used]: tags other questions of this form already carry (a tag is used once a form).
/// Units a number question can ask in (Probid 30 Nov): weight kg / lb, height and body sizes cm / in; the first is
/// the default. Onboarding fields go by their profile field.
List<String> numberUnits(FmQ q) {
  final tag = q.metric.isNotEmpty
      ? q.metric
      : switch (q.profileKey) {
          'weight_kg' || 'target_weight_kg' => 'weight',
          'height_cm' => 'height',
          final k when k.startsWith('measure_') => k.substring(8),
          _ => '',
        };
  if (tag == 'weight') return const ['kg', 'lb'];
  if (tag == 'height' || measureKeys.any((m) => m.$1 == tag && tag != 'body_fat' && tag != 'muscle_mass')) return const ['cm', 'in'];
  return const [];
}

/// Questions others can hang follow-ups on: Yes / No (on Yes or No), a rating (below a cut-off) and single /
/// multiple choice (an option picked; D-128).
const followParents = {'yes_no', 'scale', 'single', 'multiple'};

/// When a follow-up shows, in words: "is Yes", "is below 8", "has Meditation" ([cond] = its `show_if`).
String followWhen(Map cond) {
  if (cond['below'] != null) return 'is below ${cond['below']}';
  if (cond['has'] != null) return 'has ${cond['has']}';
  return 'is ${cond['is'] == 'no' ? 'No' : 'Yes'}';
}

/// When a follow-up shows, in plain words on its card (Probid 23 Dec): "Shows when question 3 is Yes",
/// "Shows when question 7 is below 8", "Shows when Meditation is picked in question 9"; [all] = the form's questions.
String followLine(FmQ q, List<FmQ> all) {
  final c = q.settings['show_if'] as Map?;
  if (c?['uid'] == null) return '';
  final i = all.indexWhere((x) => x.settings['uid'] == c!['uid'] && followParents.contains(x.type));
  if (i < 0) return '';
  if (c!['has'] != null) return 'Shows when ${c['has']} is picked in question ${i + 1}';
  return 'Shows when question ${i + 1} ${followWhen(c)}';
}

/// "Why is it below 80%?": the reason question a rating starts with, from its cut-off and top number.
String reasonText(int below, int to) => 'Why is it below ${(below * 100 / to).round()}%?';

/// Measurements a "Body measurements" question can ask: body sizes only. Body fat is worked out, never asked
/// (Probid 30 Nov), and muscle mass comes from a scale reading.
List<(String, String)> get askedMeasures => [for (final m in measureKeys) if (m.$1 != 'body_fat' && m.$1 != 'muscle_mass') m];

/// The follow-ups of a question: the ones that show only on its Yes / No, a low rating or a picked option.
List<FmQ> kidsOf(List<FmQ> all, FmQ parent) {
  final uid = parent.settings['uid'];
  if (uid == null) return const [];
  return [for (final x in all) if ((x.settings['show_if'] as Map?)?['uid'] == uid) x];
}

/// Puts every follow-up right under its question (Yes ones before No ones, a choice's in option order), keeping
/// the rest in order; a follow-up whose question is gone becomes a normal question.
List<FmQ> groupFollowUps(List<FmQ> qs) {
  final parents = {for (final q in qs) if (followParents.contains(q.type) && q.settings['uid'] != null) '${q.settings['uid']}'};
  bool isKid(FmQ q) => parents.contains('${(q.settings['show_if'] as Map?)?['uid']}');
  final out = <FmQ>[];
  for (final q in qs) {
    if (isKid(q)) continue;
    if (q.settings['show_if'] != null) q.settings.remove('show_if'); // its question was deleted
    out.add(q);
    if (followParents.contains(q.type)) {
      final kids = kidsOf(qs, q);
      int rank(FmQ k) {
        final c = k.settings['show_if'] as Map;
        if (c['has'] != null) return q.options.indexOf('${c['has']}');
        return c['is'] == 'no' ? 1 : 0;
      }

      final ks = [...kids.indexed]..sort((a, b) => rank(a.$2) != rank(b.$2) ? rank(a.$2).compareTo(rank(b.$2)) : a.$1.compareTo(b.$1));
      out.addAll(ks.map((e) => e.$2));
    }
  }
  return out;
}

/// A follow-up on Yes or No (not a rating's reason or an option's detail).
bool _isYesNoKid(FmQ k) {
  final c = k.settings['show_if'] as Map?;
  return c != null && c['below'] == null && c['has'] == null;
}

String _newUid() => 'q${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

/// The question editor (Probid 30 Nov redesign): compact settings per type in grey panels. A question holds its
/// own follow-ups, returned in [FmQ.kids]: a Yes / No "If Yes, ask" / "If No, ask", a rating "Ask why when the
/// rating is low" (below a cut-off) and a single / multiple choice a question per option (D-128). [followOf] = this
/// is one of those follow-ups, in words ("the answer is Yes"), so it holds none of its own and is never a Yes / No.
Future<FmQ?> showQuestionEditor(BuildContext context,
    {required FmQ q,
    required bool isNew,
    int index = 0,
    int total = 0,
    String profileLabel = '',
    Set<String> used = const {},
    List<(int, FmQ)> numbers = const [],
    List<FmQ> kids = const [],
    String? followOf,
    String? kind,
    Map? answered}) {
  final w = q.copy();
  final text = TextEditingController(text: w.text);
  final subs0 = ((w.settings['subs'] as Map?) ?? const {}).cast<String, dynamic>();
  final meta0 = (w.settings['opts'] as List?) ?? const [];
  final optRows = <OptDraft>[
    for (final (i, o) in w.options.indexed)
      OptDraft(o, i < meta0.length && meta0[i] is Map ? meta0[i] as Map : (subs0[o] == null ? null : {'sub': subs0[o]})),
  ];
  if (choiceTypes.contains(w.type) && optRows.isEmpty) optRows.addAll([OptDraft('', null), OptDraft('', null)]);
  final uses = {for (final e in ((answered?['options'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()};
  final nAnswers = ((answered?['n'] as num?) ?? 0).toInt();
  final locked = w.keyed || (!isNew && nAnswers > 0);
  final minPicks = TextEditingController(text: '${w.settings['min_picks'] ?? ''}');
  final maxPicks = TextEditingController(text: '${w.settings['max_picks'] ?? ''}');
  final minAge = TextEditingController(text: '${w.settings['min_age'] ?? ''}');
  final maxAge = TextEditingController(text: '${w.settings['max_age'] ?? ''}');
  final digits = TextEditingController(text: '${w.settings['digits'] ?? ''}');
  w.settings['cc'] ??= '+91';
  // photo: one name per photo (Front, Side, Back by default)
  final photoNames = [
    for (final n in (w.type == 'photo' && w.options.isNotEmpty ? w.options : const ['Front', 'Side', 'Back'])) TextEditingController(text: n),
  ];
  String n(String k) => w.settings[k] == null ? '' : '${w.settings[k]}'.replaceFirst(RegExp(r'\.0$'), '');
  final nMin = TextEditingController(text: n('min')), nMax = TextEditingController(text: n('max'));
  final nStep = TextEditingController(text: n('step')), qStep = TextEditingController(text: n('quick_step'));
  // scale: a word per point on 1–5, the two end words on longer scales
  final sLabels = [for (var i = 0; i < 5; i++) TextEditingController(text: i < w.scaleLabels.length ? w.scaleLabels[i] : '')];
  final sLow = TextEditingController(text: '${w.settings['low'] ?? ''}'), sHigh = TextEditingController(text: '${w.settings['high'] ?? ''}');
  final help = TextEditingController(text: w.help);
  final tips = TextEditingController(text: w.suggestions.join('\n'));
  // the follow-ups this Yes / No question holds, edited here and saved with it
  final yes = [for (final k in kids) if ((k.settings['show_if'] as Map?)?['is'] != 'no' && _isYesNoKid(k)) k];
  final no = [for (final k in kids) if ((k.settings['show_if'] as Map?)?['is'] == 'no' && _isYesNoKid(k)) k];
  // a rating's reason: asked while the answer is below the cut-off
  final low = [for (final k in kids) if ((k.settings['show_if'] as Map?)?['below'] != null) k];
  int? below = low.isEmpty ? null : ((low.first.settings['show_if'] as Map)['below'] as num).toInt();
  // a choice's detail questions, per option (the option's value when the editor opened)
  final optKids = <OptDraft, List<FmQ>>{
    for (final r in optRows) r: [for (final k in kids) if ((k.settings['show_if'] as Map?)?['has'] == r.orig && r.orig.isNotEmpty) k],
  };
  String? textErr, optErr, typeErr;
  void Function() saveNow = () {};
  return showAppModal<FmQ>(
    context,
    title: followOf != null ? (isNew ? 'New follow-up' : 'Edit follow-up') : (isNew ? 'New question' : 'Edit question'),
    body: followOf != null ? 'Shown only when $followOf' : (isNew ? 'Placed at the end of the form' : 'Question ${index + 1} of $total'),
    icon: AppIcons.clipboard,
    width: 680,
    actions: (ctx) {
      final cancel = AppButton('Cancel', expand: ctx.isPhone, onPressed: () => Navigator.of(ctx).pop());
      final ok = AppButton.primary(isNew ? (followOf != null ? 'Add follow-up' : 'Add question') : 'Save question', icon: AppIcons.check, expand: ctx.isPhone, onPressed: () => saveNow());
      return ctx.isPhone ? [Row(spacing: 8, children: [Expanded(child: cancel), Expanded(child: ok)])] : [cancel, ok];
    },
    content: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        void save() {
          final t = text.text.trim();
          final kept = [for (final r in optRows) if (r.title.text.trim().isNotEmpty) r];
          // a profile question keeps its option values; renames travel as `label` (Probid 1 Dec)
          final list = [for (final r in kept) w.keyed && r.orig.isNotEmpty ? r.orig : r.title.text.trim()];
          textErr = t.isEmpty ? 'Enter the question.' : null;
          optErr = w.choice && !w.keyed && list.length + (w.other ? 1 : 0) < 2
              ? 'Add at least two options.'
              : (list.map((x) => x.toLowerCase()).toSet().length != list.length ? 'Two options are the same.' : null);
          final photos = [for (final c in photoNames) c.text.trim()];
          typeErr = switch (w.type) {
            'measures' when w.options.isEmpty => 'Pick at least one measurement.',
            'photo' when photos.any((x) => x.isEmpty) => 'Give every photo a name.',
            'photo' when photos.map((x) => x.toLowerCase()).toSet().length != photos.length => 'Two photos have the same name.',
            _ => null,
          };
          if (textErr != null || optErr != null || typeErr != null) return set(() {});
          w
            ..text = t
            ..help = help.text.trim();
          if (!questionTags(w.type).any((x) => x.$1 == w.metric)) w.metric = '';
          if (w.type == 'scale' && (w.settings['to'] ?? 5) != 5) w.metric = ''; // a progress tag reads 1–5
          if (isNew && w.metric.isEmpty && w.type == 'number') {
            final l = t.toLowerCase();
            if (l.contains('weight') && !used.contains('weight')) w.metric = 'weight';
            if (l.contains('height') && !used.contains('height')) w.metric = 'height';
          }
          if (w.keyed && w.choice) w.options = list;
          if (!w.keyed) {
            w.options = w.choice ? list : (w.type == 'photo' ? photos : (w.type == 'measures' ? w.options : []));
          }
          double? num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));
          int? whole(TextEditingController c) => int.tryParse(c.text.trim());
          final units = numberUnits(w);
          final range = (w.settings['from'] ?? 1, w.settings['to'] ?? 5);
          w.scaleLabels = w.type == 'scale' && range == (1, 5) && sLabels.any((c) => c.text.trim().isNotEmpty) ? [for (final c in sLabels) c.text.trim()] : [];
          final dob = w.settings['dob'] == true && w.settings['mode'] != 'range' && (w.settings['when'] ?? 'past') == 'past';
          w.settings = {
            ...switch (w.type) {
              'number' => {
                  'input': w.settings['input'] ?? 'stepper',
                  'min': num(nMin),
                  'max': num(nMax),
                  'step': num(nStep),
                  'quick': w.settings['quick'] == true,
                  'quick_step': num(qStep),
                  if (units.length > 1 && w.settings['unit'] == units[1]) 'unit': units[1],
                  'decimals': w.metric != 'steps' && w.settings['decimals'] != false,
                  if (w.settings['input'] == 'field' && whole(digits) != null) 'digits': whole(digits),
                  if (w.settings['compare'] != null) 'compare': w.settings['compare'],
                },
              'single' || 'multiple' || 'dropdown' => {
                  'opts': [for (final r in kept) r.meta(multi: w.type == 'multiple', dropdown: w.type == 'dropdown', fixed: w.keyed)],
                  if (w.type == 'multiple' && whole(minPicks) != null) 'min_picks': whole(minPicks),
                  if (w.type == 'multiple' && whole(maxPicks) != null) 'max_picks': whole(maxPicks),
                },
              'scale' => {
                  'from': range.$1,
                  'to': range.$2,
                  if (sLow.text.trim().isNotEmpty && range != (1, 5)) 'low': sLow.text.trim(),
                  if (sHigh.text.trim().isNotEmpty && range != (1, 5)) 'high': sHigh.text.trim(),
                },
              'date' => {
                  'when': w.settings['when'] ?? 'past',
                  if (w.settings['mode'] == 'range') 'mode': 'range',
                  'dob': dob,
                  if (dob && whole(minAge) != null) 'min_age': whole(minAge),
                  if (dob && whole(maxAge) != null) 'max_age': whole(maxAge),
                },
              'phone' => {'cc': w.settings['cc'] ?? '+91'},
              'measures' => {'required': [for (final k in (w.settings['required'] as List?) ?? const []) if (w.options.contains(k)) k]},
              _ => <String, dynamic>{},
            },
            if ((followParents.contains(w.type) || w.type == 'number') && w.settings['uid'] != null) 'uid': w.settings['uid'],
            if (w.settings['show_if'] != null) 'show_if': w.settings['show_if'],
          };
          if (!w.choice && w.type != 'scale') w.other = false;
          w.suggestions = w.type == 'short' || w.type == 'long'
              ? [for (final l in tips.text.split('\n')) if (l.trim().isNotEmpty) l.trim()].take(8).toList()
              : [];
          if (w.type != 'photo') w.allowSkip = true;
          // its follow-ups as they now are, each with the answer that opens it
          final out = <(FmQ, Map<String, dynamic>)>[
            if (w.type == 'yes_no') ...[for (final k in yes) (k, {'is': 'yes'}), for (final k in no) (k, {'is': 'no'})],
            if (w.type == 'scale' && below != null) for (final k in low) (k, {'below': below}),
            if (w.type == 'single' || w.type == 'multiple')
              for (final (i, r) in kept.indexed)
                for (final k in optKids[r] ?? const <FmQ>[]) (k, {'has': list[i]}),
          ];
          if (followOf == null && out.isNotEmpty) {
            w.settings['uid'] ??= _newUid();
            final uid = w.settings['uid'];
            w.kids = [for (final (k, c) in out) k..settings['show_if'] = {'uid': uid, ...c}];
          } else {
            // a question turned into a type without follow-ups (or with none left) drops them
            w.kids = followParents.contains(w.type) || kids.isNotEmpty ? [] : null;
          }
          Navigator.of(ctx).pop(w);
        }

        saveNow = save;

        // A follow-up row: opens its own editor; [when] says when it shows ("the answer is Yes").
        List<Widget> kidRows(String when, List<FmQ> list) => [
              for (final (i, k) in list.indexed)
                _KidRow(
                  k,
                  onEdit: () async {
                    final got = await showQuestionEditor(ctx, q: k, isNew: false, followOf: when, kind: kind, index: i, total: list.length, used: used);
                    if (got != null) set(() => list[i] = got);
                  },
                  onRemove: () => set(() => list.removeAt(i)),
                ),
            ];
        Future<void> addKid(String when, List<FmQ> list, FmQ blank) async {
          final got = await showQuestionEditor(ctx, q: blank, isNew: true, followOf: when, kind: kind, used: used);
          if (got != null) set(() => list.add(got));
        }

        Widget addBtn(VoidCallback onTap, {String label = 'Add question'}) =>
            Align(alignment: Alignment.centerLeft, child: AppButton(label, icon: AppIcons.plus, size: BtnSize.sm, onPressed: onTap));

        // Follow-ups of a Yes / No: a short list per answer.
        Widget branch(String ans, List<FmQ> list) {
          final when = 'the answer is ${ans == 'yes' ? 'Yes' : 'No'}';
          return _Panel(title: ans == 'yes' ? 'If Yes, ask' : 'If No, ask', children: [
            ...kidRows(when, list),
            addBtn(() => addKid(when, list, FmQ.blank('short'))),
          ]);
        }

        // A rating's reason (D-128): cut-off + the question(s) asked below it; the reason starts required.
        int from() => (w.settings['from'] ?? 1) as int;
        int to() => (w.settings['to'] ?? 5) as int;
        void setBelow(int? n, {int? oldTo}) {
          final was = below;
          below = n;
          if (n == null || was == null) return;
          for (final k in low) {
            if (k.text == reasonText(was, oldTo ?? to())) k.text = reasonText(n, to()); // the words follow the cut-off
          }
        }

        Widget reasonPanel() {
          final when = 'the rating is below $below';
          return _Panel(children: [
            DrSwitch(
              title: 'Ask why when the rating is low',
              sub: 'A question opens right under the rating. The client fills it before sending.',
              value: below != null,
              onChanged: (v) => set(() {
                if (!v) return setBelow(null);
                below = (to() * .8).round().clamp(from() + 1, to());
                if (low.isEmpty) low.add(FmQ.blank('short')..text = reasonText(below!, to()));
              }),
            ),
            if (below != null) ...[
              Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('Ask when the answer is below', style: AppText.s(13, W.w6)),
                SizedBox(
                  width: 96,
                  child: AppSelect('$below', entries: [
                    for (var n = from() + 1; n <= to(); n++) MenuEntry('$n', selected: n == below, onTap: () => set(() => setBelow(n))),
                  ]),
                ),
              ]),
              ...kidRows(when, low),
              addBtn(() => addKid(when, low, FmQ.blank('short'))),
            ],
          ]);
        }

        // A choice's detail questions (D-128): one list per option, e.g. Meditation → How many minutes?
        String optName(OptDraft r) => r.title.text.trim();
        Widget detailPanel() {
          final named = [for (final r in optRows) if (optName(r).isNotEmpty && !r.none) r];
          final withKids = [for (final r in optRows) if ((optKids[r] ?? const []).isNotEmpty) r];
          return _Panel(title: 'Ask more when an option is picked', children: [
            for (final r in withKids)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
                Text('If ${optName(r).isEmpty ? 'this option' : optName(r)} is picked', style: AppText.s(12, W.w7, color: AppColors.muted)),
                ...kidRows('${optName(r)} is picked', optKids[r]!),
              ]),
            if (withKids.isEmpty)
              Text('E.g. Meditation → How many minutes? The question opens under the option once the client picks it.', style: AppText.descSm),
            if (named.isNotEmpty)
              Builder(
                builder: (b) => addBtn(() => showAppMenu(b, width: 240, sheetOnPhone: false, alignRight: false, [
                      MenuEntry.header('Ask when this is picked'),
                      for (final r in named)
                        MenuEntry(optName(r), onTap: () => addKid('${optName(r)} is picked', optKids.putIfAbsent(r, () => []), FmQ.blank('short')..required = false)),
                    ])),
              ),
          ]);
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          _req('Question', AppTextField(controller: text, placeholder: 'Enter the question', error: textErr, autofocus: isNew)),
          drField(
            'Answer type',
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (k, l) in qTypesFor(kind))
                if ((!locked || k == w.type) && !(followOf != null && k == 'yes_no'))
                  _TypeChip(k, l, on: w.type == k, onTap: locked ? null : () => set(() {
                        w.type = k;
                        typeErr = null;
                        if (choiceTypes.contains(k) && optRows.isEmpty) optRows.addAll([OptDraft('', null), OptDraft('', null)]);
                      })),
            ]),
          ),
          if (w.keyed)
            FmNote(AppIcons.info, 'This question fills ${profileLabel.isEmpty ? 'a field' : '"$profileLabel"'} in the client profile, so its answer type and options stay. You can change its words, description, Required, and the options\' order and looks.')
          else if (locked)
            FmNote(AppIcons.info, '$nAnswers ${nAnswers == 1 ? 'answer' : 'answers'} so far, so the answer type stays. You can still change the words, options and description.'),
          // ── choices
          if (w.choice) ...[
            OptionsEditor(rows: optRows, type: w.type, uses: uses, fixed: w.keyed, error: optErr),
            if (!w.keyed || w.type == 'multiple')
              _Panel(children: [
                if (!w.keyed)
                  DrSwitch(title: 'Add an "Other" option', sub: 'The client can pick Other and type their own answer', value: w.other, onChanged: (v) => set(() => w.other = v)),
                if (w.type == 'multiple')
                  Row(spacing: 8, children: [
                    Expanded(child: drField('Pick at least', AppTextField(controller: minPicks, placeholder: 'Any', keyboard: TextInputType.number))),
                    Expanded(child: drField('Pick up to', AppTextField(controller: maxPicks, placeholder: 'Any', keyboard: TextInputType.number))),
                  ]),
                if (w.type == 'multiple')
                  Text('Optional. Pick at least 2 = the client must tick 2 or more. Pick up to 3 = no more than 3. Empty = any number.',
                      style: AppText.descSm),
              ]),
            if (followOf == null && (w.type == 'single' || w.type == 'multiple')) detailPanel(),
          ],
          // ── number
          if (w.type == 'number')
            _Panel(children: [
              Wrap(spacing: 16, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, children: [
                // Steps: typed only, no − / + (Probid 23 Dec)
                if (w.metric != 'steps')
                  _seg('Input', [('stepper', 'Stepper − / +'), ('field', 'Type it')], w.settings['input'] == 'field' ? 'field' : 'stepper', (v) => set(() => w.settings['input'] = v)),
                // whole number or decimal, set per question (Probid 23 Dec); Steps are always whole
                if (w.metric != 'steps')
                  _seg('Numbers', const [('whole', 'Whole number'), ('decimal', 'Decimal allowed')], w.settings['decimals'] == false ? 'whole' : 'decimal',
                      (v) => set(() => w.settings['decimals'] = v == 'decimal')),
                if (numberUnits(w).length > 1)
                  _seg('Unit', [for (final u in numberUnits(w)) (u, u)], w.settings['unit'] == numberUnits(w)[1] ? numberUnits(w)[1] : numberUnits(w)[0],
                      (v) => set(() => v == numberUnits(w)[0] ? w.settings.remove('unit') : w.settings['unit'] = v)),
              ]),
              Row(spacing: 8, children: [
                Expanded(child: drField('Min', AppTextField(controller: nMin, placeholder: 'None', keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true)))),
                Expanded(child: drField('Max', AppTextField(controller: nMax, placeholder: 'None', keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true)))),
                Expanded(child: drField('Step', AppTextField(controller: nStep, placeholder: w.settings['decimals'] == false || w.metric == 'steps' ? '1' : '0.1', keyboard: const TextInputType.numberWithOptions(decimal: true)))),
                if (w.settings['input'] == 'field') Expanded(child: drField('Max digits', AppTextField(controller: digits, placeholder: 'Any', keyboard: TextInputType.number))),
              ]),
              DrSwitch(title: 'Quick pick', sub: 'Chips around the client\'s last answer, e.g. 72.0 · 72.2 · 72.4', value: w.settings['quick'] == true, onChanged: (v) => set(() => w.settings['quick'] = v)),
              if (w.settings['quick'] == true)
                drField('Quick pick step', AppTextField(controller: qStep, placeholder: 'Same as Step', keyboard: const TextInputType.numberWithOptions(decimal: true))),
            ]),
          if (w.type == 'number' && numbers.isNotEmpty)
            _Panel(title: 'Compare with another number', children: [
              AppSelect(
                () {
                  final uid = (w.settings['compare'] as Map?)?['uid'];
                  final p = numbers.where((x) => uid != null && x.$2.settings['uid'] == uid);
                  return p.isEmpty ? 'None' : 'Question ${p.first.$1 + 1} · ${p.first.$2.text}';
                }(),
                entries: [
                  MenuEntry('None', selected: w.settings['compare'] == null, onTap: () => set(() => w.settings.remove('compare'))),
                  for (final (i, p) in numbers)
                    MenuEntry('Question ${i + 1}',
                        sub: p.text,
                        selected: p.settings['uid'] != null && (w.settings['compare'] as Map?)?['uid'] == p.settings['uid'],
                        onTap: () => set(() {
                          p.settings['uid'] ??= _newUid();
                          w.settings['compare'] = {'uid': p.settings['uid'], 'rule': (w.settings['compare'] as Map?)?['rule'] ?? 'any'};
                        })),
                ],
              ),
              if (w.settings['compare'] != null)
                _seg(null, const [('any', 'Any value'), ('less', 'Must be less'), ('more', 'Must be more')], '${(w.settings['compare'] as Map)['rule'] ?? 'any'}',
                    (v) => set(() => w.settings['compare'] = {...(w.settings['compare'] as Map), 'rule': v})),
              Text('The client sees the difference under the answer, e.g. Goal weight vs Weight: "5 kg to lose".', style: AppText.descSm),
            ]),
          // ── scale
          if (w.type == 'scale') ...[
            _Panel(children: [
              _seg('Scale', const [('1-5', '1 – 5'), ('1-10', '1 – 10'), ('0-10', '0 – 10')], '${w.settings['from'] ?? 1}-${w.settings['to'] ?? 5}', (v) => set(() {
                    final p = v.split('-');
                    final oldTo = to();
                    w.settings['from'] = int.parse(p[0]);
                    w.settings['to'] = int.parse(p[1]);
                    if (below != null) setBelow((below! * to() / oldTo).round().clamp(from() + 1, to()), oldTo: oldTo);
                  })),
              if ((w.settings['to'] ?? 5) == 5)
                drField(
                  'A word under each number (optional)',
                  Row(spacing: 6, children: [
                    for (final (i, c) in sLabels.indexed) Expanded(child: AppTextField(controller: c, placeholder: const ['Very low', 'Low', 'Okay', 'Good', 'Great'][i])),
                  ]),
                )
              else
                Row(spacing: 8, children: [
                  Expanded(child: drField('Word at ${w.settings['from'] ?? 1}', AppTextField(controller: sLow, placeholder: 'e.g. Not at all'))),
                  Expanded(child: drField('Word at ${w.settings['to']}', AppTextField(controller: sHigh, placeholder: 'e.g. Very much'))),
                ]),
              DrSwitch(title: 'Add an "Other" option', sub: 'None of the numbers fits: the client writes their own answer', value: w.other, onChanged: (v) => set(() => w.other = v)),
            ]),
            if (followOf == null) reasonPanel(),
          ],
          if (questionTags(w.type).isNotEmpty && !(w.type == 'scale' && (w.settings['to'] ?? 5) != 5))
            drField(
              'Progress tag (optional)',
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
                AppSelect(tagLabel(w.metric), entries: [
                  for (final (k, l) in [('', 'None'), ...questionTags(w.type)])
                    if (k.isEmpty || !used.contains(k))
                      MenuEntry(l, selected: w.metric == k, onTap: () => set(() {
                            w.metric = k;
                            if (k == 'steps') w.settings..['input'] = 'field'..['decimals'] = false; // steps are typed, whole
                          })),
                ]),
                Text(w.type == 'scale' ? 'Leave None for your own scale. A tag saves the answer as Energy, Mood… for Progress and Home.' : (w.metric == 'steps' ? 'Whole steps, filled from the client\'s Steps habit and saved there too. Weekly: the week\'s steps a day.' : 'The answer is saved there too: Weight → weigh-ins, Height → profile, body sizes → measurements.'),
                    style: AppText.s(12, W.w5, color: AppColors.muted)),
              ]),
            ),
          // ── yes / no: its follow-ups live inside it
          if (w.type == 'yes_no' && followOf == null) ...[
            branch('yes', yes),
            branch('no', no),
          ],
          // ── photo
          if (w.type == 'photo')
            _Panel(title: 'Photos it asks', children: [
              Row(spacing: 10, children: [
                Expanded(child: Text('How many photos', style: AppText.s(13, W.w6))),
                _Stepper(
                  photoNames.length,
                  min: 1,
                  max: 6,
                  onChanged: (v) => set(() {
                    while (photoNames.length < v) {
                      photoNames.add(TextEditingController(text: 'Photo ${photoNames.length + 1}'));
                    }
                    while (photoNames.length > v) {
                      photoNames.removeLast();
                    }
                  }),
                ),
              ]),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (i, c) in photoNames.indexed)
                  SizedBox(width: 190, child: AppTextField(controller: c, placeholder: 'Photo ${i + 1} name')),
              ]),
              Text('The client sees one box per photo with this name.', style: AppText.descSm),
              DrSwitch(title: 'Show "No photos this week"', sub: 'The client can tick it and send without photos', value: w.allowSkip, onChanged: (v) => set(() => w.allowSkip = v)),
            ]),
          // ── body measurements
          if (w.type == 'measures')
            _Panel(title: 'Measurements it asks', children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final (k, l) in askedMeasures)
                  _Pick(l, on: w.options.contains(k), onTap: () => set(() {
                        w.options.contains(k) ? w.options.remove(k) : w.options.add(k);
                        typeErr = null;
                      })),
              ]),
              if (w.options.isNotEmpty) ...[
                Text('Must fill', style: AppText.s(12, W.w7, color: AppColors.muted)),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (k, l) in askedMeasures)
                    if (w.options.contains(k))
                      _Pick(l, on: ((w.settings['required'] as List?) ?? const []).contains(k), onTap: () => set(() {
                            final r = [...((w.settings['required'] as List?) ?? const [])];
                            r.contains(k) ? r.remove(k) : r.add(k);
                            w.settings['required'] = r;
                          })),
                ]),
              ],
              Text('Only the picked ones go to the client. They pick cm or inch while filling it; Progress keeps cm.', style: AppText.descSm),
            ]),
          // ── date
          if (w.type == 'date')
            _Panel(children: [
              Wrap(spacing: 16, runSpacing: 12, children: [
                _seg('Answer', const [('single', 'One date'), ('range', 'From – to')], w.settings['mode'] == 'range' ? 'range' : 'single', (v) => set(() => v == 'range' ? w.settings['mode'] = 'range' : w.settings.remove('mode'))),
                _seg('Dates allowed', const [('past', 'Past'), ('future', 'Today on'), ('any', 'Any')], '${w.settings['when'] ?? 'past'}', (v) => set(() => w.settings['when'] = v)),
              ]),
              if (w.settings['mode'] != 'range' && (w.settings['when'] ?? 'past') == 'past') ...[
                DrSwitch(
                  title: 'This is a date of birth',
                  sub: 'Opens on typing the date, and can check the age',
                  value: w.settings['dob'] == true || minAge.text.isNotEmpty || maxAge.text.isNotEmpty,
                  onChanged: (v) => set(() {
                    w.settings['dob'] = v;
                    if (!v) {
                      minAge.clear();
                      maxAge.clear();
                    }
                  }),
                ),
                if (w.settings['dob'] == true || minAge.text.isNotEmpty || maxAge.text.isNotEmpty)
                  Row(spacing: 8, children: [
                    Expanded(child: drField('Youngest age', AppTextField(controller: minAge, placeholder: 'e.g. 14', keyboard: TextInputType.number))),
                    Expanded(child: drField('Oldest age', AppTextField(controller: maxAge, placeholder: 'e.g. 90', keyboard: TextInputType.number))),
                  ]),
              ],
            ]),
          // ── phone
          if (w.type == 'phone')
            _Panel(children: [
              drField(
                'Country code it starts on',
                Builder(
                  builder: (b) => Hover(
                    onTap: () async {
                      final got = await showCountryPicker(b, current: '${w.settings['cc']}');
                      if (got != null) set(() => w.settings['cc'] = got);
                    },
                    builder: (_, h, _) => Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: AppColors.white, borderRadius: AppRadius.all(8), border: Border.all(color: h ? AppColors.lineHover : AppColors.line2)),
                      child: Row(spacing: 8, children: [
                        Text(countryOf('${w.settings['cc']}').$3, style: const TextStyle(fontSize: 16)),
                        Expanded(child: Text('${w.settings['cc']}  ${countryOf('${w.settings['cc']}').$2}', style: AppText.s(14, W.w6))),
                        AppIcon(AppIcons.chevronDown, size: 16, color: AppColors.muted),
                      ]),
                    ),
                  ),
                ),
              ),
              Text('The client can change it to any country while filling it.', style: AppText.descSm),
              Text('Each country takes its own length (India 10 digits, UAE 9…); the client can change the country.', style: AppText.descSm),
            ]),
          if (w.type == 'short' || w.type == 'long')
            drField(
              'Suggestions (optional)',
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
                AppTextField(controller: tips, maxLines: 6, minLines: 2, placeholder: 'One per line, e.g. Nothing this week'),
                Text('Shown under the answer box as "Tap to add" chips. Up to 8.', style: AppText.s(12, W.w5, color: AppColors.muted)),
              ]),
            ),
          if (typeErr != null) Text(typeErr!, style: AppText.s(12, W.w6, color: AppColors.badText)),
          drField('Description / subtitle (optional)', AppTextField(controller: help, placeholder: 'Shown to the client under the question, e.g. Empty stomach, same scale')),
          DrSwitch(title: 'Required', sub: followOf != null ? 'Counts only when it shows' : 'The client must answer it', value: w.required, onChanged: (v) => set(() => w.required = v)),
        ]);
      },
    ),
  );
}

Widget _req(String label, Widget child) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      Text.rich(TextSpan(text: label, style: AppText.label, children: [TextSpan(text: '*', style: AppText.label.copyWith(color: AppColors.badText))])),
      child,
    ]);

/// A labelled segmented control (Stepper / Type it, kg / lb, 1–5 / 1–10…): compact, never full width.
Widget _seg(String? label, List<(String, String)> items, String value, ValueChanged<String> onChanged) {
  final tabs = SegmentedTabs<String>(items: [for (final (k, l) in items) TabItem(k, l)], value: value, onChanged: onChanged);
  if (label == null) return Align(alignment: Alignment.centerLeft, child: tabs);
  return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 6, children: [Text(label, style: AppText.label), tabs]);
}

/// A grey settings panel of the question editor, with an optional title.
class _Panel extends StatelessWidget {
  const _Panel({this.title, required this.children});
  final String? title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(color: AppColors.tableHead, borderRadius: AppRadius.all(10), border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          if (title != null) Text(title!, style: AppText.s(13, W.w8)),
          ...children,
        ]),
      );
}

/// A follow-up in the Yes / No editor: type icon, the question, Required, edit and remove.
class _KidRow extends StatelessWidget {
  const _KidRow(this.q, {required this.onEdit, required this.onRemove});
  final FmQ q;
  final VoidCallback onEdit, onRemove;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: onEdit,
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
          decoration: BoxDecoration(color: AppColors.white, borderRadius: AppRadius.all(8), border: Border.all(color: h ? AppColors.line2 : AppColors.line)),
          child: Row(spacing: 8, children: [
            QTypeIcon(q.type),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                fmCut(q.text, AppText.s(13, W.w7)),
                Text('${qTypeLabel(q.type)}${q.required ? ' · Required' : ''}', style: AppText.s(11.5, W.w6, color: AppColors.muted)),
              ]),
            ),
            AppIconButton(AppIcons.edit, tooltip: 'Edit', small: true, ghost: true, onPressed: onEdit),
            AppIconButton(AppIcons.trash, tooltip: 'Remove', small: true, ghost: true, onPressed: onRemove),
          ]),
        ),
      );
}

/// − n + for a small count (photos a question asks).
class _Stepper extends StatelessWidget {
  const _Stepper(this.value, {required this.min, required this.max, required this.onChanged});
  final int value, min, max;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
        AppIconButton(AppIcons.minus, tooltip: 'Fewer', small: true, onPressed: value > min ? () => onChanged(value - 1) : null),
        SizedBox(width: 28, child: Text('$value', textAlign: TextAlign.center, style: AppText.s(15, W.w8))),
        AppIconButton(AppIcons.plus, tooltip: 'More', small: true, onPressed: value < max ? () => onChanged(value + 1) : null),
      ]);
}

/// A small pick chip in the question editor (blue when on); as wide as its word.
class _Pick extends StatelessWidget {
  const _Pick(this.label, {required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: Hover(
          onTap: onTap,
          builder: (_, h, _) => Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: on ? AppColors.accentSoft : AppColors.white,
              borderRadius: AppRadius.all(8),
              border: Border.all(color: on ? AppColors.accent : (h ? AppColors.hbIcoHover : AppColors.line2)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
              if (on) AppIcon(AppIcons.check, size: 12, color: AppColors.accentText),
              Text(label, style: AppText.s(12.5, W.w6, color: on ? AppColors.accentText : AppColors.text2)),
            ]),
          ),
        ),
      );
}

/// `.fm-tp`: one answer type chip (blue when picked).
class _TypeChip extends StatelessWidget {
  const _TypeChip(this.type, this.label, {required this.on, this.onTap});
  final String type, label;
  final bool on;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          height: 32,
          padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
          decoration: BoxDecoration(
            color: on ? AppColors.accentSoft : null,
            borderRadius: AppRadius.all(8),
            border: Border.all(color: on ? AppColors.accent : (h && onTap != null ? AppColors.hbIcoHover : AppColors.line2)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
            SizedBox(width: 22, child: Center(child: AppIcon(qTypeIcon(type), size: 14, color: on ? AppColors.accentText : AppColors.text2))),
            Text(label, style: AppText.s(12.5, W.w6, color: on ? AppColors.accentText : AppColors.text2)),
          ]),
        ),
      );
}

/// The status badge (`.badge.plain`).
Widget formBadge(Map f) {
  final (l, t) = formStatus(f);
  return AppBadge(l, tone: t, plain: true);
}

/// Shorthand for the tooltip-wrapped text of a cut line.
Widget fmCut(String s, TextStyle style) => CutText(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
