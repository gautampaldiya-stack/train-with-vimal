import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/rest_picker.dart';
import 'builder_model.dart' show restShort;

/// One set's own rest in the plan (tracker M75): [rest] null = the exercise's rest; [extra] = a second timer that
/// starts when the rest ends (e.g. 1 min "Walk"), [label] its name.
class SetRest {
  const SetRest(this.set, {this.rest, this.extra, this.label = ''});
  final int set;
  final int? rest, extra;
  final String label;

  bool get empty => rest == null && extra == null;

  Map<String, dynamic> toJson() => {'set': set, 'rest': rest, 'extra': extra, 'extra_label': extra == null ? '' : label.trim()};

  static List<SetRest> listOf(Object? v) => [
        for (final r in (v is List ? v : const []))
          if (r is Map && r['set'] is num)
            SetRest((r['set'] as num).toInt(),
                rest: (r['rest'] as num?)?.toInt(), extra: (r['extra'] as num?)?.toInt(), label: '${r['extra_label'] ?? ''}'),
      ];

  /// The JSON the API takes, without empty rows or sets past [sets].
  static List<Map<String, dynamic>> toApi(Object? v, int sets) =>
      [for (final r in listOf(v)) if (!r.empty && r.set <= sets) r.toJson()];

  /// "Set 2 · 2 min + 1 min Walk" lines for a card (empty when no set has its own rest).
  static String summary(Object? v, int sets) => [
        for (final r in listOf(v))
          if (!r.empty && r.set <= sets)
            'Set ${r.set}: ${[if (r.rest != null) restLabel(r.rest!), if (r.extra != null) '+ ${restLabel(r.extra!)}${r.label.trim().isEmpty ? '' : ' ${r.label.trim()}'}'].join(' ')}',
      ].join(' · ');
}

/// "Rest for each set" in the plan builder and the client plan editor: Set 1 … Set N, each "Same as Rest" or its own
/// time, and "+ Extra timer" for a second timer after it. Writes a new list through [onChanged] on every change.
class SetRestsEditor extends StatelessWidget {
  const SetRestsEditor({super.key, required this.sets, required this.value, required this.workRest, required this.onChanged});
  final int sets;
  final Object? value;

  /// The exercise's rest after a working set (what an empty row shows as "Same as Rest").
  final int workRest;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;

  @override
  Widget build(BuildContext context) {
    final rows = {for (final r in SetRest.listOf(value)) r.set: r};
    void put(SetRest r) {
      final next = {...rows, r.set: r};
      onChanged([for (final x in (next.values.toList()..sort((a, b) => a.set.compareTo(b.set)))) if (!x.empty) x.toJson()]);
    }

    final n = sets.clamp(1, 12);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      Row(children: [
        Expanded(child: Text('Rest for each set', style: AppText.label)),
        if (rows.values.any((r) => !r.empty && r.set <= n))
          AppButton('Reset all', kind: BtnKind.text, size: BtnSize.sm, onPressed: () => onChanged(const [])),
      ]),
      for (var s = 1; s <= n; s++) _row(context, rows[s] ?? SetRest(s), put),
      Text('Empty = the exercise rest. An extra timer starts by itself when the rest ends.', style: AppText.cap),
    ]);
  }

  Widget _row(BuildContext context, SetRest r, void Function(SetRest) put) {
    final phone = context.isPhone;
    final tag = SizedBox(width: phone ? 46 : 52, child: Text('Set ${r.set}', style: AppText.s(13, W.w7, color: AppColors.text2)));
    final rest = RestField(
      key: ValueKey('setrest${r.set}'),
      title: 'Rest after set ${r.set}',
      value: r.rest,
      sameAs: workRest,
      onChanged: (v) => put(SetRest(r.set, rest: v, extra: r.extra, label: r.label)),
    );
    final first = Row(spacing: 8, children: [
      tag,
      Expanded(child: rest),
      if (r.extra == null)
        // phone: only the + so the rest box keeps its text
        AppButton('Extra timer', icon: AppIcons.plus, size: BtnSize.sm, iconOnly: phone, tooltip: 'Add a second timer after this rest',
            onPressed: () => put(SetRest(r.set, rest: r.rest, extra: 60, label: r.label))),
    ]);
    if (r.extra == null) return first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      first,
      Row(spacing: 8, children: [
        SizedBox(width: phone ? 46 : 52, child: Text('then', textAlign: TextAlign.right, style: AppText.cap)),
        SizedBox(
          width: phone ? 96 : 120,
          child: RestField(
            key: ValueKey('setextra${r.set}'),
            title: 'Extra timer after set ${r.set}',
            value: r.extra,
            onChanged: (v) => put(SetRest(r.set, rest: r.rest, extra: v == null || v <= 0 ? null : v, label: r.label)),
          ),
        ),
        Expanded(
          child: AppTextField(
            key: ValueKey('setlabel${r.set}'),
            initial: r.label,
            placeholder: 'Name, e.g. Walk',
            height: 36,
            formatters: [LengthLimitingTextInputFormatter(24)],
            onChanged: (t) => put(SetRest(r.set, rest: r.rest, extra: r.extra, label: t)),
          ),
        ),
        AppIconButton(AppIcons.close, tooltip: 'Remove the extra timer', ghost: true, small: true,
            onPressed: () => put(SetRest(r.set, rest: r.rest))),
      ]),
    ]);
  }
}

/// The Rest cell of a plan row: "90s", or "Per set" when a set has its own rest or an extra timer (M75).
String restCell(Map e) =>
    SetRest.summary(e['set_rests'], (e['sets'] as num?)?.toInt() ?? 0).isEmpty ? restShort(e['rest_seconds']) : 'Per set';
