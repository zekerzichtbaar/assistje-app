import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/absences/presentation/standing_absences_screen.dart';
import '../../features/absences/presentation/vacations_screen.dart';
import '../../features/agenda/presentation/agenda_screen.dart';
import '../../features/agreements/presentation/agreements_screen.dart';
import '../../features/auth/presentation/login_code_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/duties/presentation/duties_screen.dart';
import '../../features/duties/presentation/duty_overview_screen.dart';
import '../../features/event/presentation/event_attendance_screen.dart';
import '../../features/event/presentation/event_detail_screen.dart';
import '../../features/event/presentation/event_lineup_screen.dart';
import '../../features/event/presentation/event_live_screen.dart';
import '../../features/event/presentation/event_report_screen.dart';
import '../../features/event/presentation/event_training_teams_screen.dart';
import '../../features/feedback/presentation/feedback_screen.dart';
import '../../features/fines/presentation/fines_screen.dart';
import '../../features/hall_of_fame/presentation/hall_of_fame_screen.dart';
import '../../features/home/presentation/no_team_screen.dart';
import '../../features/home/presentation/profile_tab_screen.dart';
import '../../features/join/application/pending_join.dart';
import '../../features/join/presentation/invite_screen.dart';
import '../../features/join/presentation/join_confirm_screen.dart';
import '../../features/join/presentation/join_screen.dart';
import '../../features/join/presentation/paste_link_screen.dart';
import '../../features/messages/presentation/messages_screen.dart';
import '../../features/notifications/presentation/notification_preferences_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/onboarding/application/onboarding_landing.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/players/presentation/player_detail_screen.dart';
import '../../features/players/presentation/players_screen.dart';
import '../../features/poule/presentation/poule_screen.dart';
import '../../features/savings/presentation/savings_screen.dart';
import '../../features/schedule/presentation/schedule_screen.dart';
import '../../features/seasons/presentation/seasons_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/signup/application/pending_signup.dart';
import '../../features/signup/presentation/signup_code_screen.dart';
import '../../features/signup/presentation/signup_screen.dart';
import '../../features/stats/presentation/stats_screen.dart';
import '../../features/team/presentation/team_screen.dart';
import '../../features/teamlink/presentation/teamlink_screen.dart';
import '../../features/wheel/presentation/wheel_screen.dart';
import '../../features/wrapped/presentation/wrapped_screen.dart';
import '../auth/auth_controller.dart';
import '../session/session_providers.dart';
import '../shell/app_shell.dart';
import '../shell/more_screen.dart';
import '../shell/nav_items.dart';
import '../shell/tab_shell.dart';
import 'app_routes.dart';
import 'auth_redirect.dart';
import 'unknown_link_screen.dart';

/// Een numerieke padparameter (`:eventId`, `:playerId`), of `null` als die
/// geen geheel getal is.
int? _intParam(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '');

/// Route-redirect voor een pad met een numeriek id: een kapot id (bv. een
/// oude of handgetypte link) gaat naar [AppRoutes.home] in plaats van een
/// scherm met een ongeldig id te bouwen.
String? _requireIntParam(GoRouterState state, String name) =>
    _intParam(state, name) == null ? AppRoutes.home : null;

/// [GoRouter] that never stacks the tab shell on top of itself.
///
/// Events, Profile and the other screens inside the tabs live in one
/// [StatefulShellRoute]. Pushing such a screen while another screen covers the
/// tabs (inbox, "Aan de slag", spaarpot) would add that shell a second time,
/// with the same page key and navigators: an empty screen in release, a frozen
/// app in debug. There the push becomes a [go]; back then follows the screen's
/// parent. Guarded here so no caller has to know about it.
class _AppGoRouter extends GoRouter {
  _AppGoRouter({
    required List<RouteBase> routes,
    required GoRouterRedirect redirect,
    super.initialLocation,
    super.refreshListenable,
    super.errorBuilder,
  }) : super.routingConfig(
         routingConfig: ValueNotifier(
           RoutingConfig(routes: routes, redirect: redirect),
         ),
       );

  /// Whether the tab shell is in [matches], and whether it is on top.
  static (bool present, bool onTop) _tabs(List<RouteMatchBase> matches) {
    var present = false;
    var onTop = false;
    for (final match in matches) {
      final inner = match is ShellRouteMatch
          ? match.route is StatefulShellRoute
                ? (true, true)
                : _tabs(match.matches)
          : (false, false);
      present = present || inner.$1;
      onTop = inner.$2;
    }
    return (present, onTop);
  }

