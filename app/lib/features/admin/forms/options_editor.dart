import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/icons/option_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/button.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/input.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/tooltip.dart';

/// One option of a choice question in the builder (M76, Probid 30 Nov): its title (required), subtitle, icon from the
/// app's icon set, the hint the client sees once it is picked, and for multiple choice "None" (goes alone).
class OptDraft {
  OptDraft(String title, Map? meta)
      : orig = title,
        title = TextEditingController(text: '${meta?['label'] ?? ''}'.trim().isEmpty ? title : '${meta!['label']}'.trim()),
        sub = TextEditingController(text: '${meta?['sub'] ?? ''}'),
        hint = TextEditingController(text: '${meta?['hint'] ?? ''}'),
        icon = meta?['icon'] as String?,
        none = meta?['none'] == true;

  /// The title it had when the editor opened ('' for a new one): answers point at it.
  final String orig;
  final TextEditingController title, sub, hint;
  String? icon;
  bool none;
  bool confirming = false;

  /// Subtitle / hint / None shown (Probid 30 Nov: compact rows; details open with More).
  bool open = false;

  /// [fixed]: a profile option keeps its value ([orig]); a new name goes in `label`, shown to the client.
  Map<String, dynamic> meta({required bool multi, required bool dropdown, bool fixed = false}) => {
        if (fixed && title.text.trim().isNotEmpty && title.text.trim() != orig) 'label': title.text.trim(),
        if (sub.text.trim().isNotEmpty) 'sub': sub.text.trim(),
        if (!dropdown && icon != null) 'icon': icon,
        if (!dropdown && hint.text.trim().isNotEmpty) 'hint': hint.text.trim(),
        if (multi && none) 'none': true,
      };

  void dispose() {
    title.dispose();
    sub.dispose();
    hint.dispose();
  }
}

/// The options list: one card per option, moved with the arrows, removed with the bin. [uses] = answers per option
/// title (from the form's answers): removing or renaming one with answers warns first, old answers keep their text.
/// [fixed]: an onboarding question that fills a profile field: its option titles stay, only order and looks change.
class OptionsEditor extends StatefulWidget {
  const OptionsEditor({super.key, required this.rows, required this.type, this.uses = const {}, this.fixed = false, this.error});
  final List<OptDraft> rows;
  final String type;
  final Map<String, int> uses;
  final bool fixed;
  final String? error;
  @override
  State<OptionsEditor> createState() => _OptionsEditorState();
}

class _OptionsEditorState extends State<OptionsEditor> {
  List<OptDraft> get rows => widget.rows;
  bool get multi => widget.type == 'multiple';
  bool get dropdown => widget.type == 'dropdown';

  void _move(int i, int by) => setState(() {
        final r = rows.removeAt(i);
        rows.insert(i + by, r);
      });

