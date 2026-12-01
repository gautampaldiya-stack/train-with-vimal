import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/client.dart' show CaBackBtn, CaButton, CaBtnKind;
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart' show AppSearchField;
import '../../../core/widgets/media.dart' show NetImage;
import '../../../core/widgets/overlays.dart' show showAppSheet;

/// Add exercises (Probid 30 Nov, Strong): search, muscle filter, A–Z letter sections, tick one or more, ✓ adds.
/// [single] = pick one (Skip → Replace). Returns the picked exercises (the full exercise JSON), or null.
/// [added] = exercises already in the workout: shown ticked and locked (remove them in the logger to untick).
Future<List<Map<String, dynamic>>?> pickExercises(BuildContext context, {bool single = false, Set<String> exclude = const {}, Set<String> added = const {}}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) => _Picker(single: single, exclude: exclude, added: added),
    ));

const _muscles = ['chest', 'back', 'legs', 'shoulders', 'arms', 'core', 'cardio'];
String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _Picker extends StatefulWidget {
  const _Picker({required this.single, required this.exclude, required this.added});
  final bool single;
  final Set<String> exclude, added;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final _rows = <Map<String, dynamic>>[];
  final _picked = <String, Map<String, dynamic>>{};
  final _scroll = ScrollController();
  String _q = '', _muscle = '';
  String? _error;
  bool _loading = false, _more = true;
  int _page = 0, _gen = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _load();
    });
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _gen++;
      _rows.clear();
      _page = 0;
      _more = true;
      _loading = false;
    }
    if (_loading || !_more) return;
    final gen = _gen;
    setState(() => _loading = true);
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/workouts/exercises/', query: {
        'page': _page + 1,
        'page_size': 50,
        if (_q.isNotEmpty) 'search': _q,
        if (_muscle.isNotEmpty) 'muscle_group': _muscle,
      });
      if (gen != _gen || !mounted) return;
      _page++;
      _more = j['next'] != null;
      _rows.addAll([
        for (final r in (j['results'] as List? ?? const []))
          if (!widget.exclude.contains('${(r as Map)['id']}')) r.cast<String, dynamic>(),
      ]);
      _error = null;
    } on ApiError catch (e) {
      if (gen == _gen) _error = e.offline ? 'You are offline. Connect to add an exercise.' : 'Could not load exercises. Try again.';
    } finally {
      if (gen == _gen && mounted) setState(() => _loading = false);
    }
  }

  void _tap(Map<String, dynamic> r) {
    if (widget.added.contains('${r['id']}')) return; // already in the workout
    if (widget.single) {
      Navigator.of(context).pop([r]);
      return;
    }
    setState(() {
      final id = '${r['id']}';
      _picked.containsKey(id) ? _picked.remove(id) : _picked[id] = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    var letter = '';
    for (final r in _rows) {
      final name = '${r['name'] ?? ''}';
      final l = name.isEmpty ? '#' : name[0].toUpperCase();
      if (l != letter) {
        letter = l;
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
          child: Text(l, style: AppText.s(13, W.w8, color: AppColors.muted)),
        ));
      }
      items.add(_row(r));
    }
    return Scaffold(
      backgroundColor: AppColors.white,
      floatingActionButton: widget.single || _picked.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.accent,
              onPressed: () => Navigator.of(context).pop(_picked.values.toList()),
              icon: const AppIcon(AppIcons.check, size: 18, color: AppColors.white, stroke: 2.6),
              label: Text('Add ${_picked.length}', style: AppText.s(14.5, W.w7, color: AppColors.white)),
            ),
      body: SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 52,
            child: Row(children: [
              const SizedBox(width: 4),
              CaBackBtn(onTap: () => Navigator.of(context).pop()),
              const SizedBox(width: 6),
              Expanded(child: Text(widget.single ? 'Replace with' : 'Add exercises', style: AppText.s(18, W.w6))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: AppSearchField(
              placeholder: 'Search exercises',
              icon: AppIcons.search,
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), () {
                  _q = v.trim();
                  _load(reset: true);
                });
              },
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final m in ['', ..._muscles])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Hover(
                      onTap: () {
                        _muscle = m;
                        _load(reset: true);
                      },
                      builder: (_, h, _) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _muscle == m ? AppColors.accent : (h ? AppColors.accentSoft : AppColors.sub),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(m.isEmpty ? 'All' : _cap(m),
                            style: AppText.s(13, W.w7, color: _muscle == m ? AppColors.white : AppColors.text2)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.line),
          Expanded(
            child: _error != null && _rows.isEmpty
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                      Text(_error!, textAlign: TextAlign.center, style: AppText.s(14, W.w5, color: AppColors.text2)),
                      TextButton(onPressed: () => _load(reset: true), child: Text('Try again', style: AppText.s(14, W.w7, color: AppColors.accent))),
                    ]),
                  )
                : !_loading && _rows.isEmpty
                    ? Center(child: Text('No exercises found', style: AppText.s(14, W.w5, color: AppColors.muted)))
                    : ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.only(bottom: 96),
                        children: [
                          ...items,
                          if (_loading)
                            const Padding(
                              padding: EdgeInsets.all(20),
                              child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.accent))),
                            ),
                        ],
                      ),
          ),
        ]),
      ),
    );
  }

  Widget _row(Map<String, dynamic> r) {
    final have = widget.added.contains('${r['id']}');
    final on = have || _picked.containsKey('${r['id']}');
    final thumb = '${r['thumb'] ?? ''}';
    final sub = [_cap('${r['muscle_group'] ?? ''}'), _cap('${r['equipment'] ?? ''}')].where((x) => x.isNotEmpty).join(' · ');
    return Hover(
      onTap: () => _tap(r),
      builder: (_, h, _) => Container(
        color: on ? AppColors.accentSoft : (h ? AppColors.sub : null),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(spacing: 12, children: [
          Container(
            width: 44,
            height: 44,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(10)),
            child: thumb.isEmpty
                ? Center(child: Text('${r['name'] ?? '?'}'.characters.first.toUpperCase(), style: AppText.s(16, W.w8, color: AppColors.text2)))
                : NetImage(thumb, fit: BoxFit.cover, height: 44),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text('${r['name'] ?? ''}', style: AppText.s(15, W.w7)),
              if (have)
                Text('In this workout', style: AppText.s(12.5, W.w6, color: AppColors.accentText))
              else if (sub.isNotEmpty)
                Text(sub, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
            ]),
          ),
          if (on) const AppIcon(AppIcons.check, size: 18, color: AppColors.accent, stroke: 2.8),
        ]),
      ),
    );
  }
}

