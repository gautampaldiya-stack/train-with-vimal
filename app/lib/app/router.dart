import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPage;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/icons/app_icons.dart';
import '../core/leave/leave_guard.dart';
import '../core/theme/colors.dart';
import '../core/theme/metrics.dart';
import '../core/theme/motion.dart';
import '../core/widgets/button.dart';
import '../core/widgets/card.dart';
import '../core/widgets/overlays.dart';
import '../features/admin/automations/automation_builder_screen.dart';
import '../features/admin/automations/automation_simple_screen.dart';
import '../features/admin/automations/automations_screen.dart';
import '../features/admin/emails/emails_screen.dart';
import '../features/admin/settings/settings_screen.dart';
import '../features/admin/forms/form_builder_screen.dart';
import '../features/admin/forms/forms_screen.dart';
import '../features/admin/dashboard/admin_dashboard_screen.dart';
import '../features/admin/approvals/approvals_screen.dart';
import '../features/admin/more/admin_more_screen.dart';
import '../features/auth/setup/setup_state.dart';
import '../features/auth/join_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/pending_screen.dart';
import '../features/auth/permissions_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/auth/verify_email_screen.dart';
import '../features/auth/setup/checklist_screen.dart';
import '../features/auth/setup/done_screen.dart';
import '../features/auth/setup/setup_screen.dart';
import '../features/client/package/package_pages.dart';
import '../features/client/checkins/checkins_form.dart';
import '../features/client/checkins/checkins_history.dart';
import '../features/client/checkins/checkins_screen.dart';
import '../features/client/food/food_history.dart';
import '../features/client/food/food_log_screen.dart';
import '../features/client/food/food_screen.dart';
import '../features/client/habits/habits_screen.dart';
import '../features/library/habits/habits_screen.dart';
import '../features/client/progress/progress_pages.dart';
import '../features/client/progress/progress_weeks.dart';
import '../features/client/progress/progress_screen.dart';
import '../features/client/home/home_screen.dart';
import '../features/client/library/library_screen.dart';
import '../features/client/more/about_screen.dart';
import '../features/client/more/more_screen.dart';
import '../features/client/more/privacy_screen.dart';
import '../features/client/more/legal_screen.dart';
import '../features/client/train/train_history.dart';
import '../features/client/train/train_remaining.dart';
import '../features/client/water/water.dart' show WaterHistoryScreen;
import '../features/client/train/train_screen.dart';
import '../features/client/train/workout_screen.dart';
import '../features/library/content/content_screen.dart';
import '../features/library/exercises/detail_screen.dart';
import '../features/library/exercises/edit_screen.dart';
import '../features/library/exercises/library_screen.dart';
import '../features/library/nutrition/meal_builder_screen.dart';
import '../features/library/nutrition/nutrition_screen.dart';
import '../features/library/programs/builder_screen.dart';
import '../features/library/programs/programs_screen.dart';
import '../features/trainer/more/more_screen.dart';
import '../features/admin/activity/activity_screen.dart';
import '../features/trainer/notifications/notifications_screen.dart';
import '../features/trainer/calendar/cal_screen.dart';
import '../features/admin/trainers/trainer_profile_screen.dart';
import '../features/admin/trainers/trainers_screen.dart';
import '../features/trainer/me/me_screen.dart';
import '../features/trainer/checkins/tc_screen.dart';
import '../features/trainer/client_profile/cp_screen.dart';
import '../features/trainer/clients/clients_screen.dart';
import '../features/trainer/dashboard/dashboard_screen.dart';
import 'services.dart';
import 'shell/nav_items.dart';
import 'shell/app_shell.dart';
import 'shell/page.dart';

/// Signed-out pages. A signed-in person is sent on to their landing page.
const _public = ['/login', '/forgot'];

/// Pages opened from a link (email, SMS, WhatsApp). They work signed in or out, and stay
/// open after they sign the person in ("Account created", "You’re in").
const _links = ['/reset-password', '/join', '/start', '/verify-email', '/legal'];

String homeFor(Role role) => role == Role.client ? '/home' : '/dashboard';