  @override
  Future<T?> push<T extends Object?>(String location, {Object? extra}) {
    final (present, onTop) = _tabs(routerDelegate.currentConfiguration.matches);
    if (present && !onTop) {
      final target = configuration.findMatch(Uri.parse(location), extra: extra);
      if (_tabs(target.matches).$1) {
        go(location, extra: extra);
        return Future.value();
      }
    }
    return super.push(location, extra: extra);
  }
}

/// Elk scherm hangt aan een eigen `XxxScreen` in `lib/features/<x>/`; een
/// feature-slice vervangt de body van dat scherm en raakt deze file niet.
/// De [GoRouter] van de app. Wordt één keer gebouwd; wijzigingen in auth,
/// `/me` en het actieve team laten hem via [GoRouter.refreshListenable]
/// opnieuw redirecten.
///
/// Opbouw: deur-routes op de root-navigator; daaronder één [ShellRoute]
/// ([AppShell]: zwevende pills) met daarin de [StatefulShellRoute] voor de
/// tabs ([TabShell]) en alle schermen die over de tabs heen worden gepusht.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref
    ..listen(authControllerProvider, (_, _) => refresh.value++)
    ..listen(meProvider, (_, _) => refresh.value++)
    ..listen(currentMembershipProvider, (_, _) => refresh.value++)
    // Een lopende aanmelding komt of gaat: codescherm tonen of opruimen.
    ..listen(pendingSignupProvider, (_, _) => refresh.value++)
    // Een lopende join (bestaand account, code nog niet ingevuld) idem.
    ..listen(pendingJoinProvider, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  final router = _AppGoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    errorBuilder: (context, state) => const UnknownLinkScreen(),
    redirect: (context, state) {
      final location = state.uri.toString();
      return authRedirect(
            status: ref.read(authControllerProvider),
            me: ref.read(meProvider),
            location: location,
            pendingSignup: ref.read(pendingSignupProvider) != null,
            pendingJoin: ref.read(pendingJoinProvider)?.path,
          ) ??
          navGuardRedirect(ref.read(currentMembershipProvider), location) ??
          onboardingLandingRedirect(ref, location);
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: AppRoutes.splashName,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: AppRoutes.loginName,
        builder: (context, state) =>
            LoginScreen(email: state.uri.queryParameters['email'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.loginCode,
        name: AppRoutes.loginCodeName,
        builder: (context, state) =>
            LoginCodeScreen(email: state.uri.queryParameters['email'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.signupCode,
        name: AppRoutes.signupCodeName,
        builder: (context, state) => const SignupCodeScreen(),
      ),
      GoRoute(
        path: AppRoutes.noTeam,
        name: AppRoutes.noTeamName,
        builder: (context, state) => const NoTeamScreen(),
      ),
      // De oude trainer-intro bestaat niet meer: oude routes en links komen
      // op "Aan de slag" uit (de navGuard stuurt wie daar niet mag naar huis).
      GoRoute(
        path: AppRoutes.intro,
        name: AppRoutes.introName,
        redirect: (context, state) => AppRoutes.onboarding,
      ),
      // De oude speler-intro ook niet meer: Daan geeft de uitleg nu in de
      // agenda zelf (zie `RsvpTipStore`).
      GoRoute(
        path: AppRoutes.playerIntro,
        name: AppRoutes.playerIntroName,
        redirect: (context, state) => AppRoutes.home,
      ),
      // Publiek (teamlink, uitnodiging, team aanmelden): buiten de tabshell,
      // in- én uitgelogd.
      GoRoute(
        path: AppRoutes.join,
        name: AppRoutes.joinName,
        builder: (context, state) =>
            JoinScreen(token: state.pathParameters['token']!),
      ),
      GoRoute(
        path: AppRoutes.joinConfirm,
        name: AppRoutes.joinConfirmName,
        builder: (context, state) => JoinConfirmScreen(
          token: state.pathParameters['token']!,
          login: state.pathParameters['login']!,
          query: state.uri.query,
        ),
      ),
      GoRoute(
        path: AppRoutes.invite,
        name: AppRoutes.inviteName,
        builder: (context, state) =>
            InviteScreen(token: state.pathParameters['token']!),
      ),
      GoRoute(
        path: AppRoutes.pasteLink,
        builder: (context, state) => const PasteLinkScreen(),
      ),
      GoRoute(
        path: AppRoutes.signup,
        name: AppRoutes.signupName,
        builder: (context, state) =>
            SignupScreen(sport: state.uri.queryParameters['sport']),
      ),
      GoRoute(
        path: AppRoutes.root,
        redirect: (context, state) => AppRoutes.home,
      ),
      // Jouw seizoen: schermvullend, dus buiten de tabshell (geen pills of
      // tabbalk over de slides). Wel ingelogd: authRedirect geldt hier gewoon.
      GoRoute(
        path: AppRoutes.wrapped,
        builder: (context, state) => const WrappedScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) =>
                TabShell(navigationShell: navigationShell),
            // Volgorde = `tabBranches`.
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.agenda,
                    builder: (context, state) => const AgendaScreen(),
                  ),
                  GoRoute(
                    path: AppRoutes.eventDetail,
                    redirect: (context, state) =>
                        _requireIntParam(state, 'eventId'),
                    builder: (context, state) => EventDetailScreen(
                      eventId: _intParam(state, 'eventId')!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'attendance',
                        builder: (context, state) => EventAttendanceScreen(
                          eventId: _intParam(state, 'eventId')!,
                        ),
                      ),
                      GoRoute(
                        path: 'lineup',
                        builder: (context, state) => EventLineupScreen(
                          eventId: _intParam(state, 'eventId')!,
                        ),
                      ),
                      GoRoute(
                        path: 'live',
                        builder: (context, state) => EventLiveScreen(
                          eventId: _intParam(state, 'eventId')!,
                        ),
                      ),
                      GoRoute(
                        path: 'report',
                        builder: (context, state) => EventReportScreen(
                          eventId: _intParam(state, 'eventId')!,
                        ),
                      ),
                      GoRoute(
                        path: 'teams',
                        builder: (context, state) => EventTrainingTeamsScreen(
                          eventId: _intParam(state, 'eventId')!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.stats,
                    builder: (context, state) => const StatsScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.hallOfFame,
                    builder: (context, state) => const HallOfFameScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.poule,
                    builder: (context, state) => const PouleScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.more,
                    builder: (context, state) => const MoreScreen(),
                  ),
                  // In de Meer-tak (zoals Profiel), niet over de tabs heen:
                  // vanuit hier een wedstrijd pushen (een route in de
                  // Agenda-tak) moet kunnen zonder dubbele shellpagina.
                  GoRoute(
                    path: AppRoutes.dutyOverview,
                    builder: (context, state) => const DutyOverviewScreen(),
                  ),
                  GoRoute(
                    path: AppRoutes.profile,
                    builder: (context, state) => const ProfileTabScreen(),
                    routes: [
                      GoRoute(
                        path: 'notifications',
                        builder: (context, state) =>
                            const NotificationPreferencesScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.notifications,
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: AppRoutes.onboarding,
            builder: (context, state) => const OnboardingScreen(),
          ),
          GoRoute(
            path: AppRoutes.team,
            builder: (context, state) => const TeamScreen(),
          ),
          GoRoute(
            path: AppRoutes.players,
            builder: (context, state) => const PlayersScreen(),
            routes: [
              GoRoute(
                path: ':playerId',
                redirect: (context, state) =>
                    _requireIntParam(state, 'playerId'),
                builder: (context, state) =>
                    PlayerDetailScreen(playerId: _intParam(state, 'playerId')!),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.duties,
            builder: (context, state) => const DutiesScreen(),
          ),
          GoRoute(
            path: AppRoutes.fines,
            builder: (context, state) => const FinesScreen(),
          ),
          GoRoute(
            path: AppRoutes.savings,
            builder: (context, state) => const SavingsScreen(),
          ),
          GoRoute(
            path: AppRoutes.wheel,
            builder: (context, state) => const WheelScreen(),
          ),
          GoRoute(
            path: AppRoutes.messages,
            builder: (context, state) => const MessagesScreen(),
          ),
          GoRoute(
            path: AppRoutes.agreements,
            builder: (context, state) => const AgreementsScreen(),
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (context, state) =>
                SettingsScreen(tab: state.uri.queryParameters['tab']),
          ),
          GoRoute(
            path: AppRoutes.feedback,
            builder: (context, state) => const FeedbackScreen(),
          ),
          GoRoute(
            path: AppRoutes.schedule,
            builder: (context, state) => const ScheduleScreen(),
          ),
          GoRoute(
            path: AppRoutes.seasons,
            builder: (context, state) => const SeasonsScreen(),
          ),
          GoRoute(
            path: AppRoutes.vacations,
            builder: (context, state) => const VacationsScreen(),
          ),
          GoRoute(
            path: AppRoutes.standingAbsences,
            builder: (context, state) => const StandingAbsencesScreen(),
          ),
          GoRoute(
            path: AppRoutes.teamlink,
            builder: (context, state) => const TeamlinkScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
