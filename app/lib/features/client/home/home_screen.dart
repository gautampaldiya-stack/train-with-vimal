import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/widgets/rest_note.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../app/unread.dart';
import '../../../core/api/api_error.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/week_dial.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/badge.dart';
import '../../../core/widgets/client.dart';
import '../../../core/widgets/hero_status.dart';
import '../../../core/widgets/hover.dart';
import '../../../core/widgets/overlays.dart';
import '../../../core/widgets/responsive.dart';
import '../../../app/shell/app_shell.dart' show hideBottomBar;
import '../../../app/shell/back_nav.dart' show BackIntercept;
import '../train/workout_model.dart';
import '../train/workout_screen.dart' show openWorkout;
import '../progress/progress_parts.dart';
import 'home_model.dart';
import 'home_parts.dart';
import 'home_sheets.dart';
import '../water/water.dart';
import '../../../core/widgets/tooltip.dart';
import '../../../app/units.dart';

/// Client Home (boards `ClientHome` phone and `ClientHomeWeb`). Phone: one column of cards over
/// the bottom tabs. Wider: the web panel with two columns (one column while the panel is narrow).
class ClientHomeScreen extends StatefulWidget {
  const ClientHomeScreen({super.key});
  @override
  State<ClientHomeScreen> createState() => _ClientHomeScreenState();
}

class _ClientHomeScreenState extends State<ClientHomeScreen> {
  final c = HomeController();
  int? _day; // picked day in the week strip; null = today

  /// Edit home (D-87): the card order being edited, null outside edit mode. Cards move only in edit mode.
  List<String>? _edit;

  /// A long press on a card asks first (Probid 2026-11-04): the bottom tabs turn into Cancel / Edit home.
  bool _ask = false;
  final _editTop = GlobalKey();

  /// Coming back to the app reloads the day, so a meal logged or skipped elsewhere moves Up next on.
  /// No timer: Up next changes only when a meal is logged or skipped (Probid 2026-11-04).
  AppLifecycleListener? _life;