/// Where a person lands after log in: approval wait, the setup steps, or their home.
String landingFor(Me me) {
  if (me.role != Role.client) return homeFor(me.role);
  if (me.needsVerify) return '/verify';
  if (me.pending) return '/pending';
  if (!me.setupComplete && !me.setupLater) return '/setup';
  return '/home';
}

/// A client waiting for approval can only see these.
const _pendingAllowed = ['/pending', '/setup', '/verify', '/permissions'];

/// A client who has not confirmed the email yet can only see these.
const _verifyAllowed = ['/verify', '/permissions'];

bool _under(String path, List<String> roots) => roots.any((p) => path == p || path.startsWith('$p/'));

/// Screens register here as they get built (path -> page). Anything missing
/// shows a holding page so every nav item still opens something.
final Map<String, Widget Function(GoRouterState)> screens = {
  '/home': (_) => const ClientHomeScreen(),
  '/habits': (_) => const ClientHabitsScreen(),
  '/food': (st) => ClientFoodScreen(key: ValueKey(st.uri.toString()), meal: int.tryParse(st.uri.queryParameters['meal'] ?? ''),
      water: st.uri.queryParameters['water'] == '1', eat: st.uri.queryParameters['eat'] == '1'),
  '/food/:id': (st) => switch (st.pathParameters['id']) {
        'log' => FoodLogScreen(key: ValueKey(st.uri.toString()), meal: st.uri.queryParameters['meal'], at: st.uri.queryParameters['at'], date: st.uri.queryParameters['date'],
            replace: int.tryParse(st.uri.queryParameters['replace'] ?? ''), replaceName: st.uri.queryParameters['rname']),
        // Food history, Water history: pages (Probid 19 Nov)
        'history' => const FoodHistoryScreen(),
        'water' => WaterHistoryScreen(key: ValueKey(st.uri.toString()), from: st.uri.queryParameters['from']),
        _ => const ClientFoodScreen(),
      },
  '/food/history/:sub': (st) => FoodDayHistoryScreen(key: ValueKey(st.uri.toString()), date: st.pathParameters['sub']!, from: st.uri.queryParameters['from']),
  // Also the page under `/checkins/daily?from=home&day=…` (same query): it must keep that day, or its `from=home`
  // reset the shared picked day to today after the daily page had set it, and yesterday's answers were sent as
  // today's (Probid 31 Dec).
  '/checkins': (st) => ClientCheckinsScreen(from: st.uri.queryParameters['from'], day: DateTime.tryParse(st.uri.queryParameters['day'] ?? '')),
  // one past check-in as a page, like a workout in Workout history (Probid 5 Dec: no sheet)
  '/checkins/history/:sub': (st) => CheckinDetailScreen(
        key: ValueKey(st.uri.toString()),
        id: st.pathParameters['sub']!,
        tab: st.uri.queryParameters['tab'] ?? 'weekly',
        from: st.uri.queryParameters['from'],
      ),
  '/checkins/forms/:sub': (st) => ClientFormScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['sub']!),
  '/checkins/:id': (st) => st.pathParameters['id'] == 'history' ? const CheckinHistoryScreen() : ClientCheckinsScreen(
        key: ValueKey(st.uri.toString()),
        id: st.pathParameters['id'],
        edit: st.uri.queryParameters['edit'] == '1',
        from: st.uri.queryParameters['from'],
        day: DateTime.tryParse(st.uri.queryParameters['day'] ?? ''),
      ),
  '/progress': (_) => const ClientProgressScreen(),
  '/progress/:id': (st) {
    final q = st.uri.queryParameters;
    return switch (st.pathParameters['id']) {
      'history' => ProgressHistoryScreen(key: ValueKey(st.uri.toString()), type: q['type'], range: q['range']),
      'photos' => const ProgressPhotosScreen(),
      'weeks' => const ProgressWeeksScreen(),
      'measurements' => const ProgressMeasuresScreen(),
      'compare' => ProgressCompareScreen(key: ValueKey(st.uri.toString()), a: q['a'], b: q['b'], pose: q['pose'], from: q['from']),
      _ => const ClientProgressScreen(),
    };
  },
  '/train': (st) => ClientTrainScreen(
        key: ValueKey(st.uri.toString()),
        discarded: int.tryParse(st.uri.queryParameters['discarded'] ?? '') ?? 0,
        date: DateTime.tryParse(st.uri.queryParameters['date'] ?? ''),
      ),
  // Workout history and one past workout: pages like Strong's (Probid 19 Nov)
  '/train/history/:sub': (st) => WorkoutDetailScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['sub']!, from: st.uri.queryParameters['from']),
  '/train/:id': (st) => st.pathParameters['id'] == 'history'
      ? const WorkoutHistoryScreen()
      // Remaining workouts of this week (Probid 9 Dec, D-114)
      : st.pathParameters['id'] == 'remaining'
      ? const RemainingScreen()
      : WorkoutScreen(
        key: ValueKey(st.uri.toString()),
        start: int.tryParse(st.uri.queryParameters['start'] ?? ''),
        forDate: DateTime.tryParse(st.uri.queryParameters['for'] ?? ''),
        part: st.uri.queryParameters['part'],
        reopen: st.uri.queryParameters['reopen'],
        review: st.uri.queryParameters['review'],
        then: st.uri.queryParameters['then'],
      ),
  '/library': (_) => const ClientLibraryScreen(),
  '/library/:id': (st) => ClientLibraryScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['id']),
  // My package: its own pages (Probid 19 Dec): current / upcoming / past, a package, its plans week by week
  '/package': (_) => const MyPackageScreen(),
  '/package/:id': (st) => PackageDetailScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['id']!),
  '/package/:id/:sub': (st) => PackagePlanScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['id']!, kind: st.pathParameters['sub']!),
  '/more': (_) => const ClientMoreScreen(),
  '/more/:id': (st) => st.pathParameters['id'] == 'about'
      ? const ClientAboutScreen()
      : st.pathParameters['id'] == 'privacy'
      ? const ClientPrivacyScreen()
      // Privacy policy / Terms of use pages (Probid 5 Dec)
      : st.pathParameters['id'] == 'policy' || st.pathParameters['id'] == 'terms'
      ? ClientLegalScreen(key: ValueKey(st.uri.toString()), kind: st.pathParameters['id'] == 'terms' ? 'terms' : 'privacy')
      : ClientMoreScreen(key: ValueKey(st.uri.toString()), view: st.pathParameters['id']!, from: st.uri.queryParameters['from']),
};

