import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/services.dart';
import '../../../app/shell/page.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/card.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/select.dart';
import '../../../core/widgets/tooltip.dart';
import '../../trainer/client_profile/cp_content_drawers.dart' show drField;
import '../../trainer/me/me_docs.dart' show DashedBox;
import 'forms_common.dart';

/// Admin → Forms & check-ins → a form (boards `FormBuilder` + `FormBuilderMobile`, D-50).
///
/// Left: Add question (9 answer types; on narrow pages the dashed Add question opens them as a sheet). Middle: the
/// questions, dragged or moved to reorder; a card opens the question editor, ⋯: Edit question, Duplicate, Move
/// up, Move down, Delete question. Right: Form details (name, type, how it is sent) and Answers so far.
/// Every change saves at once. On a published form it is kept as a draft and clients get the old version until
/// Publish; ⋯ Move back to draft starts such a draft by hand.
class FormBuilderScreen extends StatefulWidget {
  const FormBuilderScreen({super.key, required this.id});
  final String id;
  @override
  State<FormBuilderScreen> createState() => _FormBuilderScreenState();
}

class _FormBuilderScreenState extends State<FormBuilderScreen> {
  Map f = {};
  List<FmQ> qs = [];
  bool loading = true, saving = false, _again = false;
  ApiError? error, saveError;
  final name = TextEditingController();
  final _nameFocus = FocusNode();
  final desc = TextEditingController();
  final _descFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus) _rename();
    });
    _descFocus.addListener(() {
      if (!_descFocus.hasFocus) _saveDesc();
    });
    load();
  }

  @override
  void dispose() {
    name.dispose();
    _nameFocus.dispose();
    desc.dispose();
    _descFocus.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final d = await Services.api.get<Map>('forms/${widget.id}/');
      if (!mounted) return;
      setState(() {
        f = d;
        qs = groupFollowUps([for (final q in (d['questions'] as List? ?? const [])) FmQ(q as Map)]);
        name.text = '${d['name']}';
        desc.text = '${d['description'] ?? ''}';
        error = null;
        loading = false;
      });
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          error = e;
          loading = false;
        });
      }
    }
  }

  bool get _pub => f['status'] == 'published';
  bool get _draft => f['status'] == 'draft' || f['has_draft'] == true;
  List<String> get _autos => [for (final a in (f['sent_by'] as List?) ?? const []) '$a'];
  String get _builtIn => '${f['built_in'] ?? ''}';

  // ─────────────────────────────── Saving

  /// Saves the whole list (one save at a time; a change made meanwhile saves right after).
  Future<void> _save() async {
    if (saving) {
      _again = true;
      return;
    }
    setState(() => saving = true);
    try {
      final r = await Services.api.put<Map>('forms/${widget.id}/questions/', {'questions': [for (final q in qs) q.toJson()]});
      if (!mounted) return;
      final got = (r['questions'] as List?) ?? const [];
      setState(() {
        // new questions get their ids (a draft form); the cards keep their keys
        if (got.length == qs.length && !_again) {
          for (final (i, q) in qs.indexed) {
            q.id = ((got[i] as Map)['id'] as num?)?.toInt();
          }
        }
        f = {...f, 'has_draft': r['has_draft'], 'updated_at': r['updated_at'], 'question_count': r['question_count']};
        saveError = null;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => saveError = e);
    } finally {
      if (mounted) setState(() => saving = false);
      if (_again) {
        _again = false;
        _save();
      }
    }
  }

  /// Changes the list, saves it, shows the toast.
  void _change(VoidCallback edit, {String? toast, String? sub, VoidCallback? undo}) {
    setState(() {
      edit();
      qs = groupFollowUps(qs); // follow-ups stay right under their question
    });
    _save();
    if (toast != null) showToast(context, toast, sub: sub, action: undo == null ? null : 'Undo', onAction: undo);
  }

  Future<void> _patch(Map body) async {
    try {
      final r = await Services.api.patch<Map>('forms/${widget.id}/', body);
      if (mounted) setState(() => f = {...f, ...r, 'questions': f['questions'], 'stats': f['stats'], 'answered': f['answered'], 'built_in': f['built_in'], 'sent_by': f['sent_by']});
    } on ApiError catch (e) {
      if (mounted) {
        showToast(context, 'Could not save', sub: e.fields['name']?.first ?? e.message, kind: ToastKind.err);
        name.text = '${f['name']}';
      }
    }
  }

  /// The form's description: the client sees it on the Daily / Weekly check-in card and on top of the form.
  void _saveDesc() {
    final t = desc.text.trim();
    if (t == '${f['description'] ?? ''}') return;
    _patch({'description': t});
  }

  void _rename() {
    final n = name.text.trim();
    if (n == '${f['name']}') return;
    if (n.length < 2) {
      name.text = '${f['name']}';
      return showToast(context, 'Enter a form name', kind: ToastKind.err);
    }
    _patch({'name': n});
  }

  // ─────────────────────────────── Page

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return StaffPage(children: [
        _crumb(''),
        Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5))),
      ]);
    }
    if (error != null) {
      final gone = error!.status == 404;
      return StaffPage(children: [
        _crumb(''),
        AppCard(
          child: EmptyState(gone ? 'This form is gone' : 'Could not open this form',
              icon: AppIcons.clipboard,
              sub: gone ? 'It may have been deleted.' : error!.message,
              action: AppButton(gone ? 'Back to forms' : 'Try again', onPressed: gone ? () => context.go('/forms') : load)),
        ),
      ]);
    }
    final phone = context.isPhone;
    // Wide screens (Probid, tracker M76): the header and the side columns stay put, only the questions scroll.
    return LayoutBuilder(builder: (context, outer) {
      final avail = (outer.maxWidth.clamp(0.0, Breakpoints.contentMax + 64) - 64).toDouble();
      if (!phone && avail >= 760 && outer.maxHeight.isFinite && outer.maxHeight >= 520) return _fixedLayout(avail >= 1080);
      return _scrollLayout(phone);
    });
  }

  Widget _fixedLayout(bool three) {
    Widget col(Widget child, {double bottom = 48}) => SingleChildScrollView(padding: EdgeInsets.only(bottom: bottom), child: child);
    final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [_details(), _answers()]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Breakpoints.contentMax),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [_crumb('${f['name']}'), _head(false)]),
            if (saveError != null) _saveFailed(),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
                if (three) SizedBox(width: 220, child: col(_palette(), bottom: 24)),
                Expanded(child: col(_questions(palette: three))),
                SizedBox(width: three ? 320 : 300, child: col(side, bottom: 24)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _scrollLayout(bool phone) {
    return StaffPage(
      onRefresh: load,
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 12 : 14, children: [_crumb('${f['name']}'), _head(phone)]),
        if (saveError != null) _saveFailed(),
        LayoutBuilder(builder: (context, c) {
          final three = c.maxWidth >= 1080, two = c.maxWidth >= 760;
          final list = _questions(palette: three);
          final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [_details(), _answers()]);
          if (three) {
            return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
              SizedBox(width: 220, child: _palette()),
              Expanded(child: list),
              SizedBox(width: 320, child: side),
            ]);
          }
          if (two) {
            return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [Expanded(child: list), SizedBox(width: 300, child: side)]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [list, side]);
        }),
      ],
    );
  }

  Widget _crumb(String cur) => Row(spacing: 6, children: [
        Hover(
          onTap: () => context.go('/forms'),
          builder: (_, h, _) => Text('Forms & check-ins', style: AppText.s(13, W.w5, color: h ? AppColors.text : AppColors.muted)),
        ),
        AppIcon(AppIcons.chevronRight, size: 13, color: AppColors.chevron),
        Flexible(child: fmCut(cur, AppText.s(13, W.w6))),
      ]);

  Widget _head(bool phone) {
    final w = MediaQuery.sizeOf(context).width;
    final size = phone ? 17.0 : (w * 0.02).clamp(20.0, 28.0);
    final how = _autos.isNotEmpty ? 'Sent by automation' : (_builtIn.isNotEmpty ? 'Sent by the app' : 'Sent by hand');
    final narrow = phone || compactTop(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
          Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${f['name']}', style: AppText.h1.copyWith(fontSize: size)),
            formBadge(f),
          ]),
          CutText('${kindLabel('${f['type']}')} · ${questionsLabel(_tops.length)} · $how',
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.sub.copyWith(fontSize: phone ? 12 : 13)),
        ]),
      ),
      Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
        Builder(builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'More', onPressed: () => _formMenu(b))),
        AppButton('Preview', icon: AppIcons.eye, iconOnly: narrow, tooltip: 'Preview', onPressed: _preview),
        if (_draft && f['status'] != 'archived') AppButton.primary('Publish', icon: AppIcons.send, iconOnly: phone, tooltip: 'Publish', onPressed: _publish),
      ]),
    ]);
  }

  Widget _saveFailed() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: AppColors.badBg, borderRadius: AppRadius.all(8)),
        child: Row(spacing: 8, children: [
          AppIcon(AppIcons.alert, size: 16, color: AppColors.badText),
          Expanded(child: Text('Your last change was not saved. ${saveError!.message}', style: AppText.s(12.5, W.w6, color: AppColors.badText))),
          AppButton('Try again', size: BtnSize.sm, onPressed: _save),
        ]),
      );

  // ─────────────────────────────── Add question

  /// `.fm-pal`: the 9 answer types; one opens the editor for a new question of that type.
  Widget _palette() => AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
          Padding(padding: const EdgeInsets.fromLTRB(6, 2, 6, 6), child: Text('ADD QUESTION', style: AppText.s(11.5, W.w7, color: AppColors.muted, ls: .6))),
          for (final (k, l) in qTypesFor('${f['type']}'))
            Hover(
              onTap: () => _add(k),
              builder: (_, h, _) => Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: h ? AppColors.hover : null, borderRadius: AppRadius.all(8)),
                child: Row(spacing: 10, children: [
                  QTypeIcon(k),
                  Expanded(child: fmCut(l, AppText.s(13, W.w6))),
                  Opacity(opacity: h ? 1 : 0, child: AppIcon(AppIcons.plus, size: 15, color: AppColors.muted)),
                ]),
              ),
            ),
        ]),
      );

  /// The dashed Add question: next to the palette it starts a Short answer; without it, pick the type first.
  Future<void> _addAny({required bool palette}) async {
    if (palette) return _add('short');
    String? type;
    await showActionSheet(context, title: 'Add question', [for (final (k, l) in qTypesFor('${f['type']}')) MenuEntry(l, lead: QTypeIcon(k), onTap: () => type = k)]);
    if (type != null && mounted) _add(type!);
  }

  Future<void> _add(String type) async {
    final q = await showQuestionEditor(context,
        q: FmQ.blank(type),
        isNew: true,
        kind: '${f['type']}',
        used: {for (final x in qs) x.metric},
        numbers: [for (final (k, x) in qs.indexed) if (x.type == 'number') (k, x)]);
    if (q == null || !mounted) return;
    _change(() => qs.addAll([q, ...?q.kids]), toast: 'Question added', sub: 'Placed at the end of the form');
  }

  // ─────────────────────────────── Questions

  Widget _questions({required bool palette}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (qs.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: AppCard(child: EmptyState('No questions yet', icon: AppIcons.clipboard, sub: 'Pick an answer type to write the first question.')),
          ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          // one card per question; its follow-ups move with it, inside its card (D-128)
          itemCount: _tops.length,
          proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
          onReorderItem: (a, b) => _change(() => _moveTop(a, b)),
          itemBuilder: (_, i) {
            final q = _tops[i];
            return Padding(key: q.key, padding: const EdgeInsets.only(bottom: 10), child: _card(qs.indexOf(q), drag: i));
          },
        ),
        _addButton(palette),
      ]);

  /// `.mb-addm`: dashed full-width button.
  Widget _addButton(bool palette) => Builder(
        builder: (b) => Hover(
          onTap: () => _addAny(palette: palette),
          builder: (_, h, _) => CustomPaint(
            painter: DashedBox(color: h ? AppColors.accent : AppColors.line2, radius: AppRadius.card),
            child: Container(
              height: 46,
              decoration: BoxDecoration(color: h ? AppColors.hover : null, borderRadius: AppRadius.all(AppRadius.card)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [
                AppIcon(AppIcons.plus, size: 16, color: h ? AppColors.accentText : AppColors.text2),
                Text('Add question', style: AppText.s(13.5, W.w7, color: h ? AppColors.accentText : AppColors.text2)),
              ]),
            ),
          ),
        ),
      );

  /// The questions without their follow-ups: one numbered card each (a follow-up is not a question of its own; it
  /// sits in its question's card, D-128 / Probid 23 Dec).
  List<FmQ> get _tops => [for (final q in qs) if (_followOf(q) == null) q];

  /// The question's number on the list (follow-ups have none).
  int _no(FmQ q) => _tops.indexOf(q) + 1;

  /// Questions whose follow-ups are open (by `uid`, which stays when a question is edited).
  final _openKids = <String>{};

  /// Moves question [a] to [b] among the questions; follow-ups go with their question.
  void _moveTop(int a, int b) {
    final t = _tops;
    t.insert(b, t.removeAt(a));
    qs = [for (final x in t) ...[x, ...kidsOf(qs, x)]];
  }

  /// `.fm-q`: drag handle, number, question, type · options · help, Required / Optional, ⋯; a question with
  /// follow-ups gets a "2 follow-ups" row that opens them in the card, like an accordion.
  Widget _card(int i, {required int drag}) {
    final q = qs[i];
    final phone = context.isPhone;
    final meta = [qTypeLabel(q.type), if (q.settings['unit'] != null) 'In ${q.settings['unit']}', if (q.metric.isNotEmpty) 'Tag: ${tagLabel(q.metric)}', if (q.optionsLine.isNotEmpty) q.optionsLine, if (q.help.isNotEmpty) q.help].join(' · ');
    final kids = followParents.contains(q.type) ? kidsOf(qs, q) : const <FmQ>[];
    final uid = '${q.settings['uid']}';
    final open = kids.isNotEmpty && _openKids.contains(uid);
    final inset = phone ? 58.0 : 62.0; // lines up with the question text
    return Hover(
      onTap: () => _edit(i),
      builder: (_, h, _) => Container(
        padding: phone ? const EdgeInsets.fromLTRB(4, 10, 6, 10) : const EdgeInsets.fromLTRB(6, 9, 8, 9),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: AppRadius.all(AppRadius.card),
          border: Border.all(color: h ? AppColors.line2 : AppColors.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(spacing: phone ? 8 : 10, children: [
            ReorderableDragStartListener(
              index: drag,
              child: AppTooltip(
                message: 'Drag to reorder',
                child: MouseRegion(cursor: SystemMouseCursors.grab, child: Padding(padding: EdgeInsets.all(2), child: AppIcon(AppIcons.dragDots, size: 16, color: AppColors.fmDrag))),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: AppRadius.all(6)),
              child: Text('${_no(q)}', style: AppText.s(11.5, W.w8, color: AppColors.infoText)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                fmCut(q.text, AppText.s(13.5, W.w7, h: 1.35)),
                Row(spacing: 4, children: [
                  QTypeIcon(q.type, small: true),
                  Expanded(child: fmCut(meta, AppText.s(12, W.w6, color: AppColors.muted))),
                ]),
              ]),
            ),
            Text(q.required ? 'Required' : 'Optional', style: AppText.s(11.5, W.w7, color: q.required ? AppColors.badText : AppColors.muted)),
            Builder(builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Question options', small: true, ghost: true, onPressed: () => _qMenu(b, i))),
          ]),
          if (kids.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(left: inset - 2, top: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Hover(
                  onTap: () => setState(() => open ? _openKids.remove(uid) : _openKids.add(uid)),
                  builder: (_, hh, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
                    child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                      Text('${kids.length} follow-up${kids.length == 1 ? '' : 's'}',
                          style: AppText.s(12.5, W.w7, color: hh ? AppColors.accent : AppColors.accentText)),
                      AppIcon(open ? AppIcons.chevronUpAlt : AppIcons.chevronDown, size: 14, color: AppColors.accentText),
                    ]),
                  ),
                ),
              ),
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? Container(
                    margin: EdgeInsets.only(left: inset - 8, top: 4),
                    padding: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final k in kids) _kidRow(k)]),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ]),
      ),
    );
  }

  /// A follow-up inside its question's card: type icon, the question, when it shows, Required / Optional, ⋯.
  Widget _kidRow(FmQ k) => Hover(
        onTap: () => _edit(qs.indexOf(k)),
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.fromLTRB(8, 7, 0, 7),
          decoration: BoxDecoration(color: h ? AppColors.hover : null, borderRadius: AppRadius.all(8)),
          child: Row(spacing: 8, children: [
            QTypeIcon(k.type, small: true),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                fmCut(k.text, AppText.s(13, W.w7, h: 1.35)),
                Text('Shows when ${_followOf(k)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w6, color: AppColors.accentText, h: 1.35)),
              ]),
            ),
            Text(k.required ? 'Required' : 'Optional', style: AppText.s(11, W.w7, color: k.required ? AppColors.badText : AppColors.muted)),
            Builder(
              builder: (b) => AppIconButton(AppIcons.dots, tooltip: 'Follow-up options', small: true, ghost: true, onPressed: () => showAppMenu(b, width: 200, [
                    MenuEntry('Edit follow-up', icon: AppIcons.edit, onTap: () => _edit(qs.indexOf(k))),
                    MenuEntry('Delete follow-up', icon: AppIcons.trash, danger: true, onTap: () {
                      final before = [...qs];
                      _change(() => qs.remove(k), toast: 'Follow-up deleted', sub: k.text, undo: () => _change(() => qs = before));
                    }),
                  ])),
            ),
          ]),
        ),
      );

  void _qMenu(BuildContext anchor, int i) {
    final q = qs[i], t = _tops, k = t.indexOf(q), n = k + 1;
    showAppMenu(anchor, width: 220, [
        MenuEntry.header('Question $n'),
        MenuEntry('Edit question', icon: AppIcons.edit, onTap: () => _edit(i)),
        MenuEntry('Duplicate', icon: AppIcons.copy, onTap: () async {
          if (!await confirmDuplicate(context, 'question $n', body: 'A copy is added under it. You can still undo before saving.') || !mounted) return;
          // under the question and its follow-ups; the copy holds none
          _change(() => qs.insert(qs.indexOf(q) + 1 + kidsOf(qs, q).length, q.copy(asNew: true)), toast: 'Question duplicated');
        }),
        if (k > 0) MenuEntry('Move up', icon: AppIcons.chevronUpAlt, onTap: () => _change(() => _moveTop(k, k - 1))),
        if (k < t.length - 1) MenuEntry('Move down', icon: AppIcons.chevronDown, onTap: () => _change(() => _moveTop(k, k + 1))),
        const MenuEntry.separator(),
        MenuEntry('Delete question', icon: AppIcons.trash, danger: true, onTap: () => _remove(i)),
      ]);
  }

  Future<void> _edit(int i) async {
    final q = await showQuestionEditor(context,
        q: qs[i],
        isNew: false,
        kind: '${f['type']}',
        index: _followOf(qs[i]) == null ? _no(qs[i]) - 1 : i,
        total: _tops.length,
        used: {for (final (k, x) in qs.indexed) if (k != i) x.metric},
        numbers: [for (final (k, x) in qs.indexed) if (k != i && x.type == 'number') (k, x)],
        kids: followParents.contains(qs[i].type) ? kidsOf(qs, qs[i]) : const [],
        followOf: _followOf(qs[i]),
        answered: qs[i].id == null ? null : (f['answered'] as Map?)?['${qs[i].id}'] as Map?);
    if (q == null || !mounted) return;
    final old = qs[i];
    if ((q.kids ?? const []).isNotEmpty) _openKids.add('${q.settings['uid']}'); // show what was just set
    _change(() {
      final kids = q.kids;
      if (kids != null) {
        final gone = kidsOf(qs, old).toSet();
        qs.removeWhere(gone.contains); // replaced by the editor's list
      }
      qs[qs.indexOf(old)] = q;
      if (kids != null) qs.insertAll(qs.indexOf(q) + 1, kids);
    }, toast: 'Question saved');
  }

  /// When a follow-up of this form shows, in words ("the answer is Yes", "the rating is below 8", "Meditation is
  /// picked"); null for a question that follows none.
  String? _followOf(FmQ q) {
    final c = q.settings['show_if'] as Map?;
    if (c == null || !qs.any((x) => followParents.contains(x.type) && x.settings['uid'] == c['uid'])) return null;
    if (c['below'] != null) return 'the rating is below ${c['below']}';
    if (c['has'] != null) return '${c['has']} is picked';
    return 'the answer is ${c['is'] == 'no' ? 'No' : 'Yes'}';
  }

  /// Deleting a question deletes its follow-ups too (Undo brings all back).
  void _remove(int i) {
    final before = [...qs];
    final q = qs[i];
    final kids = followParents.contains(q.type) ? kidsOf(qs, q).toSet() : <FmQ>{};
    _change(() => qs.removeWhere((x) => x == q || kids.contains(x)),
        toast: 'Question deleted', sub: kids.isEmpty ? q.text : '${q.text} and ${kids.length} follow-up${kids.length == 1 ? '' : 's'}', undo: () => _change(() => qs = before));
  }

  // ─────────────────────────────── Form details

  Widget _side(String title, {Widget? end, required List<Widget> children}) => AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Row(spacing: 8, children: [Expanded(child: Text(title, style: AppText.s(14.5, W.w8))), ?end]),
          ...children,
        ]),
      );

  Widget _hint(String s) => Text(s, style: AppText.s(12, W.w5, color: AppColors.muted, h: 1.5));

  Widget _details() {
    final last = fmWhen(f['updated_at']);
    final drafted = _pub && f['has_draft'] == true;
    return _side('Form details', end: formBadge(f), children: [
      drField('Name', AppTextField(controller: name, focusNode: _nameFocus, onSubmitted: (_) => _rename())),
      drField(
        'Description (optional)',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          AppTextField(controller: desc, focusNode: _descFocus, placeholder: 'What this check-in is for, in one or two lines', maxLines: 3, minLines: 2, formatters: [LengthLimitingTextInputFormatter(300)]),
          _hint('Clients see it on the check-in card and on top of the form. Empty = nothing is shown.'),
        ]),
      ),
      drField(
        'Type',
        AppSelect(kindLabel('${f['type']}'), entries: [
          for (final k in formKinds)
            MenuEntry(k.$2, lead: AppIcon(kindIcon(k.$1), size: 15, color: kindTone(k.$1).$2), selected: f['type'] == k.$1, onTap: () {
              if (f['type'] != k.$1) _patch({'type': k.$1});
            }),
        ]),
      ),
      drField(
        'How it is sent',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          for (final a in _autos) _auto(a, onTap: () => context.go('/automations')),
          if (_autos.isEmpty && _builtIn.isNotEmpty) _auto(_builtIn),
          if (_autos.isEmpty && _builtIn.isEmpty) _hint('No automation sends this form yet.'),
          _hint('Schedule and reminders are set in the automation.'),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton('Open automations', icon: AppIcons.bolt, size: BtnSize.sm, onPressed: () => context.go('/automations')),
          ),
        ]),
      ),
      FmNote(
        AppIcons.checkCircle,
        saving
            ? 'Saving…'
            : drafted
                ? 'Changes are saved as a draft. Clients get the published version until you publish. Last change: $last'
                : 'Changes are saved automatically. Last change: $last',
      ),
    ]);
  }

  /// `.fm-au`: bolt, how it is sent, › (opens Automations).
  Widget _auto(String line, {VoidCallback? onTap}) => Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(borderRadius: AppRadius.all(8), border: Border.all(color: h && onTap != null ? AppColors.line2 : AppColors.line)),
          child: Row(spacing: 8, children: [
            AppIcon(AppIcons.bolt, size: 15, color: AppColors.fmBolt),
            Expanded(child: Text(line, style: AppText.s(13, W.w6, color: h && onTap != null ? AppColors.accentText : AppColors.text))),
            if (onTap != null) AppIcon(AppIcons.chevronRight, size: 15, color: AppColors.muted),
          ]),
        ),
      );

  // ─────────────────────────────── Answers so far

  Widget _answers() {
    final s = (f['stats'] as Map?) ?? const {};
    final latest = s['latest'] as Map?;
    final rate = s['rate'] as num?;
    final cells = [('${s['sent'] ?? 0}', 'sent this month'), ('${s['answered'] ?? 0}', 'answered'), (rate == null ? '—' : '$rate%', 'answer rate')];
    return _side('Answers so far', children: [
      Container(
        decoration: BoxDecoration(borderRadius: AppRadius.all(10), border: Border.all(color: AppColors.line)),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, c) in cells.indexed)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(border: i == 0 ? null : Border(left: BorderSide(color: AppColors.line))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                    fmCut(c.$1, AppText.s(18, W.w8, tabular: true)),
                    Text(c.$2, style: AppText.s(11.5, W.w6, color: AppColors.muted)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
      _hint('Each answer shows in the client profile under Forms.'),
      if (latest != null)
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton("See ${latest['first_name']}'s answers",
              icon: AppIcons.usersAlt, kind: BtnKind.text, onPressed: () => context.go('/clients/${latest['id']}?tab=forms')),
        ),
    ]);
  }

  // ─────────────────────────────── Form actions

  Future<void> _preview() => showFormPreview(context, name: '${f['name']}', questions: qs);

  void _formMenu(BuildContext anchor) => showAppMenu(anchor, width: 240, [
        MenuEntry.header('${f['name']}'),
        MenuEntry('Duplicate form', icon: AppIcons.copy, onTap: _duplicate),
        if (_pub && f['has_draft'] != true) MenuEntry('Move back to draft', icon: AppIcons.restart, onTap: _toDraft),
        if (f['status'] != 'archived') MenuEntry('Archive form', icon: AppIcons.formArchive, onTap: _archive),
      ]);

  Future<Map?> _post(String path, String failed, [Object? body]) async {
    try {
      return await Services.api.post<Map>('forms/${widget.id}/$path', body);
    } on ApiError catch (e) {
      if (mounted) showToast(context, failed, sub: e.message, kind: ToastKind.err);
      return null;
    }
  }

  Future<void> _duplicate() async {
    if (!await confirmDuplicate(context, 'this form')) return;
    if (!mounted) return;
    final r = await _post('duplicate/', 'Could not duplicate the form');
    if (r == null || !mounted) return;
    context.go('/forms/${r['id']}');
    showToast(context, 'Form duplicated', sub: 'You are editing the copy now');
  }

  Future<void> _toDraft() async {
    final r = await _post('draft/', 'Could not move it back to draft');
    if (r == null || !mounted) return;
    setState(() => f = {...f, 'has_draft': r['has_draft']});
    showToast(context, 'Moved back to draft', sub: 'Clients get the old version until you publish', action: 'Undo', onAction: _discard);
  }

  Future<void> _discard() async {
    final r = await _post('discard/', 'Could not undo');
    if (r != null && mounted) load();
  }

  Future<void> _archive() async {
    final r = await _post('archive/', 'Could not archive the form');
    if (r == null || !mounted) return;
    setState(() => f = {...f, 'status': 'archived'});
    showToast(context, 'Form archived', sub: 'It is no longer sent to clients', action: 'Undo', onAction: () async {
      if (await _post('unarchive/', 'Could not undo', {'status': r['previous_status']}) != null && mounted) load();
    });
  }

  Future<void> _publish() async {
    if (qs.isEmpty) return showToast(context, 'Add a question first', sub: 'An empty form cannot be published', kind: ToastKind.err);
    final ok = await confirmAction(context,
        title: 'Publish this form?',
        body: 'The next check-in goes out with ${questionsLabel(_tops.length)}. Answers already sent stay as they are.',
        confirm: 'Publish',
        icon: AppIcons.send);
    if (!ok || !mounted) return;
    if (saving) await Future.doWhile(() => Future.delayed(const Duration(milliseconds: 80), () => saving));
    final r = await _post('publish/', 'Could not publish the form');
    if (r == null || !mounted) return;
    await load();
    if (mounted) showToast(context, 'Form published', sub: 'Clients get it on the next send', kind: ToastKind.ok);
  }
}