/// What a skip records: why, and the exercise done instead (null = just skipped).
typedef SkipChoice = ({String reason, Map<String, dynamic>? replace});

const _reasons = ['Pain or injury', 'Machine / equipment busy', 'Not enough time', 'Too tired today', 'Other'];

/// Skip an exercise (Probid 30 Nov): pick why, then do one of the coach's alternatives, another exercise, or just
/// skip. [alternatives] = the coach's alternatives for it (Q5, full exercise JSON), shown as rows to pick.
Future<SkipChoice?> askSkip(BuildContext context, String name,
    {Set<String> exclude = const {}, List<Map<String, dynamic>> alternatives = const []}) async {
  final alts = [for (final a in alternatives) if (!exclude.contains('${a['id']}')) a];
  Map<String, dynamic>? alt;
  var reason = '';
  final other = TextEditingController();
  Widget label(String t) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(t.toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.muted, ls: .6)),
      );
  final go = await showAppSheet<String>(
    context,
    title: 'Skip $name?',
    sub: 'Tell your coach why. You can do another exercise instead.',
    owns: [other],
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final ready = reason.isNotEmpty;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            label('Why'),
            // small chips at their own width, a tick on the picked one
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in _reasons)
                Hover(
                  onTap: () => set(() => reason = r),
                  builder: (_, h, _) {
                    final on = reason == r;
                    return Container(
                      height: 36,
                      padding: EdgeInsets.only(left: on ? 10 : 14, right: 14),
                      decoration: BoxDecoration(
                        color: on ? AppColors.accentSoft : (h ? AppColors.sub : AppColors.card),
                        border: Border.all(color: on ? AppColors.accent : AppColors.line, width: on ? 1.5 : 1),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                        if (on) const AppIcon(AppIcons.check, size: 14, color: AppColors.accentText, stroke: 2.8),
                        Text(r, style: AppText.s(13.5, W.w6, color: on ? AppColors.accentText : AppColors.text)),
                      ]),
                    );
                  },
                ),
            ]),
            if (reason == 'Other')
              TextField(
                controller: other,
                maxLength: 150,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Write the reason', counterText: ''),
              ),
            if (alts.isNotEmpty) ...[
              label('Do instead · from your coach'),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)), // no outline (Probid 1 Dec)
                child: Column(children: [
                  for (final (i, a) in alts.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.line),
                    Hover(
                      onTap: () => set(() => alt = identical(alt, a) ? null : a),
                      builder: (_, h, _) {
                        final on = identical(alt, a);
                        final sub = [_cap('${a['muscle_group'] ?? ''}'), _cap('${a['equipment'] ?? ''}')].where((x) => x.isNotEmpty).join(' · ');
                        return Container(
                          color: on ? AppColors.accentSoft : (h ? AppColors.sub : AppColors.card),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(spacing: 12, children: [
                            Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: on ? AppColors.card : AppColors.sub, borderRadius: BorderRadius.circular(9)),
                              child: AppIcon(AppIcons.swap, size: 16, color: on ? AppColors.accentText : AppColors.text2),
                            ),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                                Text('${a['name'] ?? ''}', style: AppText.s(14.5, W.w7)),
                                if (sub.isNotEmpty) Text(sub, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                              ]),
                            ),
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: on ? AppColors.accent : null,
                                border: Border.all(color: on ? AppColors.accent : AppColors.line, width: 1.5),
                              ),
                              child: on ? const AppIcon(AppIcons.check, size: 12, color: AppColors.white, stroke: 3) : null,
                            ),
                          ]),
                        );
                      },
                    ),
                  ],
                ]),
              ),
            ],
            const SizedBox(height: 4),
            if (!ready) Text('Pick a reason first.', textAlign: TextAlign.center, style: AppText.s(12.5, W.w5, color: AppColors.muted)),
            if (alt != null)
              CaButton('Do ${alt!['name']} instead', icon: AppIcons.swap, onPressed: ready ? () => Navigator.of(ctx).pop('alt') : null)
            else
              CaButton('Choose another exercise', icon: AppIcons.restart, onPressed: ready ? () => Navigator.of(ctx).pop('replace') : null),
            CaButton(alt != null ? 'Choose another exercise' : 'Just skip it', kind: CaBtnKind.out,
                onPressed: ready ? () => Navigator.of(ctx).pop(alt != null ? 'replace' : 'skip') : null),
            if (alt != null)
              Center(
                child: TextButton(
                  onPressed: ready ? () => Navigator.of(ctx).pop('skip') : null,
                  child: Text('Just skip it', style: AppText.s(13.5, W.w6, color: ready ? AppColors.text2 : AppColors.muted)),
                ),
              ),
          ]),
        );
      },
    ),
  );
  final text = reason == 'Other' && other.text.trim().isNotEmpty ? other.text.trim() : reason;
  if (go == null || !context.mounted) return null;
  if (go == 'skip') return (reason: text, replace: null);
  if (go == 'alt' && alt != null) return (reason: text, replace: alt);
  final picked = await pickExercises(context, single: true, exclude: exclude);
  if (picked == null || picked.isEmpty) return null;
  return (reason: text, replace: picked.first);
}