  @override
  void initState() {
    super.initState();
    c.start();
    _life = AppLifecycleListener(onResume: () {
      if (mounted) c.load();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _askDeletion());
  }

  static bool _deletionAsked = false;

  /// After log in, a client who asked to delete their account can cancel it straight away (D-108). Once per app run.
  Future<void> _askDeletion() async {
    final at = Services.session.me?.json['deletion_requested_at'];
    if (at == null || _deletionAsked || !mounted) return;
    _deletionAsked = true;
    final day = DateTime.parse('$at').toLocal().add(const Duration(days: 14));
    final cancel = await confirmAction(context,
        title: 'Your account is being deleted',
        body: 'Everything you logged goes on ${dayShort(day)}. Want to keep your account?',
        confirm: 'Cancel deletion',
        cancel: 'Not now',
        icon: AppIcons.trash,
        center: true);
    if (!cancel || !mounted) return;
    try {
      await Services.api.delete('auth/account/delete/');
      Services.session.patchMe({'deletion_requested_at': null});
      if (mounted) showToast(context, 'Deletion cancelled', sub: 'Your account stays as it is', kind: ToastKind.ok);
    } on ApiError catch (e) {
      if (mounted) showToast(context, 'Could not cancel', sub: e.message, kind: ToastKind.err);
    }
  }

  @override
  void dispose() {
    _life?.dispose();
    hideBottomBar.value = false;
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final d = c.data;
          if (d == null) {
            final e = c.error;
            if (e == null) return context.isPhone ? _phoneSkeleton() : _webSkeleton();
            return Center(
              child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
                        Text(e.offline ? 'You are offline' : 'Could not load this', style: AppText.s(15, W.w7)),
                        Text(e.offline ? 'Connect to the internet to load your day' : e.message, textAlign: TextAlign.center, style: AppText.s(13, W.w4, color: AppColors.muted)),
                        CaButton('Try again', kind: CaBtnKind.out, expand: false, onPressed: c.load),
                      ]),
                    ),
            );
          }
          return context.isPhone ? _phone(d) : _web(d);
        },
      );

  // ─────────────────────────────── Loading (Probid 18 Nov: skeletons, not a spinner)

  /// The phone Home's shape while it loads: the blue hero with its lines, the week strip, three cards.
  Widget _phoneSkeleton() {
    final top = MediaQuery.paddingOf(context).top;
    return HeroStatus(
      bg: AppColors.caBg,
      builder: (scroll) => SingleChildScrollView(
        controller: scroll,
        physics: const NeverScrollableScrollPhysics(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: EdgeInsets.fromLTRB(18, top + 4, 18, 46),
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment(-0.35, -1), end: Alignment(0.35, 1), colors: AppColors.homeHero, stops: [0, .55, 1]),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: const Skeleton(
              onColor: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(height: 44, child: Row(children: [SkelBox(width: 150, height: 11), Spacer(), SkelBox(width: 36, height: 36, radius: 12)])),
                SizedBox(height: 10),
                SkelBox(width: 170, height: 26, radius: 8),
                SizedBox(height: 12),
                SkelBox(width: 210, height: 11),
                SizedBox(height: 8),
                SkelBox(width: 160, height: 11),
                SizedBox(height: 46),
              ]),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Skeleton(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                    decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
                    child: Row(children: [
                      for (var i = 0; i < 7; i++)
                        const Expanded(child: Column(spacing: 6, children: [SkelBox(width: 14, height: 9), SkelBox(width: 18, height: 14), SkelBox(height: 14, circle: true)])),
                    ]),
                  ),
                  const SkelCard(lines: 3),
                  const SkelCard(height: 54),
                  const SkelCard(lines: 2),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _webSkeleton() => CaWeb(
        web: true,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 72),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: const Skeleton(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: [
                  SkelBox(width: 260, height: 28, radius: 8),
                  SkelBox(width: 180, height: 12),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 18, children: [
                    Expanded(child: Column(spacing: 18, children: [SkelCard(height: 44), SkelCard(lines: 3), SkelCard(lines: 2)])),
                    Expanded(child: Column(spacing: 18, children: [SkelCard(height: 90), SkelCard(lines: 2)])),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );

  // ─────────────────────────────── Layouts

  /// Phone = board `ClientHomeHero` (Gautam picked the hero, 2026-10-16): the blue hero runs under the status
  /// bar and the week strip overlaps its bottom edge by 34.
  /// The phone's back button closes the Cancel / Edit home bar or Edit home first.
  Widget _phone(HomeData d) => BackIntercept(
        onBack: () {
          if (_ask) {
            _closeAsk();
            return true;
          }
          if (_edit != null) {
            _setEdit(null);
            return true;
          }
          return false;
        },
        child: _phoneInner(d),
      );

  Widget _phoneInner(HomeData d) => _edit != null
      ? Column(children: [Expanded(child: _phoneBody(d)), _editBar()])
      : _ask
          ? Column(children: [Expanded(child: _phoneBody(d)), _slideUp(_askBar(d))])
          : _phoneBody(d);

  // the status bar turns dark on the page colour once the hero has scrolled away (Probid 2026-11-03)
  // Probid 10 Dec: scrolling up, the blue hero turns into an app bar that stays on top; scrolling back down the
  // hero is as before. The status bar stays light over the blue bar.
  Widget _phoneBody(HomeData d) => HeroStatus(
        bg: AppColors.caBg,
        after: double.infinity,
        builder: (scroll) => Stack(children: [
          Positioned.fill(child: _phoneScroll(d, scroll)),
          Positioned(left: 0, right: 0, top: 0, child: _heroBar(d, scroll)),
        ]),
      );

  /// The hero folded into a bar: blue like the hero, the greeting, the bell. Comes in as the hero leaves.
  Widget _heroBar(HomeData d, ScrollController scroll) {
    final top = MediaQuery.paddingOf(context).top;
    return ListenableBuilder(
      listenable: scroll,
      builder: (context, _) {
        final off = scroll.hasClients ? scroll.offset : 0.0;
        // the hero's greeting is gone at about 110; the bar is fully there 50 later
        final t = ((off - 70) / 50).clamp(0.0, 1.0);
        if (t == 0) return const SizedBox.shrink();
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, -10 * (1 - t)),
            child: Container(
              padding: EdgeInsets.fromLTRB(18, top, 10, 0),
              height: top + 54,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment(-0.35, -1), end: Alignment(0.35, 1), colors: AppColors.homeHero, stops: [0, .55, 1]),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                boxShadow: [BoxShadow(color: AppColors.weekShadow, blurRadius: 14, offset: const Offset(0, 4))],
              ),
              child: Row(spacing: 8, children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CutText('$_greet, ${d.firstName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(17, W.w8, color: AppColors.onAccent, ls: -0.2)),
                    CutText(dayShort(d.date), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w6, color: AppColors.homeHeroSub)),
                  ]),
                ),
                CaBarIcon(
                  tooltip: 'Notifications',
                  onTap: () => context.go('/more/notifications?from=home'),
                  icon: UnreadCount(
                    fallback: d.unread,
                    builder: (_, n) => Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                      const AppIcon(AppIcons.bell, size: 21, color: AppColors.onAccent),
                      if (n > 0) Positioned(top: -6, right: -8, child: BellCount(n, ring: AppColors.homeHeroDotRing)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }

  Widget _phoneScroll(HomeData d, ScrollController scroll) => RefreshIndicator(
          onRefresh: c.load,
          color: AppColors.accent,
          child: SingleChildScrollView(
            controller: scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _hero(d),
              Transform.translate(
                offset: const Offset(0, -34),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                    // the strip as a dial, edge to edge, no card (Probid 10 Dec); it sits under the hero now
                    Padding(padding: const EdgeInsets.only(top: 38), child: _dial(d)),
                    ..._phoneCards(d),
                  ]),
                ),
              ),
            ]),
          ),
      );

  /// "Good morning" before noon, "Good afternoon" until 5 pm, then "Good evening".
  String get _greet {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  /// The blue top (Probid 10 Dec): lower than before. Only the date, the bell and a greeting for the time of day:
  /// no workout name, no "x of y done", no "Week 7 of 8". The runner stands on the hero's bottom edge (cut at the
  /// feet) and its head reaches up to the bell's line.
  Widget _hero(HomeData d) {
    final top = MediaQuery.paddingOf(context).top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment(-0.35, -1), end: Alignment(0.35, 1), colors: AppColors.homeHero, stops: [0, .55, 1]),
        ),
        child: Stack(children: [
          Positioned(
            right: 34,
            bottom: -12,
            child: ExcludeSemantics(child: SvgPicture.asset('assets/ill/hero_run.svg', width: 150, height: 136, fit: BoxFit.contain)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(18, top + 4, 18, 50),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: 44,
                child: Row(spacing: 8, children: [
                  Expanded(child: CutText(dayShort(d.date), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w6, color: AppColors.homeHeroSub))),
                  // the bare bell like More's top bar, no box behind it; a round splash on tap (Probid 19 Nov)
                  CaBarIcon(
                    tooltip: 'Notifications',
                    onTap: () => context.go('/more/notifications?from=home'), // a page, not a sheet (Probid 2026-11-20)
                    icon: UnreadCount(
                      fallback: d.unread,
                      builder: (_, n) => Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                        const AppIcon(AppIcons.bell, size: 21, color: AppColors.onAccent),
                        if (n > 0) Positioned(top: -6, right: -8, child: BellCount(n, ring: AppColors.homeHeroDotRing)),
                      ]),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 150),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$_greet,', maxLines: 1, style: AppText.s(14, W.w6, color: AppColors.homeHeroSub)),
                  CutText(d.firstName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(28, W.w8, ls: -0.56, color: AppColors.onAccent, h: 1.2)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  List<Widget> _phoneCards(HomeData d) => _edit != null
      ? [_editor(d, web: false)]
      : [
          for (final k in d.shownLayout) ?_held(_card(k, d, web: false), d),
          ?_coach(d),
        ];

  // ─────────────────────────────── Edit home (D-87): the cards in the client's order, drag to move

  /// One card of the layout, or null when it is off for this client (no daily form, or no rest running on web).
  /// The Rest timer card is web only.
  Widget? _card(String k, HomeData d, {required bool web, bool editing = false}) => switch (k) {
        'workout' => _workout(d),
        'checkin' => d.checkin == null ? null : _checkinCard(d),
        'food' => _food(d),
        'progress' => _progressCard(d),
        'adherence' => _adherenceCard(d),
        'water' => _waterCard(d),
        // Habits and Coming up are layout cards too: move or remove them in Edit home (Probid 2026-11-04)
        'habits' => _habits(d),
        'coming' => d.coming.isEmpty && !editing ? null : _coming(d),
        'supps' => _dueSupps(d).isEmpty && !editing ? null : _supps(d),
        'rest_timer' => !web ? null : (editing ? _restCard(null) : _liveRest()),
        _ => null,
      };

  /// The cards Edit home can show on this device (no Rest timer on the phone, no Check-in without a daily form).
  bool _fits(String k, HomeData d, bool web) => (k != 'rest_timer' || web) && (k != 'checkin' || d.checkin != null);

  /// Edit mode on / off. On a phone the bottom tabs hide and the Edit home bar takes their place.
  void _setEdit(List<String>? v) {
    setState(() => _edit = v);
    hideBottomBar.value = v != null && context.isPhone;
    if (v != null) {
      // Edit mode starts at the first card, not at the bottom where the button was.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final cx = _editTop.currentContext;
        if (cx != null) Scrollable.ensureVisible(cx, alignment: .05, duration: const Duration(milliseconds: 250));
      });
    }
  }

  void _saveEdit() {
    final l = _edit!;
    _setEdit(null);
    c.saveLayout(l);
    showToast(context, 'Home saved', sub: 'Your changes are done', kind: ToastKind.ok);
  }

  /// A Home card that opens Edit home on a long press (phone and web) or a right-click (web). Taps and scrolling
  /// inside the card work as before. The old "Edit home" button at the bottom of Home is gone (Probid 2026-11-04).
  Widget? _held(Widget? card, HomeData d) => card == null
      ? null
      : _HeldCard(onLongPress: () => _askEdit(d), onSecondaryTap: () => _setEdit([...d.shownLayout]), child: card);

  void _askEdit(HomeData d) {
    if (_edit != null || _ask) return;
    HapticFeedback.mediumImpact();
    if (!context.isPhone) return _setEdit([...d.shownLayout]); // no bottom tabs on the web: straight to Edit home
    setState(() => _ask = true);
    hideBottomBar.value = true;
  }

  /// The Cancel / Edit home bar slides up from the bottom, at the same moment the held card bounces and the phone
  /// buzzes (Probid 2026-11-04).
  Widget _slideUp(Widget bar) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => FractionalTranslation(translation: Offset(0, t), child: child),
        child: bar,
      );

  void _closeAsk() {
    setState(() => _ask = false);
    hideBottomBar.value = false;
  }

  /// Phone: after a long press, Cancel / Edit home in place of the bottom tabs.
  Widget _askBar(HomeData d) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [BoxShadow(color: AppColors.weekShadow, blurRadius: 18, offset: Offset(0, -4))],
        ),
        child: Row(spacing: 8, children: [
          Expanded(child: ChTwoLine('Edit home?', 'Move, remove or add cards')),
          CaButton('Cancel', kind: CaBtnKind.out, expand: false, onPressed: _closeAsk),
          CaButton('Edit home', expand: false, onPressed: () {
            setState(() => _ask = false);
            _setEdit([...d.shownLayout]);
          }),
        ]),
      );

  /// Phone: the Edit home bar in place of the bottom tabs (a sheet edge with the title, Cancel and Done).
  Widget _editBar() => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [BoxShadow(color: AppColors.weekShadow, blurRadius: 18, offset: Offset(0, -4))],
        ),
        child: Row(spacing: 8, children: [
          Expanded(child: ChTwoLine('Edit home', 'Drag to move · ✕ to remove')),
          CaButton('Cancel', kind: CaBtnKind.out, expand: false, onPressed: () => _setEdit(null)),
          CaButton('Done', expand: false, onPressed: _saveEdit),
        ]),
      );

  /// Add card: every card that fits, the ones on Home ticked; a tap puts a card on or takes it off (Probid 18 Nov:
  /// the default Check-ins card shows ticked here and can be unticked).
  void _addCard(List<String> all) => showAppSheet(
        context,
        title: 'Add card',
        sub: 'Pick the cards to show on Home',
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, k) in all.indexed)
              Builder(builder: (_) {
                final on = _edit!.contains(k);
                return Hover(
                  onTap: () {
                    setState(() => on ? _edit!.remove(k) : _edit!.add(k));
                    set(() {});
                  },
                  builder: (_, h, _) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                    decoration: BoxDecoration(
                      color: h ? AppColors.sub : null,
                      border: i == 0 ? null : Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: Row(spacing: 12, children: [
                      ChIcon(_cardIcon[k]!.$1, tone: _cardIcon[k]!.$2),
                      Expanded(child: ChTwoLine(_cardName(k), _cardSub[k]!)),
                      AppIcon(on ? AppIcons.checkCircle : AppIcons.plus, size: 18, color: on ? AppColors.okText : AppColors.accentText),
                    ]),
                  ),
                );
              }),
          ]),
        ),
      );

  /// The card's name in Edit home; Check-ins says it is the default card.
  static String _cardName(String k) => k == 'checkin' ? '${homeCards[k]} (default)' : homeCards[k]!;

  static const _cardIcon = {
    'workout': (AppIcons.dumbbell, ChTone.green),
    'checkin': (AppIcons.clipboard, ChTone.amber),
    'food': (AppIcons.food, ChTone.green),
    'progress': (AppIcons.trendUp, ChTone.blue),
    'adherence': (AppIcons.checkCircle, ChTone.green),
    'water': (AppIcons.water, ChTone.warm),
    'habits': (AppIcons.target, ChTone.amber),
    'coming': (AppIcons.calendarAlt, ChTone.blue),
    'supps': (AppIcons.pill, ChTone.purple),
    'rest_timer': (AppIcons.clock, ChTone.blue),
  };
  static const _cardSub = {
    'workout': 'Today’s workout and Start',
    'checkin': 'Onboarding, daily and weekly check-ins',
    'food': 'Calories left and the next meal',
    'progress': 'Weight, body fat, muscle, strength',
    'adherence': 'Your plan this week in %',
    'water': 'Glasses today',
    'habits': 'Today’s habits and the week',
    'coming': 'Next session, check-in and plan dates',
    'supps': 'Today’s supplements to take',
    'rest_timer': 'Your rest while working out',
  };

  Widget _editor(HomeData d, {required bool web}) {
    final order = _edit!.where((k) => _fits(k, d, web)).toList();
    final all = [for (final k in homeCards.keys) if (_fits(k, d, web)) k];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      if (web)
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
          child: Row(spacing: 8, children: [
            Expanded(child: ChTwoLine('Edit home', 'Drag a card to move it, ✕ to remove it')),
            CaButton('Cancel', kind: CaBtnKind.out, expand: false, onPressed: () => _setEdit(null)),
            CaButton('Done', expand: false, onPressed: _saveEdit),
          ]),
        ),
      ReorderableListView(
        key: _editTop,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
        onReorderItem: (a, to) => setState(() {
          final k = order[a];
          final l = [...order]..removeAt(a)..insert(to, k);
          _edit = [...l, ..._edit!.where((x) => !l.contains(x))];
        }),
        children: [
          for (final (i, k) in order.indexed)
            Padding(
              key: ValueKey(k),
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.accent, width: 1.5)),
                padding: const EdgeInsets.all(4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Padding(padding: EdgeInsets.all(8), child: AppIcon(AppIcons.drag, size: 18, color: AppColors.muted)),
                      ),
                    ),
                    Expanded(child: Text(_cardName(k), style: AppText.s(13, W.w7, color: AppColors.text2))),
                    CaIconBtn(AppIcons.close, tooltip: 'Remove ${homeCards[k]}', onTap: () => setState(() => _edit!.remove(k))),
                  ]),
                  IgnorePointer(child: Opacity(opacity: .75, child: _card(k, d, web: web, editing: true) ?? const SizedBox.shrink())),
                ]),
              ),
            ),
        ],
      ),
      // Check-ins is the one card that stays: removed or not, it shows while a check-in is due (Probid 17 Nov)
      if (d.checkin != null)
        ChNote(
          icon: AppIcons.info,
          bg: AppColors.amberBg,
          fg: AppColors.amberText,
          child: Text(
            _edit!.contains('checkin')
                ? 'Check-ins is a default card. Even if you remove it, it comes back on top while a check-in is due, and stays for the day once you send it.'
                : 'Check-ins is a default card. It comes back on top while a check-in is due, and stays for the day once you send it.',
            style: AppText.s(12.5, W.w6, color: AppColors.amberText),
          ),
        ),
      CaButton('Add card', kind: CaBtnKind.out, icon: AppIcons.plus, onPressed: () => _addCard(all)),
    ]);
  }

  // ─────────────────────────────── Check-in, Progress summary, Weekly adherence, Rest timer (D-87)

  /// Home Check-ins card (Probid 2026-11-04): up to three rows, Onboarding (only while setup is not finished),
  /// Daily and Weekly. The action sits on the left of each row; a finished row shows a done tick instead.
  Widget _checkinCard(HomeData d) {
    final ci = d.checkin!;
    final ob = ci.onboarding, wk = ci.weekly;
    final rows = <Widget>[];
    if (ob != null && ob['complete'] == true) {
      // sent today: the answers can still be changed until the day ends (Probid 30 Nov)
      rows.add(_ciRow(title: 'Onboarding', sub: 'Sent today · you can edit it until tonight', done: true, onTap: () => context.go('/setup/done')));
    } else if (ob != null) {
      final n = (ob['filled'] as num?)?.toInt() ?? 0, t = (ob['total'] as num?)?.toInt() ?? 0;
      rows.add(_ciRow(
        title: 'Onboarding',
        sub: '$n of $t filled',
        action: n > 0 ? 'Continue' : 'Fill now',
        onTap: () => context.go('/setup'),
      ));
    }
    // Yesterday's daily still open until tonight and not sent: its own row above today's (Probid 22 Dec).
    final py = ci.pendingYesterday;
    if (ci.form.isNotEmpty && py != null) {
      rows.add(_ciRow(
        title: 'Yesterday\'s check-in',
        sub: 'Open until tonight · ${ci.questions} question${ci.questions == 1 ? '' : 's'}',
        action: 'Fill now',
        onTap: () => context.go('/checkins/daily?from=home&day=${DateFormat('yyyy-MM-dd').format(py)}'),
      ));
    }
    if (ci.form.isNotEmpty) {
      rows.add(ci.sent
          ? _ciRow(title: 'Daily check-in', sub: 'Sent${ci.at == null ? '' : ' · ${clock(ci.at!)}'}', done: true, onTap: () => context.go('/checkins?from=home'))
          : _ciRow(
              title: ci.yesterday ? 'Yesterday\'s check-in' : 'Daily check-in',
              sub: ci.yesterday ? 'Still open until tonight · ${ci.questions} questions' : '${ci.questions} question${ci.questions == 1 ? '' : 's'} · today',
              action: 'Fill now',
              onTap: () => context.go('/checkins/daily?from=home'),
            ));
    }
    if (wk != null) {
      final due = DateTime.tryParse('${wk['due']}') ?? DateTime.now();
      final open = wk['open'] == true, sent = wk['sent'] == true;
      final dayTxt = DateFormat('EEE, d MMM').format(due);
      rows.add(sent
          ? _ciRow(title: 'Weekly check-in', sub: 'Sent · due $dayTxt', done: true, onTap: () => context.go('/checkins?from=home'))
          : open
          ? _ciRow(
              title: 'Weekly check-in',
              sub: wk['late'] == true ? 'Was due $dayTxt · fill this' : (wk['started'] == false ? 'Due $dayTxt · you can fill it now' : 'Due today'),
              action: 'Fill now',
              onTap: () => context.go('/checkins/weekly'),
            )
          // Not its day: when it opens instead of the button (Probid 29 Dec: only on its open days).
          : _ciRow(title: 'Weekly check-in', sub: 'Opens $dayTxt', onTap: () => context.go('/checkins?from=home')));
    }
    // Header like every Home card: icon, title and a line on what is left (Probid 2026-11-04).
    final c0 = d.checkin!;
    final w0 = c0.weekly;
    final left = (c0.onboarding != null && c0.onboarding!['complete'] != true ? 1 : 0) + (c0.form.isNotEmpty && !c0.sent ? 1 : 0) + (c0.form.isNotEmpty && c0.pendingYesterday != null ? 1 : 0) +
        (w0 != null && w0['open'] == true && w0['started'] != false && w0['sent'] != true ? 1 : 0);
    return ChCard(gap: 0, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: ChHead(
          lead: const ChIcon(AppIcons.clipboard, tone: ChTone.amber),
          title: 'Check-ins',
          sub: left == 0 ? 'All done for now' : '$left to fill · ${d.coachFirst} reads them',
        ),
      ),
      // removed in Edit home but shown because one is due: say why it is here
      if (!d.layout.contains('checkin') && d.checkinPending)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('Default card · shows while a check-in is due', style: AppText.s(12, W.w5, color: AppColors.muted)),
        ),
      for (final (i, r) in rows.indexed)
        Container(
          decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.line))),
          child: r,
        ),
    ]);
  }

  Widget _ciRow({required String title, required String sub, String? action, bool done = false, required VoidCallback onTap}) {
    final lead = done
        ? Container(
            width: 88,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
              AppIcon(AppIcons.check, size: 13, color: AppColors.okText, stroke: 2.4),
              Text('Done', style: AppText.s(12, W.w7, color: AppColors.okText)),
            ]),
          )
        : action != null
        ? SizedBox(width: 88, child: CaButton(action, small: true, onPressed: onTap))
        : Container(
            width: 88,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.sub, borderRadius: BorderRadius.circular(99)),
            child: AppIcon(AppIcons.calendarAlt, size: 14, color: AppColors.muted),
          );
    return Hover(
      onTap: action == null ? onTap : null,
      builder: (_, h, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        // Text on the left, the button / Done / date chip on the right (Probid 2026-11-04).
        child: Row(spacing: 12, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text(title, style: AppText.s(14, W.w7)),
              Text(sub, style: AppText.s(12.5, W.w4, color: AppColors.muted)),
            ]),
          ),
          lead,
        ]),
      ),
    );
  }

  String _sign(num v, String unit) => '${v > 0 ? '+' : v < 0 ? '−' : '±'}${_one(v.abs().toDouble())}$unit';
  String _one(double v) {
    final r = (v * 10).round() / 10;
    return r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
  }

  /// kg → the client's unit (D-105), then [_one].
  String _w(double kg) => _one(U.wOf(kg));
  String _wSign(double kg) => _sign(U.wOf(kg), ' ${U.w}');
  double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  String _since(dynamic v) => v == null ? 'start' : DateFormat('d MMM').format(DateTime.parse('$v'));

  int _ptab = 0;

  /// Progress card (D-87): tabs Weight · Body fat · Muscle · Strength, each since the start, with where it comes from.
  Widget _progressCard(HomeData d) {
    const tabs = ['Weight', 'Body fat', 'Muscle', 'Strength'];
    Widget big(String v, String? change, bool? good) => Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, spacing: 8, children: [
          Text(v, style: AppText.s(28, W.w8, ls: -0.5)),
          if (change != null)
            Flexible(child: Text(change, style: AppText.s(13, W.w7, color: good == null ? AppColors.muted : (good ? AppColors.okText : AppColors.badText)))),
        ]);
    Widget line(String t) => Text(t, style: AppText.s(13, W.w4, color: AppColors.text2));
    Widget from(String t) => Text(t, style: AppText.s(11.5, W.w4, color: AppColors.muted));
    bool? good(double ch, {required bool up}) => ch == 0 ? null : (ch > 0) == up;

    final List<Widget> body;
    switch (_ptab) {
      case 0:
        final w = d.summary('weight');
        if (w == null) {
          body = [line('No weigh-in yet'), from('Log your weight in the daily check-in or Progress')];
        } else {
          final now = _d(w['now']), start = w['start'] == null ? null : _d(w['start']), goal = w['goal'] == null ? null : _d(w['goal']);
          final ch = w['change'] == null ? null : _d(w['change']);
          final down = goal == null || start == null || goal < start;
          body = [
            big('${_w(now)} ${U.w}', ch == null ? null : '${_wSign(ch)} since start', ch == null ? null : good(ch, up: !down)),
            if (start != null) line('Start ${_w(start)} ${U.w}${goal == null ? '' : ' · Goal ${_w(goal)} ${U.w} · ${_w((now - goal).abs())} ${U.w} to go'}'),
            from('From your weigh-ins (check-ins and Progress)'),
          ];
        }
      case 1:
        final f = d.summary('body_fat');
        if (f == null) {
          body = [line('Not measured yet'), from('Log body fat in Progress → Measurements')];
        } else {
          final ch = _d(f['change']);
          body = [
            big('${_one(_d(f['now']))}%', '${_sign(ch, '%')} since ${_since(f['since'])}', good(ch, up: false)),
            line('Start ${_one(_d(f['start']))}%${f['fat_kg'] == null ? '' : ' · Fat mass ${_w(_d(f['fat_kg']))} ${U.w}${f['fat_kg_change'] == null ? '' : ' (${_wSign(_d(f['fat_kg_change']))})'}'}'),
            from('From your body measurements; fat mass = weight × body fat %'),
          ];
        }
      case 2:
        final m = d.summary('muscle');
        if (m == null) {
          body = [line('Not measured yet'), from('Needs muscle mass or body fat in Progress → Measurements')];
        } else {
          final ch = _d(m['change']);
          final est = m['estimated'] == true;
          body = [
            big('${_w(_d(m['now']))} ${U.w}', '${_wSign(ch)} since ${_since(m['since'])}', good(ch, up: true)),
            line('${est ? 'Lean mass' : 'Muscle mass'} · start ${_w(_d(m['start']))} ${U.w}'),
            from(est ? 'Worked out from weight and body fat (lean mass = weight − fat). Log muscle mass for the exact number.' : 'From your muscle mass measurements'),
          ];
        }
      default:
        final s = d.summary('strength');
        if (s == null) {
          body = [line('Shows after 2 workouts with weights'), from('From the sets you log in your workouts')];
        } else {
          final pct = _d(s['pct']);
          final lifts = [for (final l in (s['lifts'] as List? ?? const [])) (l as Map).cast<String, dynamic>()];
          body = [
            big(_sign(pct, '%'), 'overall since your first workout, ${_since(s['since'])}', good(pct, up: true)),
            line('Average of ${s['exercises']} exercise${s['exercises'] == 1 ? '' : 's'}'),
            for (final l in lifts.take(3))
              Row(spacing: 8, children: [
                Expanded(child: CutText('${l['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w6))),
                Text('${_w(_d(l['start']))} → ${_w(_d(l['now']))} ${U.w}', style: AppText.s(12.5, W.w4, color: AppColors.text2)),
                SizedBox(width: 56, child: Text(_sign(_d(l['pct']), '%'), textAlign: TextAlign.right, style: AppText.s(12.5, W.w7, color: _d(l['pct']) > 0 ? AppColors.okText : AppColors.muted))),
              ]),
            from('Best estimated 1-rep max (Epley) of the first day vs the latest day, each exercise lifted on 2+ days'),
          ];
        }
    }
    return ChCard(children: [
      ChHead(
        lead: const ChIcon(AppIcons.trendUp, tone: ChTone.blue),
        title: 'Progress',
        sub: 'Since your start date',
        action: chSm('Open', () => context.go('/progress')),
      ),
      PxTabs(labels: tabs, index: _ptab, fit: false, onPick: (i) => setState(() => _ptab = i)),
      Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: body),
    ]);
  }

  Widget _adherenceCard(HomeData d) {
    final a = d.adherence;
    final pct = a.pct;
    Color tone(double r) => r >= .8 ? AppColors.okSolid : (r >= .5 ? AppColors.amberSolid : AppColors.badText);
    return ChCard(children: [
      ChHead(lead: const ChIcon(AppIcons.checkCircle, tone: ChTone.green), title: 'Weekly adherence', sub: 'Your plan this week, Monday to now'),
      if (pct == null)
        Text('Nothing planned yet this week. Your coach adds workouts, meals and habits.', style: AppText.s(13, W.w5, color: AppColors.muted))
      else ...[
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, spacing: 8, children: [
          Text('$pct%', style: AppText.s(28, W.w8, ls: -0.5, color: tone(pct / 100))),
          Flexible(child: Text('${a.done} of ${a.planned} done so far', style: AppText.s(13, W.w6, color: AppColors.muted))),
        ]),
        ChBar(pct / 100, color: tone(pct / 100)),
        // one line per part, so she sees where she is behind
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 7, children: [
          // only what the coach planned: a part with nothing planned (0/0) is left out (Probid 2026-11-04)
          for (final p in a.parts.where((p) => p.planned > 0))
            Row(spacing: 10, children: [
              SizedBox(width: 88, child: Text(p.label, style: AppText.s(12.5, W.w6, color: AppColors.text2))),
              Expanded(child: ChBar(p.planned == 0 ? 0 : p.done / p.planned, color: tone(p.planned == 0 ? 0 : p.done / p.planned), height: 5)),
              SizedBox(width: 44, child: Text('${p.done}/${p.planned}', textAlign: TextAlign.right, style: AppText.s(12.5, W.w7, tabular: true))),
            ]),
        ]),
        Text('Today counts what is already due: a meal once its time has passed, a workout or habit once it is done.',
            style: AppText.s(11.5, W.w4, color: AppColors.muted)),
      ],
    ]);
  }

  /// Web only: shows while a rest runs in the workout (it hides when the rest is over).
  Widget _liveRest() => ValueListenableBuilder(
        valueListenable: WorkoutController.liveRest,
        builder: (_, r, _) => r == null ? const SizedBox.shrink() : _RestTicker(ends: r.ends, builder: (left) => left <= 0 ? const SizedBox.shrink() : _restCard((left, r.next, r.route))),
      );

  Widget _restCard((int, String, String)? r) => ChCard(children: [
        ChHead(
          lead: const ChIcon(AppIcons.clock, tone: ChTone.blue),
          title: 'Rest timer',
          sub: r == null ? 'Shows while a rest is running' : 'Next: ${r.$2}',
          action: r == null ? null : chSm('Back to workout', () => context.go(r.$3)),
        ),
        if (r != null) Text('${r.$1 ~/ 60}:${(r.$1 % 60).toString().padLeft(2, '0')}', style: AppText.s(30, W.w8, ls: -0.6)),
      ]);

  Widget _web(HomeData d) => CaWeb(
        web: true,
        child: RefreshIndicator(
          onRefresh: c.load,
          color: AppColors.accent,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(32, 32, 32, 72),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: LayoutBuilder(builder: (context, box) {
                  if (_edit != null) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: [
                      _top(d, web: true),
                      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: _editor(d, web: true))),
                    ]);
                  }
                  // The layout cards alternate between the two columns, in the client's order.
                  final cards = [for (final k in d.shownLayout) ?_held(_card(k, d, web: true), d)];
                  final left = [
                    _week(d, web: true),
                    for (final (i, w) in cards.indexed) if (i.isEven) w,
                  ];
                  final right = [
                    for (final (i, w) in cards.indexed) if (i.isOdd) w,
                              ?_coach(d),
                  ];
                  final two = box.maxWidth >= 680;
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: [
                    _top(d, web: true),
                    if (two)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 20, children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: left)),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: right)),
                      ])
                    else
                      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
                        _week(d, web: true),
                        ...cards,
                        ...right.skip(cards.length ~/ 2),
                      ]),
                  ]);
                }),
              ),
            ),
          ),
        ),
      );

  // ─────────────────────────────── Top: date, Hey <name>, bell, avatar

  Widget _top(HomeData d, {required bool web}) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(spacing: 8, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text('${dayShort(d.date)}${d.week != null && d.weeks != null ? ' · Week ${d.week} of ${d.weeks}' : ''}',
                  style: AppText.s(12.5, W.w6, color: AppColors.muted)),
              Text('Hey ${d.firstName}', style: AppText.s(web ? 30 : 26, W.w8, ls: web ? -0.3 : -0.26)),
            ]),
          ),
          UnreadCount(fallback: d.unread, builder: (bell, n) => ChBell(count: n, onTap: () => web ? _notesMenu(bell) : context.go('/more/notifications?from=home'))),
        ]),
      );

  /// Web: the bell opens a 360 wide panel under it (`.cw-notes`), not a sheet.
  Future<void> _notesMenu(BuildContext anchor) async {
    final box = anchor.findRenderObject() as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final at = box.localToGlobal(Offset.zero, ancestor: overlay);
    final right = overlay.size.width - at.dx - box.size.width;
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Notifications',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 90),
      transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (ctx, _, _) => Stack(children: [
        Positioned(
          right: right,
          top: at.dy + 46,
          width: 360,
          child: Material(
            color: Colors.transparent,
            child: ListenableBuilder(
              listenable: c,
              builder: (ctx, _) {
                final d = c.data!;
                return Container(
                  padding: const EdgeInsets.all(6),
                  constraints: BoxConstraints(maxHeight: overlay.size.height - at.dy - 70),
                  decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line), boxShadow: AppShadows.menu),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SizedBox(
                      height: 38,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                        child: Row(children: [
                          Expanded(child: Text('Notifications', style: AppText.s(14, W.w7))),
                          if (d.unread > 0)
                            CaLink('Mark all read', size: 12.5, weight: W.w6, onTap: () {
                              Navigator.of(ctx).pop();
                              c.readAll();
                              showToast(context, 'All notifications read', kind: ToastKind.ok);
                            }),
                        ]),
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                        child: d.notices.isEmpty
                            ? Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text('No notifications yet.', textAlign: TextAlign.center, style: AppText.s(13, W.w5, color: AppColors.muted)))
                            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                for (final (i, n) in d.notices.indexed)
                                  NoticeRow(n, first: i == 0, onTap: () => openNotice(ctx, context, c, n)),
                              ]),
                      ),
                    ),
                  ]),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }

  // ─────────────────────────────── Week strip

  Widget _week(HomeData d, {required bool web}) => LayoutBuilder(builder: (context, box) {
        // The web strip puts letter, date and mark in one line; a narrow column falls back to the phone's stacked days.
        return _weekStrip(d, web: web && (box.maxWidth - 12) / 7 >= 62);
      });

  Widget _dial(HomeData d) {
    final sel = _day ?? d.todayIndex;
    return WeekDial(
      days: [
        for (final day in d.strip)
          DialDay(day.date, done: (day.date.isBefore(d.date) || day.today) && day.done, dashed: day.rest, today: day.today, label: dayShort(day.date)),
      ],
      selected: sel,
      onTap: (i) => setState(() => _day = i),
    );
  }

  Widget _weekStrip(HomeData d, {required bool web}) {
    final sel = _day ?? d.todayIndex;
    return Container(
      padding: EdgeInsets.all(web ? 6 : 8),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Row(spacing: 4, children: [
        for (final (i, day) in d.strip.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == sel,
              label: dayShort(day.date),
              child: Hover(
                onTap: () => setState(() => _day = i),
                builder: (_, h, _) {
                  final on = i == sel;
                  final past = day.date.isBefore(d.date);
                  final letter = Text(const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][day.date.weekday - 1],
                      style: AppText.s(web ? 12 : 11, W.w6, color: on ? AppColors.daySubOn : AppColors.muted));
                  final num = Text('${day.date.day}', style: AppText.s(web ? 14 : 15, W.w8, color: on ? AppColors.onInk : AppColors.text));
                  final mark = _dayMark(today: day.today, done: past && day.done || day.today && day.done, rest: day.rest);
                  return Container(
                    padding: web ? const EdgeInsets.symmetric(vertical: 7) : const EdgeInsets.fromLTRB(0, 7, 0, 6),
                    decoration: BoxDecoration(color: on ? AppColors.text : (h ? AppColors.outlineHover : null), borderRadius: BorderRadius.circular(10)),
                    child: web
                        ? Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [letter, num, mark])
                        : Column(spacing: 3, children: [letter, num, mark]),
                  );
                },
              ),
            ),
          ),
      ]),
    );
  }

  Widget _dayMark({required bool today, required bool done, required bool rest}) {
    if (today) {
      return Container(width: 16, height: 16, decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle, border: Border.all(color: AppColors.accent, width: 2)));
    }
    if (rest) return const DashedCircle();
    return Container(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: done ? AppColors.okSolid : AppColors.dayOff, shape: BoxShape.circle),
      child: done ? const AppIcon(AppIcons.check, size: 11, color: AppColors.onAccent, stroke: 2.6) : null,
    );
  }

  // ─────────────────────────────── Workout card

  Widget _workout(HomeData d) {
    if (d.strip.isEmpty) {
      return ChCard(children: [
        ChHead(lead: const ChIcon(AppIcons.dumbbell, tone: ChTone.green), title: 'Workout', sub: 'Your coach is setting up your plan'),
      ]);
    }
    final sel = _day ?? d.todayIndex;
    final day = d.strip[sel < 0 ? 0 : sel];
    final today = day.today, past = day.date.isBefore(d.date);
    final s = d.session;
    final sessionHere = s != null && DateUtils.isSameDay(s.start, day.date);
    final n = day.exercises.length;
    final kids = <Widget>[];

    // Hero
    final (colors, label, icon) = day.noPlan
        // no grey behind a day with no plan (Probid 10 Dec): plain white
        ? ([AppColors.white, AppColors.white], 'No plan', AppIcons.calendarAlt)
        : day.rest
        ? (AppColors.heroRest, 'Rest day', AppIcons.moon)
        : day.restWork
        ? (AppColors.heroRest, 'Rest day workout', AppIcons.moon)
        : (day.cardio ? AppColors.heroBlue : AppColors.heroGreen, today ? 'Today’s workout' : (past ? 'Workout' : 'Coming workout'), day.cardio ? AppIcons.run : AppIcons.dumbbell);
    final tags = day.noPlan
        ? <String>[]
        : day.rest
        ? ['No workout', 'Walk', 'Stretch']
        : [day.cardio ? 'Cardio' : 'Strength', n == 1 ? '1 exercise' : '$n exercises', '${day.minutes} min'];
    kids.add(Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
        Row(children: [
          AppIcon(icon, size: 15, color: AppColors.text2),
          const SizedBox(width: 6),
          Expanded(child: Text(label.toUpperCase(), style: AppText.s(11.5, W.w8, color: AppColors.text2, ls: .575))),
          if (!day.noPlan) Text(dayShort(day.date), style: AppText.s(12.5, W.w7, color: AppColors.muted)), // no date with no plan (Probid 10 Dec)
        ]),
        Text(
            day.noPlan
                // a plan is assigned but starts later: say when, never "not assigned" (Probid 19 Dec)
                ? (d.packageStarts == null ? 'No current plan' : 'Your plan starts from ${dayShort(d.packageStarts!.starts)}')
                : (day.rest ? 'Rest and recover' : day.name),
            style: AppText.s(22, W.w8, ls: -0.22)),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in tags)
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(color: AppColors.white.withValues(alpha: .85), borderRadius: BorderRadius.circular(7), border: Border.all(color: AppColors.line)),
              child: Center(widthFactor: 1, child: Text(t, style: AppText.s(12, W.w7, color: AppColors.text2))),
            ),
        ]),
      ]),
    ));

    final body = <Widget>[];
    // One button (D-87): Continue once a workout has started, else Start opens the logger on today's workout. As wide
    // as its text, on the right (Probid 18 Nov).
    final going = day.inProgress || day.exercisesDone > 0;
    final Widget? startBtn = !(today && !day.rest) || (day.done && !day.rest)
        ? null
        : CaButton(going ? 'Continue workout' : 'Start workout', icon: AppIcons.play, small: true, expand: false,
            onPressed: () => openWorkout(context, going ? '' : '?start=${d.dayId ?? ''}'));
    var btnPlaced = false;
    // C18 (Probid): the day's exercises right on the card (first 3, numbered), "+ N more" opens them all; a started
    // workout shows how far it is.
    if (!day.rest && n > 0) {
      final going = today && !day.done && (day.inProgress || day.exercisesDone > 0);
      if (going) {
        body.add(Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 5, children: [
            Row(children: [
              Expanded(child: Text('In progress', style: AppText.s(12.5, W.w7, color: AppColors.accentText))),
              Text('${day.exercisesDone} of $n exercises', style: AppText.s(12.5, W.w7, tabular: true)),
            ]),
            ChBar(day.exercisesDone / n, color: AppColors.accent, height: 6),
          ]),
        ));
      }
      btnPlaced = startBtn != null;
      body.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, e) in day.exercises.take(3).indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.line))),
              child: Row(spacing: 10, children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: going && i < day.exercisesDone ? AppColors.okSolid : AppColors.sub,
                    shape: BoxShape.circle,
                  ),
                  child: going && i < day.exercisesDone
                      ? const AppIcon(AppIcons.check, size: 13, color: AppColors.onAccent, stroke: 2.6)
                      : Text('${i + 1}', style: AppText.s(11.5, W.w8, color: AppColors.text2)),
                ),
                Expanded(child: CutText(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w7))),
                Flexible(fit: FlexFit.tight, child: CutText(e.line, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: AppText.s(12, W.w5, color: AppColors.muted))),
              ]),
            ),
          // See all on the left (top), Start / Continue on the right of the same row: no empty space left of and
          // above the button (Probid 18 Nov)
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
            padding: EdgeInsets.only(top: startBtn == null ? 0 : 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Hover(
                // See all opens the Train page on that day (Probid 2026-11-03)
                onTap: () => context.go(today ? '/train' : '/train?date=${DateFormat('yyyy-MM-dd').format(day.date)}'),
                builder: (_, h, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                    Text('See all in Train', style: AppText.s(12.5, W.w7, color: h ? AppColors.accent : AppColors.accentText)),
                    AppIcon(AppIcons.chevronRight, size: 14, color: AppColors.accentText),
                  ]),
                ),
              ),
              const Spacer(),
              ?startBtn,
            ]),
          ),
        ]),
      ));
    }
    if (day.noPlan) {
      // Probid 19 Dec: no extra words (no package name, no "Assigned by"); the title says when, the button opens
      // My package. With nothing assigned the title alone ("No current plan").
      if (d.packageStarts != null) {
        body.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 2),
          child: CaButton('My package', kind: CaBtnKind.out, expand: true, icon: AppIcons.archive, onPressed: () => context.go('/package')),
        ));
      }
    } else if (day.rest) {
      body.add(Padding(
        padding: const EdgeInsets.only(top: 10),
        child: const RestNote(),
      ));
    }
    if (sessionHere) {
      body.add(Padding(
        padding: const EdgeInsets.only(top: 10),
        child: ChNote(
          icon: AppIcons.calendarAlt,
          bg: AppColors.accentSoft,
          fg: AppColors.sessText,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Session with '),
              TextSpan(text: s.coach, style: const TextStyle(fontWeight: W.w7)),
              TextSpan(text: ' · ${clock(s.start)} · ${s.isCall ? 'Video call' : s.place}'),
            ]),
            style: AppText.s(13, W.w4, color: AppColors.sessText),
          ),
        ),
      ));
    }
    if (!day.rest && day.done && (past || today)) {
      body.add(Padding(
        padding: const EdgeInsets.only(top: 10),
        child: ChNote(icon: AppIcons.checkCircle, bg: AppColors.okBg, fg: AppColors.okText, child: Text(day.doneLine, style: AppText.s(13, W.w7, color: AppColors.okText))),
      ));
    } else if (startBtn != null && !btnPlaced) {
      // no exercise list (so no See all row): the button on its own row, on the right
      body.add(Padding(padding: const EdgeInsets.only(top: 12), child: Align(alignment: Alignment.centerRight, child: startBtn)));
    }
    // The border is drawn on top (foregroundDecoration), so the tinted header stays inside the rounded corners
    // instead of covering them (Probid 2026-11-04).
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14)),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ...kids,
        if (body.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body)),
      ]),
    );
  }

  // ─────────────────────────────── Water

  /// Water (card and habit row): the same sheet as the Food page, the day's total (Probid 2026-11-03).
  void _logWater() {
    final d = c.data!;
    showWaterSheet(context, when: 'today', goal: d.waterGoal, current: d.waterMl, save: c.setWater);
  }

  // The same card as the Food page (one shared widget); no water habit = "not assigned".
  Widget _waterCard(HomeData d) => WaterCard(
        assigned: d.habits.any((h) => h.isWater),
        ml: d.waterMl,
        goal: d.waterGoal,
        onLog: _logWater,
        onHistory: () => context.go('/food/water?from=home'),
      );

  // ─────────────────────────────── Food

  Widget _food(HomeData d) {
    final t = d.target ?? const [0, 0, 0, 0];
    final e = d.eaten;
    final next = upNextMeal(d.meals);
    final hasPlan = d.target != null && t[0] > 0;
    return ChCard(children: [
      ChHead(
        lead: const ChIcon(AppIcons.food, tone: ChTone.green),
        title: 'Food',
        sub: hasPlan
            ? '${inNum(t[0])} kcal plan${d.goal.isEmpty ? '' : ' · ${d.goal}'}'
            : (d.packageStarts == null ? 'No meal plan yet' : 'Your plan starts from ${dayShort(d.packageStarts!.starts)}'),
        action: chSm('See all', () => context.go('/food')),
      ),
      Row(spacing: 16, children: [
        ChRing(ratio: t[0] > 0 ? e[0] / t[0] : 0, value: inNum((t[0] - e[0]).clamp(0, 99999)), label: 'kcal left'),
        Expanded(
          child: Column(spacing: 9, children: [
            for (final (i, (name, color)) in [('Protein', AppColors.accent), ('Carbs', AppColors.carbs), ('Fat', AppColors.fat)].indexed)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(name, style: AppText.s(12.5, W.w6, color: AppColors.muted))),
                  Text('${e[i + 1].round()} / ${t[i + 1].round()} g', style: AppText.s(12.5, W.w7)),
                ]),
                const SizedBox(height: 4),
                ChBar(t[i + 1] > 0 ? e[i + 1] / t[i + 1] : 0, color: color),
              ]),
          ]),
        ),
      ]),
      if (next != null) _upNext(d, next)
      else if (d.meals.isNotEmpty)
        ChNote(icon: AppIcons.checkCircle, bg: AppColors.okBg, fg: AppColors.okText, child: Text('All meals logged for today', style: AppText.s(13.5, W.w7, color: AppColors.okText))),
    ]);
  }

  /// "Up next" (C17, Probid): the meal, its time (or when it opens), its foods and macros, today's meals as dots,
  /// and Ate it, which opens the Food page on that meal (no logging from Home).
  Widget _upNext(HomeData d, HomeMeal m) {
    final logged = d.meals.where((x) => x.eaten).length;
    void go() => context.go('/food?meal=${m.id}');
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(color: AppColors.nextBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        Row(spacing: 8, children: [
          Text('UP NEXT', style: AppText.s(11, W.w8, color: AppColors.accentText, ls: .55)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
              AppIcon(AppIcons.clock, size: 12, color: AppColors.accentText),
              Text(mealTime(m.time), style: AppText.s(11.5, W.w7, color: AppColors.accentText)),
            ]),
          ),
        ]),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, spacing: 8, children: [
          Expanded(child: CutText(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(16, W.w8))),
          Text('${inNum(m.kcal)} kcal', style: AppText.s(14, W.w8)),
        ]),
        if (m.foods.isNotEmpty) Text(m.foods, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w5, color: AppColors.text2, h: 1.35)),
        Text('${m.protein.round()} g protein · ${m.carbs.round()} g carbs · ${m.fat.round()} g fat', style: AppText.s(12, W.w5, color: AppColors.muted)),
        const SizedBox(height: 2),
        Row(spacing: 10, children: [
          // today's meals: green = logged, blue = this one, grey = still to come
          Expanded(
            child: Row(spacing: 6, children: [
              for (final x in d.meals)
                AppTooltip(
                  message: '${x.name}${x.eaten ? ' · logged' : x.pill == 'skipped' ? ' · skipped' : ''}',
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: x.eaten ? AppColors.okSolid : (x.id == m.id ? AppColors.accent : AppColors.line2),
                    ),
                  ),
                ),
              Flexible(child: Text('$logged of ${d.meals.length} logged', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(11.5, W.w6, color: AppColors.muted))),
            ]),
          ),
          chSm('Ate it', go, icon: AppIcons.check, kind: CaBtnKind.dark),
        ]),
      ]),
    );
  }

  // ─────────────────────────────── Habits

  Widget _habits(HomeData d) {
    final hs = d.habits;
    final met = hs.where((h) => h.ratio >= 1).length;
    return ChCard(children: [
      ChHead(
        lead: const ChIcon(AppIcons.target, tone: ChTone.amber),
        title: 'Habits',
        sub: hs.isEmpty ? 'No habits yet' : '$met of ${hs.length} done today',
        action: chSm('See all', () => context.go('/habits')),
      ),
      if (hs.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final h in hs) _habitRow(d, h),
        ]),
      if (d.soon.isNotEmpty)
        Row(spacing: 8, children: [
          AppIcon(AppIcons.clock, size: 14, color: AppColors.muted),
          Expanded(child: Text('${d.soon.first.name} starts on ${dayShort(d.soon.first.starts)}', style: AppText.s(12.5, W.w4, color: AppColors.muted))),
        ]),
    ]);
  }

  Widget _habitRow(HomeData d, HomeHabit h) {
    final (icon, tone) = switch (h.icon) {
      'steps' => (AppIcons.steps, ChTone.green),
      'water' => (AppIcons.water, ChTone.warm),
      'sleep' => (AppIcons.moon, ChTone.purple),
      'food' => (AppIcons.food, ChTone.green),
      'timer' => (AppIcons.clock, ChTone.blue),
      'sun' => (AppIcons.sun, ChTone.amber),
      _ => (AppIcons.target, ChTone.amber),
    };
    final met = h.ratio >= 1;
    final unit = h.unit.isEmpty ? '' : ' ${h.unit}';
    final (String line, String btn, VoidCallback tap) = h.isWater
        ? ('${litres(d.waterMl)} of ${litres(h.unit == 'ml' ? h.target : h.target * 250)} today', 'Log water', _logWater)
        : h.isSleep
            ? ('Last night ${hoursMin(h.value)}', 'Change', () => showSleepSheet(context, c, h))
            : h.counter
                ? ('${inNum(h.value)} of ${inNum(h.target)}$unit', h.icon == 'steps' ? 'Add steps' : 'Add', () => showCounterSheet(context, c, h))
                : (h.done ? 'Done today' : 'Not done yet', h.done ? 'Undo' : 'Done', () => _tick(h));
    return ChRow(vertical: 11, children: [
      ChIcon(icon, tone: tone),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
          Row(spacing: 8, children: [
            Flexible(child: CutText(h.name, style: AppText.s(14, W.w7), overflow: TextOverflow.ellipsis)),
            if (met) const ChOk('Done', icon: true),
          ]),
          Text(line, style: AppText.s(12, W.w4, color: AppColors.muted)),
          Padding(padding: const EdgeInsets.only(top: 3), child: ChBar(h.ratio, color: met ? AppColors.okSolid : AppColors.amberSolid, height: 5)),
        ]),
      ),
      chSm(btn, tap),
    ]);
  }

  /// A tick habit asks Yes / No first (C15, Probid), both ways.
  Future<void> _tick(HomeHabit h) async {
    final was = h.done;
    final ok = await confirmAction(context,
        title: was ? 'Mark ${h.name} as not done?' : 'Did you do ${h.name} today?',
        body: was ? 'It goes back to Not done yet for today.' : 'It is marked done for today. Your coach sees it.',
        confirm: was ? 'Yes, not done' : 'Yes, done',
        cancel: 'No',
        icon: was ? AppIcons.close : AppIcons.check);
    if (!ok || !mounted) return;
    c.setHabit(h, done: !was);
    if (!was) showToast(context, '${h.name} done', sub: 'Nice, keep it going', kind: ToastKind.ok, action: 'Undo', onAction: () => c.setHabit(h, done: false));
  }

  /// Supplements ask the same way (C16).
  Future<void> _take(HomeSupplement s) async {
    final was = s.taken;
    final ok = await confirmAction(context,
        title: was ? 'Mark ${s.name} as not taken?' : 'Did you take ${s.name}?',
        body: s.line,
        confirm: was ? 'Yes, not taken' : 'Yes, taken',
        cancel: 'No',
        icon: was ? AppIcons.close : AppIcons.pill);
    if (!ok || !mounted) return;
    c.setSupplement(s, !was);
    if (!was) showToast(context, '${s.name} taken', sub: s.line, kind: ToastKind.ok, action: 'Undo', onAction: () => c.setSupplement(s, false));
  }

  // ─────────────────────────────── Supplements

  List<HomeSupplement> _dueSupps(HomeData d) => d.supplements.where((s) => s.due).toList();

  Widget _supps(HomeData d) {
    final list = _dueSupps(d);
    final taken = list.where((s) => s.taken).length;
    return ChCard(children: [
      ChHead(
        lead: const ChIcon(AppIcons.pill, tone: ChTone.purple),
        title: 'Supplements',
        sub: '$taken of ${list.length} taken',
        action: chSm('See all', () => context.go('/habits')),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final s in list)
          ChRow(vertical: 9, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: s.taken ? AppColors.okSolid : null,
                shape: BoxShape.circle,
                border: Border.all(color: s.taken ? AppColors.okSolid : AppColors.tickRing, width: 1.5),
              ),
              child: s.taken ? const AppIcon(AppIcons.check, size: 14, color: AppColors.onAccent, stroke: 2.6) : null,
            ),
            Expanded(
              child: ChTwoLine(s.name, s.line,
                  titleStyle: AppText.s(14, W.w7, color: s.taken ? AppColors.muted : AppColors.text)
                      .copyWith(decoration: s.taken ? TextDecoration.lineThrough : null, decorationColor: AppColors.strike)),
            ),
            if (s.taken)
              Hover(onTap: () => _take(s), builder: (_, _, _) => const ChOk('Taken'))
            else
              chSm('Take', () => _take(s)),
          ]),
      ]),
    ]);
  }

  // ─────────────────────────────── Coach's last reply

  Widget? _coach(HomeData d) {
    final n = d.note;
    if (n == null) return null;
    final by = (n['by'] as Map?) ?? d.coach ?? const {};
    final at = DateTime.tryParse('${n['at']}')?.toLocal();
    // a message from the coach: avatar, name, when, and the note in a chat bubble (Probid 17 Nov)
    return ChCard(children: [
      Row(spacing: 10, children: [
        ChAvatar('${by['initials'] ?? ''}', green: true),
        Expanded(child: ChTwoLine('${by['full_name'] ?? 'Your coach'}', 'Your trainer${at == null ? '' : ' · ${since(at, ago: true)}'}', size: 15, subSize: 12.5, titleStyle: AppText.s(15, W.w8))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: AppColors.amberBg, borderRadius: BorderRadius.circular(99)),
          child: Text('Note for you', style: AppText.s(11.5, W.w7, color: AppColors.amberText)),
        ),
      ]),
      Container(
        margin: const EdgeInsets.only(left: 46),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
        decoration: BoxDecoration(
          color: AppColors.accentSoft,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(14),
            bottomLeft: Radius.circular(14),
            bottomRight: Radius.circular(14),
          ),
        ),
        child: Text('${n['body']}', style: AppText.s(14.5, W.w5, color: AppColors.sessText, h: 1.45)),
      ),
    ]);
  }

  // ─────────────────────────────── Coming up

  Widget _coming(HomeData d) {
    final today = d.date;
    String when(DateTime t) {
      final diff = DateUtils.dateOnly(t).difference(today).inDays;
      return diff == 0 ? 'Today' : (diff == 1 ? 'Tomorrow' : dayShort(t));
    }

    final rows = <Widget>[];
    for (final (i, u) in d.coming.indexed) {
      final kind = '${u['kind']}';
      final date = DateTime.tryParse('${u['date']}')?.toLocal() ?? today;
      late final AppIconData icon;
      late final ChTone tone;
      late final String sub;
      late final VoidCallback tap;
      switch (kind) {
        case 'session':
          final s = d.session;
          final place = s?.isCall == true ? 'Video call' : '${u['place'] ?? ''}';
          (icon, tone) = (AppIcons.calendarAlt, ChTone.blue);
          sub = '${when(date)}, ${clock(date)}${place.isEmpty ? '' : ' · $place'} · ${u['minutes']} min';
          tap = () => showToast(context, '${u['title']}', sub: '${when(date)} ${clock(date)}${place.isEmpty ? '' : ', $place'}. ${d.coachFirst} can move it if you need.', kind: ToastKind.info);
        case 'checkin':
          final q = u['questions'] ?? 0, p = u['photos'] ?? 0;
          (icon, tone) = (AppIcons.clipboard, ChTone.amber);
          sub = '${dayShort(date)} · $q ${q == 1 ? 'question' : 'questions'}${p == 0 ? '' : ' and $p ${p == 1 ? 'photo' : 'photos'}'}';
          tap = () => context.go('/checkins?from=home');
        default:
          (icon, tone) = (AppIcons.flag, ChTone.gray);
          sub = '${dayShort(date)} · ${d.coachFirst} will set your next plan';
          tap = () => showToast(context, 'Your plan ends on ${date.day} ${dayShort(date).split(' ').last}', sub: '${d.coachFirst} is already planning the next phase', kind: ToastKind.info);
      }
      rows.add(ChRow(first: i == 0, onTap: tap, children: [
        ChIcon(icon, tone: tone),
        Expanded(child: ChTwoLine('${u['title']}', sub)),
        AppIcon(AppIcons.chevronRight, color: AppColors.chevron),
      ]));
    }
    return ChCard(gap: 4, children: [
      ChHead(
        lead: const ChIcon(AppIcons.calendarAlt, tone: ChTone.blue),
        title: 'Coming up',
        sub: rows.isEmpty ? 'Nothing planned yet' : '${rows.length} ${rows.length == 1 ? 'thing' : 'things'} in the next days',
      ),
      if (rows.isEmpty)
        Text('Sessions, check-ins and plan dates show here.', style: AppText.s(12.5, W.w4, color: AppColors.muted))
      else
        Padding(padding: const EdgeInsets.only(top: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)),
    ]);
  }
}