  Future<void> _pickIcon(OptDraft r) async {
    final got = await showAppModal<String>(
      context,
      title: 'Pick an icon',
      body: 'Shown on the option card',
      icon: AppIcons.palette,
      content: (ctx) => Wrap(spacing: 8, runSpacing: 8, children: [
        _IconTile(null, on: r.icon == null, onTap: () => Navigator.of(ctx).pop('')),
        for (final e in optionIcons.entries) _IconTile(e.value, on: r.icon == e.key, onTap: () => Navigator.of(ctx).pop(e.key)),
      ]),
      actions: (ctx) => [AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop())],
    );
    if (got != null && mounted) setState(() => r.icon = got.isEmpty ? null : got);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Text('Options', style: AppText.label),
        Text(
            widget.fixed
                ? 'These options fill the client profile. You can rename them and change their order, subtitle, icon and hint; the client\'s profile keeps the same value.'
                : 'One line per option. ${dropdown ? 'The pencil adds a subtitle.' : 'Tap + for an icon, the pencil for a subtitle and a hint the client sees once they pick it.'}',
            style: AppText.descSm),
        for (final (i, r) in rows.indexed) _row(i, r),
        if (!widget.fixed)
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton('Add option', icon: AppIcons.plus, onPressed: () => setState(() => rows.add(OptDraft('', null)))),
          ),
        if (widget.error != null) Text(widget.error!, style: AppText.s(12, W.w6, color: AppColors.badText)),
      ]);

  Widget _row(int i, OptDraft r) {
    final used = r.orig.isEmpty ? 0 : (widget.uses[r.orig] ?? 0);
    final renamed = !widget.fixed && used > 0 && r.title.text.trim() != r.orig;
    final extra = [
      if (r.sub.text.trim().isNotEmpty) r.sub.text.trim(),
      if (!dropdown && r.hint.text.trim().isNotEmpty) 'Hint: ${r.hint.text.trim()}',
      if (multi && r.none) 'None option',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 6, 6, 6),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: AppRadius.all(10), border: Border.all(color: r.open ? AppColors.line2 : AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        Row(spacing: 6, children: [
          Column(mainAxisSize: MainAxisSize.min, children: [
            _Tiny(AppIcons.chevronUp, tip: 'Move up', onTap: i == 0 ? null : () => _move(i, -1)),
            _Tiny(AppIcons.chevronDown, tip: 'Move down', onTap: i == rows.length - 1 ? null : () => _move(i, 1)),
          ]),
          if (!dropdown)
            AppTooltip(
              message: 'Icon',
              child: Hover(
                onTap: () => _pickIcon(r),
                builder: (_, h, _) => Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: r.icon == null ? null : AppColors.accentSoft,
                    borderRadius: AppRadius.all(8),
                    border: Border.all(color: h ? AppColors.hbIcoHover : AppColors.line2),
                  ),
                  child: AppIcon(optionIcon(r.icon) ?? AppIcons.plus, size: 16, color: r.icon == null ? AppColors.muted : AppColors.accentText),
                ),
              ),
            ),
          Expanded(
            child: AppTextField(
              controller: r.title,
              placeholder: 'Option ${i + 1}',
              enabled: true, // a profile option can be renamed: the new words show, the value stays (Probid 1 Dec)
              onChanged: (_) => setState(() {}),
            ),
          ),
          _Tiny(r.open ? AppIcons.chevronUp : AppIcons.edit, tip: r.open ? 'Hide details' : 'Subtitle, hint${multi ? ', None' : ''}', onTap: () => setState(() => r.open = !r.open)),
          if (!widget.fixed) _Tiny(AppIcons.trash, tip: 'Remove', onTap: () => setState(() => used > 0 && !r.confirming ? r.confirming = true : rows.remove(r))),
        ]),
        if (!r.open && extra.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(left: dropdown ? 30 : 72),
            child: Text(extra, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w5, color: AppColors.muted)),
          ),
        if (r.open)
          Padding(
            padding: EdgeInsets.only(left: dropdown ? 30 : 72, right: 4, bottom: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
              AppTextField(controller: r.sub, placeholder: 'Subtitle (optional)', onChanged: (_) => setState(() {})),
              if (!dropdown) AppTextField(controller: r.hint, placeholder: 'Hint once picked (optional), e.g. Bring your training shoes', onChanged: (_) => setState(() {})),
              if (multi)
                Hover(
                  onTap: () => setState(() {
                    final on = !r.none;
                    for (final x in rows) {
                      x.none = false;
                    }
                    r.none = on;
                  }),
                  builder: (_, _, _) => Row(spacing: 8, children: [
                    Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: r.none ? AppColors.accent : AppColors.white,
                        borderRadius: AppRadius.all(5),
                        border: Border.all(color: r.none ? AppColors.accent : AppColors.line2, width: 1.5),
                      ),
                      child: r.none ? const AppIcon(AppIcons.check, size: 12, color: AppColors.onAccent) : null,
                    ),
                    Expanded(child: Text('"None" option: picking it clears the others', style: AppText.s(12.5, W.w6, color: AppColors.text2))),
                  ]),
                ),
            ]),
          ),
        if (r.confirming)
          _Warn('$used ${used == 1 ? 'answer' : 'answers'} picked "${r.orig}". Old answers keep their text.', action: 'Remove anyway', onAction: () => setState(() => rows.remove(r)))
        else if (renamed)
          _Warn('$used ${used == 1 ? 'answer' : 'answers'} picked "${r.orig}". They keep that text; new answers use the new title.'),
      ]),
    );
  }
}

class _Warn extends StatelessWidget {
  const _Warn(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: AppColors.amberBg, borderRadius: AppRadius.all(8)),
        child: Row(spacing: 8, children: [
          AppIcon(AppIcons.alert, size: 14, color: AppColors.amberText),
          Expanded(child: Text(text, style: AppText.s(12, W.w6, color: AppColors.amberText, h: 1.4))),
          if (action != null) AppButton(action!, size: BtnSize.sm, onPressed: onAction),
        ]),
      );
}

class _Tiny extends StatelessWidget {
  const _Tiny(this.icon, {required this.tip, this.onTap});
  final AppIconData icon;
  final String tip;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => AppTooltip(
        message: tip,
        child: Hover(
          onTap: onTap,
          builder: (_, h, _) => SizedBox(
            width: 24,
            height: 20,
            child: Center(child: AppIcon(icon, size: 15, color: onTap == null ? AppColors.line2 : (h ? AppColors.text : AppColors.muted))),
          ),
        ),
      );
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.icon, {required this.on, required this.onTap});
  final AppIconData? icon;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.accentSoft : null,
            borderRadius: AppRadius.all(10),
            border: Border.all(color: on ? AppColors.accent : (h ? AppColors.hbIcoHover : AppColors.line2)),
          ),
          child: icon == null
              ? Text('None', style: AppText.s(11, W.w7, color: AppColors.muted))
              : AppIcon(icon!, size: 19, color: on ? AppColors.accentText : AppColors.text2),
        ),
      );
}