/// Trainer pages. Trainer and client paths overlap (/checkins, /calendar, /more, /habits), so each role has its own map.
final Map<String, Widget Function(GoRouterState)> trainerScreens = {
  '/dashboard': (_) => const TrainerDashboardScreen(),
  '/clients': (_) => const TrainerClientsScreen(),
  '/checkins': (_) => const TrainerCheckinsScreen(),
  '/checkins/:id': (st) => TrainerCheckinsScreen(id: st.pathParameters['id']),
  '/calendar': (_) => const TrainerCalendarScreen(),
  '/more': (_) => const TrainerMoreScreen(),
  '/programs': (_) => const ProgramsScreen(),
  '/programs/:id': (st) => ProgramBuilderScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['id']!, open: st.uri.queryParameters['open']),
  '/nutrition': (st) => NutritionScreen(tab: st.uri.queryParameters['tab']),
  '/nutrition/:id': (st) => MealPlanBuilderScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['id']!, open: st.uri.queryParameters['open']),
  '/habits': (st) => HabitsScreen(tab: st.uri.queryParameters['tab']),
  '/exercises': (_) => const ExerciseLibraryScreen(),
  '/content': (st) => ContentScreen(newKind: st.uri.queryParameters['new']),
  '/content/:id': (st) => ContentScreen(key: ValueKey(st.uri.toString()), open: st.pathParameters['id']),
  '/exercises/:id': (st) {
    final id = st.pathParameters['id']!;
    if (id == 'new') return ExerciseEditScreen(key: ValueKey(st.uri.toString()));
    if (st.uri.queryParameters['edit'] == '1') return ExerciseEditScreen(key: ValueKey(st.uri.toString()), id: id);
    return ExerciseDetailScreen(key: ValueKey(st.uri.toString()), id: id);
  },
  // A trainer with "Create and edit automations" (trainer access) builds automations too.
  '/automations': (_) => const AutomationsScreen(),
  '/automations/:id': (st) => AutomationOpen(
      key: ValueKey(st.uri.toString()),
      id: st.pathParameters['id']!,
      starter: st.uri.queryParameters['starter'],
      oldBuilder: () => AutomationBuilderScreen(id: st.pathParameters['id']!, starter: st.uri.queryParameters['starter'])),
  // Every notification (D-59): bell dropdown → See all, More → Notifications. ?tab=unread opens Unread.
  '/notifications': (st) => StaffNotificationsScreen(key: ValueKey(st.uri.toString()), unreadOnly: st.uri.queryParameters['tab'] == 'unread'),
  '/me': (_) => const TrainerMeScreen(key: ValueKey('me')),
  '/me/:id': (st) => TrainerMeScreen(key: const ValueKey('me'), tab: st.pathParameters['id']),
  '/clients/:id': (st) => TrainerClientProfileScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['id']!, tab: st.uri.queryParameters['tab'], log: st.uri.queryParameters['log']),
};