/// "ADD EXERCISES" under the last exercise: a soft accent button with no border (Probid 30 Nov).
Widget addExercisesBtn(VoidCallback onTap) => Semantics(
      button: true,
      label: 'Add exercises',
      child: Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          height: 46,
          alignment: Alignment.center,
          // no fill and no border (Probid 30 Nov): only the blue text, a light tint while pressed
          decoration: BoxDecoration(color: h ? AppColors.accentSoft : null, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            const AppIcon(AppIcons.plus, size: 16, color: AppColors.accentText, stroke: 2.4),
            Text('ADD EXERCISES', style: AppText.s(14, W.w7, color: AppColors.accentText, ls: 1)),
          ]),
        ),
      ),
    );

/// The "ADDED" tag beside an exercise the client put in on top of the plan.
Widget addedChip() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(6)),
      child: Text('ADDED', style: AppText.s(10.5, W.w8, color: AppColors.okText, ls: .6)),
    );

/// A skipped exercise: greyed card, crossed-out name, SKIPPED tag, the reason, what replaced it (just below), UNDO.
Widget skippedCard({required String name, required String reason, String? instead, required VoidCallback onUndo}) => Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(12)),
      child: Row(spacing: 8, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(name, style: AppText.s(16, W.w6, color: AppColors.muted).copyWith(decoration: TextDecoration.lineThrough)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: AppColors.badBg, borderRadius: BorderRadius.circular(6)),
                child: Text('SKIPPED', style: AppText.s(10.5, W.w8, color: AppColors.badText, ls: .6)),
              ),
            ]),
            if (reason.isNotEmpty) Text(reason, style: AppText.s(13, W.w5, color: AppColors.text2)),
            if (instead != null) Text('Replaced by $instead ↓', style: AppText.s(13, W.w6, color: AppColors.accentText)),
          ]),
        ),
        TextButton(onPressed: onUndo, child: Text('UNDO', style: AppText.s(13.5, W.w7, color: AppColors.accent, ls: .6))),
      ]),
    );