/// Counts down to [ends] once a second (the web Home Rest timer card).
class _RestTicker extends StatefulWidget {
  const _RestTicker({required this.ends, required this.builder});
  final DateTime ends;
  final Widget Function(int left) builder;
  @override
  State<_RestTicker> createState() => _RestTickerState();
}

class _RestTickerState extends State<_RestTicker> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(widget.ends.difference(DateTime.now()).inSeconds);
}

/// A Home card held down: once the long press is recognised it sinks a little and comes back, the phone gives a
/// short buzz, and Edit home is offered. Taps and scrolling do not move it (Probid 2026-11-04).
class _HeldCard extends StatefulWidget {
  const _HeldCard({required this.child, required this.onLongPress, required this.onSecondaryTap});
  final Widget child;
  final VoidCallback onLongPress, onSecondaryTap;
  @override
  State<_HeldCard> createState() => _HeldCardState();
}

class _HeldCardState extends State<_HeldCard> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        // A plain tap or a scroll never moves the card (Probid 2026-11-04): only a completed long press gives the
        // short sink-and-back bounce, with the buzz, as the Edit home bar comes up.
        onLongPressStart: (_) {
          _set(true);
          Future.delayed(const Duration(milliseconds: 140), () => _set(false));
          widget.onLongPress();
        },
        onSecondaryTap: widget.onSecondaryTap,
        child: AnimatedScale(
          scale: _down ? .97 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}