/// Admin pages built so far; the library pages are shared with trainers (admin sees every item).
final Map<String, Widget Function(GoRouterState)> adminScreens = {
  '/dashboard': (_) => const AdminDashboardScreen(),
  '/more': (_) => const AdminMoreScreen(),
  '/clients': (st) => TrainerClientsScreen(key: ValueKey(st.uri.toString()), admin: true, openAdd: st.uri.queryParameters['add'] == '1'),
  '/clients/:id': (st) => TrainerClientProfileScreen(key: ValueKey(st.uri.toString()), id: st.pathParameters['id']!, tab: st.uri.queryParameters['tab'], log: st.uri.queryParameters['log'], admin: true),
  '/approvals': (st) => ApprovalsScreen(tab: st.uri.queryParameters['tab']),
  '/trainers': (st) => TrainersScreen(key: ValueKey(st.uri.toString()), openAdd: st.uri.queryParameters['add'] == '1'),
  '/trainers/:id': (st) => TrainerProfileScreen(
        key: ValueKey('trainer-${st.pathParameters['id']}'),
        id: st.pathParameters['id']!,
        tab: st.uri.queryParameters['tab'],
        assign: st.uri.queryParameters['assign'] == '1',
      ),
  '/calendar': (_) => const TrainerCalendarScreen(admin: true),
  '/activity': (_) => const AdminActivityScreen(),
  '/notifications': (st) => StaffNotificationsScreen(key: ValueKey(st.uri.toString()), unreadOnly: st.uri.queryParameters['tab'] == 'unread'),
  // Dashboard → Check-ins to review: the trainer page over every client (no Check-ins board for the admin, D-49).
  '/checkins': (_) => const TrainerCheckinsScreen(),
  '/checkins/:id': (st) => TrainerCheckinsScreen(id: st.pathParameters['id']),
  // Forms & check-ins and the Form builder (D-50)
  '/forms': (_) => const FormsScreen(),
  '/forms/:id': (st) => FormBuilderScreen(key: ValueKey('form-${st.pathParameters['id']}'), id: st.pathParameters['id']!),
  '/automations': (_) => const AutomationsScreen(),
  '/automations/:id': (st) => AutomationOpen(
      key: ValueKey(st.uri.toString()),
      id: st.pathParameters['id']!,
      starter: st.uri.queryParameters['starter'],
      oldBuilder: () => AutomationBuilderScreen(id: st.pathParameters['id']!, starter: st.uri.queryParameters['starter'])),
  // Emails & alerts (D-52): ?tab=alerts or ?tab=sender opens that tab
  '/emails': (st) => EmailsScreen(key: ValueKey(st.uri.toString()), tab: st.uri.queryParameters['tab']),
  '/settings': (st) => SettingsScreen(key: ValueKey(st.uri.toString()), tab: st.uri.queryParameters['tab']),
  // The owner's own details (name, photo, documents, password, devices, notifications): the trainer's My profile,
  // since the admin is a trainer too (D-57). Account menu → My profile, More → the top card.
  '/me': (_) => const TrainerMeScreen(key: ValueKey('me')),
  '/me/:id': (st) => TrainerMeScreen(key: const ValueKey('me'), tab: st.pathParameters['id']),
  for (final k in ['/programs', '/programs/:id', '/nutrition', '/nutrition/:id', '/habits', '/exercises', '/exercises/:id', '/content', '/content/:id'])
    k: trainerScreens[k]!,
};

final appRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: Services.session,
  redirect: (context, state) {
    final s = Services.session;
    final path = state.uri.path;
    if (_under(path, _links)) return null;
    final isPublic = _under(path, _public);
    if (!s.signedIn) return isPublic ? null : '/login';
    final me = s.me!;
    if (path == '/' || isPublic) return landingFor(me);
    if (me.needsVerify && !_under(path, _verifyAllowed)) return '/verify';
    if (me.role == Role.client && me.pending && !_under(path, _pendingAllowed)) return '/pending';
    // Phone: the workout logger is a panel over the app (WorkoutPanel); wider screens keep the page in the panel
    // next to the side menu (Probid 17 Nov).
    final q = state.uri.hasQuery ? '?${state.uri.query}' : '';
    final phone = _phoneWide();
    if (phone && path == '/train/workout') {
      // the phone logger is a panel of the shell, not a page: open it over Train
      WorkoutPanel.pending = q;
      if (WorkoutPanel.here) scheduleMicrotask(() => WorkoutPanel.show?.call(WorkoutPanel.pending ?? ''));
      return '/train';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (_, _) => const SizedBox()),
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    // Privacy policy / Terms of use from the sign-in pages, signed in or not (Probid 5 Dec: a page, not a sheet)
    GoRoute(path: '/legal/:kind', builder: (_, st) => ClientLegalScreen(kind: const {'terms': 'terms', 'delete-account': 'delete'}[st.pathParameters['kind']] ?? 'privacy', public: true)),
    GoRoute(path: '/pending', builder: (_, _) => const PendingScreen()),
    // Checklist and done are separate pages, not children of /setup: a child route
    // would keep a hidden step page (and its own load) underneath.
    GoRoute(path: '/setup/checklist', builder: (_, _) => const ChecklistScreen()),
    GoRoute(path: '/setup/done', builder: (_, _) => const DoneScreen()),
    GoRoute(
      path: '/setup',
      builder: (_, st) => SetupScreen(
        key: ValueKey(st.uri.query),
        step: int.tryParse(st.uri.queryParameters['step'] ?? ''),
        edit: st.uri.queryParameters['edit'] == '1',
      ),
    ),
    // Account pages (decision D-15)
    GoRoute(path: '/forgot', builder: (_, st) => ResetPasswordScreen(email: st.uri.queryParameters['email'] ?? '')),
    GoRoute(path: '/reset-password', builder: (_, st) => ResetPasswordScreen(token: st.uri.queryParameters['token'] ?? '')),
    GoRoute(path: '/join/:code', builder: (_, st) => JoinScreen(code: st.pathParameters['code']!)),
    GoRoute(path: '/start', builder: (_, st) => LoginLinkScreen(token: st.uri.queryParameters['token'] ?? '')),
    GoRoute(path: '/verify', builder: (_, _) => const VerifyEmailScreen()),
    GoRoute(path: '/verify-email', builder: (_, st) => VerifyEmailScreen(token: st.uri.queryParameters['token'] ?? '')),
    GoRoute(
      path: '/permissions',
      builder: (_, st) => PermissionsScreen(
        kind: PermKind.values.asNameMap()[st.uri.queryParameters['kind']] ?? PermKind.notifications,
        next: st.uri.queryParameters['next'],
      ),
    ),
    ShellRoute(
      builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: '/:section',
          // Library pages with an editor in the page (Habits & supplements) ask before they close too.
          onExit: (context, _) => LeaveGuard.ask(context),
          // a list page under an open editor loads again when you come back to it (Probid 14 Dec)
          pageBuilder: (_, st) => _page(st, ReloadOnReturn(path: '/${st.pathParameters['section']}', child: _screen('/${st.pathParameters['section']}', st))),
          routes: [
            GoRoute(
              path: ':id',
              // A page with unsaved work (program builder, exercise form) is asked before it closes (D-43).
              onExit: (context, _) => LeaveGuard.ask(context),
              pageBuilder: (_, st) => _page(st, _screen('/${st.pathParameters['section']}/:id', st)),
              routes: [
                // Three-part paths: `/checkins/forms/<id>` (a form the coach sent, D-49).
                GoRoute(
                  path: ':sub',
                  onExit: (context, _) => LeaveGuard.ask(context),
                  pageBuilder: (_, st) => _page(st, _screen('/${st.pathParameters['section']}/${st.pathParameters['id']}/:sub', st)),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

/// Page changes (Probid 18 Nov: "mobile me aaram se left ya right se aate hai, back karte hai to vese hi jate hai").
/// Phone: a page opened from another page (`/more/notifications` over `/more`) slides in from the right while the
/// page under it moves a little to the left, and Back plays it the other way. The main pages (the bottom tabs) slide
/// side by side like a pager, in the order of the tabs: a tab to the right comes in from the right and pushes the old
/// one out to the left (they only faded before, and the shell showed through in the middle: a blink). A one-part page
/// that is not a tab (Habits, Check-ins) counts as right of the tabs. Wider screens keep the short fade with a small
/// rise. Nothing moves when the phone asks for no animations. A change of the query only (a tab inside a page) keeps
/// the page, so it does not animate again.
/// Each page keeps its own status bar inset. Client Home and the trainer dashboard run their hero under the status
/// bar; every other page starts below it. It was set by the shell for the current location, so the page sliding out
/// to Home lost its inset at once and jumped up under the status bar (Probid 18 Nov).
Widget _statusSafe(GoRouterState st, Widget child) {
  final role = Services.session.me?.role;
  final hero = st.matchedLocation == '/home' || (role == Role.trainer && st.matchedLocation == '/dashboard');
  return SafeArea(top: !hero, bottom: false, left: false, right: false, child: child);
}

Page<void> _page(GoRouterState st, Widget child) {
  final sub = st.uri.pathSegments.length > 1;
  if (!sub) _tabMove(st);
  // iPhone: a page opened over another is the system's own page, so a swipe from the left edge goes back (and a
  // page with unsaved changes, PopScope, still stops it). Tabs and every other platform keep the app's slide.
  if (sub && !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS && _phoneWide()) {
    final bg = Services.session.me?.role == Role.client ? AppColors.caBg : AppColors.panel;
    return CupertinoPage<void>(key: ValueKey(st.matchedLocation), child: ColoredBox(color: bg, child: _statusSafe(st, child)));
  }
  return CustomTransitionPage<void>(
    // one key per place: go_router's own key is the pattern (`/:section`), so every tab was the same page and a tab
    // change swapped it in place with no transition at all (the blink, Probid 18 Nov)
    key: ValueKey(st.matchedLocation),
    child: _statusSafe(st, child),
    transitionDuration: Motion.page,
    reverseTransitionDuration: sub ? Motion.pageBack : Motion.page,
    transitionsBuilder: (context, a, under, child) {
      if (Motion.off(context)) return child;
      if (MediaQuery.sizeOf(context).width >= Breakpoints.tablet) {
        final c = CurvedAnimation(parent: a, curve: Motion.curve);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(c), child: child),
        );
      }
      // the page has its own background, so the one under it does not show through while it slides
      final bg = Services.session.me?.role == Role.client ? AppColors.caBg : AppColors.panel;
      Widget w = ColoredBox(color: bg, child: child);
      // a page opened over this one: it moves a quarter to the left under the new page
      w = SlideTransition(
        position: Tween(begin: Offset.zero, end: const Offset(-.25, 0))
            .animate(CurvedAnimation(parent: under, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
        child: w,
      );
      if (!sub) {
        // coming in: from the side of the new tab; going out (the old tab, its animation running back): to the other
        final out = a.status == AnimationStatus.reverse;
        final d = out ? -_tabDir : _tabDir;
        return SlideTransition(
          position: Tween(begin: Offset(d, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeOutCubic.flipped)),
          child: w,
        );
      }
      return SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero)
            .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
        child: DecoratedBox(decoration: const BoxDecoration(boxShadow: AppShadows.pageEdge), child: w),
      );
    },
  );
}

bool _phoneWide() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return true;
  final v = views.first;
  return v.physicalSize.width / v.devicePixelRatio < Breakpoints.tablet;
}

Widget _screen(String key, GoRouterState st) {
  final map = switch (Services.session.me?.role) { Role.trainer => trainerScreens, Role.admin => adminScreens, _ => screens };
  // three-part paths with a changing middle part (`/package/<id>/workout`) are registered as `/<section>/:id/:sub`
  final any = st.pathParameters['sub'] != null ? map['/${st.pathParameters['section']}/:id/:sub'] : null;
  return map[key]?.call(st) ?? any?.call(st) ?? _Holding(key);
}

class _Holding extends StatelessWidget {
  const _Holding(this.path);
  final String path;

  /// Settings (admin) and My profile (trainer) keep a working Log out
  /// until the full pages are built.
  static const _account = {'/settings', '/me'};

  @override
  Widget build(BuildContext context) => StaffPage(
        children: [
          EmptyState(
            'This page is on the way',
            sub: 'Being built now ($path).',
            action: _account.contains(path) ? AppButton('Log out', icon: AppIcons.logout, onPressed: () => confirmLogOut(context)) : null,
          ),
        ],
      );
}

/// "Log out?" confirm from the account boards (`ClientMore`), then sign out → log in page.
Future<void> confirmLogOut(BuildContext context) async {
  final ok = await confirmAction(context,
      title: 'Log out?',
      body: 'Everything you logged is saved. You need your password to log in again.',
      confirm: 'Log out',
      danger: true,
      icon: AppIcons.logout);
  if (!ok) return;
  SetupState.instance.reset();
  await Services.session.signOut();
}

/// Which way the last main page change went: 1 = the new page came from the right, -1 = from the left.
double _tabDir = 1;
String? _lastTop;

/// A one-part page shown: sets [_tabDir] from the tab order (built again for the same page: nothing changes).
void _tabMove(GoRouterState st) {
  final path = st.matchedLocation;
  if (path == _lastTop) return;
  final role = Services.session.me?.role;
  int order(String? p) {
    if (p == null || role == null) return 0;
    final i = bottomFor(role).indexWhere((t) => t.path == p);
    return i < 0 ? 10 : i;
  }
  final from = order(_lastTop), to = order(path);
  if (_lastTop != null && from != to) _tabDir = to > from ? 1 : -1;
  _lastTop = path;
}

/// A section page (`/automations`, `/clients`, `/programs` …) stays alive under the page opened from it
/// (`/automations/<id>`). When you come back from that page, the section page is built fresh, so it loads its data
/// again and every save, rename, Turn on or delete shows at once (Probid 14 Dec 2026: "save karte hai, list me
/// reflect nahi hota").
class ReloadOnReturn extends StatefulWidget {
  const ReloadOnReturn({super.key, required this.path, required this.child});
  final String path;
  final Widget child;
  @override
  State<ReloadOnReturn> createState() => _ReloadOnReturnState();
}

class _ReloadOnReturnState extends State<ReloadOnReturn> {
  GoRouterDelegate? _router;
  String _was = '';
  int _gen = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = GoRouter.of(context).routerDelegate;
    if (r != _router) {
      _router?.removeListener(_changed);
      _router = r..addListener(_changed);
      _was = r.currentConfiguration.uri.path;
    }
  }

  void _changed() {
    final now = _router?.currentConfiguration.uri.path ?? '';
    final back = now == widget.path && _was.startsWith('${widget.path}/');
    _was = now;
    if (back && mounted) setState(() => _gen++);
  }

  @override
  void dispose() {
    _router?.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(key: ValueKey(_gen), child: widget.child);
}
