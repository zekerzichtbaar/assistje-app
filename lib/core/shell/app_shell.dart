import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/terms/terms_gate.dart';
import '../app_icon/app_icon_service.dart';
import '../router/app_routes.dart';
import '../session/session_providers.dart';
import '../theme/assistje_tokens.dart';
import '../widgets/striped_background.dart';
import 'floating_pills.dart';
import 'nav_items.dart';
import 'shell_bar.dart';
import 'shell_insets.dart';

/// De ingelogde shell rond álle ingelogde schermen (tabs én gepushte
/// schermen): de zwevende pills bovenin (logo/terug links, bel rechts). De
/// tabbalk zit een laag dieper, in `TabShell`.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});

  /// De navigator van de shell.
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// Titel, acties en kopkleur van het scherm dat bovenop ligt.
  final _bar = ShellBarController();

  /// Het pad van het bovenste scherm (ook als dat gepusht is).
  /// An unknown link has no matches; `router.state` throws then, while the
  /// shell still builds one last time.
  static String _currentPath(GoRouter router) {
    final matches = router.routerDelegate.currentConfiguration;
    return matches.isEmpty ? matches.uri.path : router.state.uri.path;
  }

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final router = GoRouter.of(context);
    final membership = ref.watch(currentMembershipProvider);
    final terms = ref.watch(meProvider).value?.terms;
    final padding = MediaQuery.paddingOf(context);
    // De kop vervaagt naar de grond (crème, ook als de Scaffold zelf
    // doorzichtig is).
    final screenBackground = AssistjeTokens.of(context).sunken;

    /// Naar meldingen. De bel staat alleen op de vijf tabschermen, dus
    /// Meldingen komt altijd bovenop een tab en "terug" brengt je daar weer.
    void openNotifications() {
      if (!isTabRoot(_currentPath(router))) return;
      router.push<void>(AppRoutes.notifications);
    }

    void back() {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(parentPath(membership, _currentPath(router)));
      }
    }

    /// The navigators below only know their own stack: one with a single page
    /// reports "nothing to go back to", and Android then closes the app
    /// without asking us. Correct that on every screen that has a back pill.
    bool reportBack(NavigationNotification notification) {
      if (notification.canHandlePop || isTabRoot(_currentPath(router))) {
        return false;
      }
      const NavigationNotification(canHandlePop: true).dispatch(context);
      return true;
    }

    return ListenableBuilder(
      listenable: Listenable.merge([router.routerDelegate, _bar]),
      builder: (context, _) {
        final path = _currentPath(router);
        final bar = _bar.data ?? const ShellBarData();
        final background = bar.background ?? screenBackground;
        final duration = MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200);
        // System back (button and Android gesture) does the same as the back
        // pill: after a deep link there is nothing to pop, so go to
        // [parentPath]. Only a tab root may leave the app. Never let canPop
        // depend on router.canPop(): the screens below pop themselves first,
        // and "true" here tells Android to close the app.
        //
        // Pills en tabbalk liggen buiten de Scaffolds van de schermen:
        // zonder Material-voorouder krijgt hun tekst geen DefaultTextStyle
        // (gele debug-onderstreping).
        return PopScope<Object?>(
          canPop: isTabRoot(path),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) back();
          },
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PhoneWidth(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned.fill(
                        child: NotificationListener<NavigationNotification>(
                          onNotification: reportBack,
                          child: ShellBarScope(controller: _bar, child: child),
                        ),
                      ),
                      // Effen veilige zone + fade achter de pills; dicht genoeg
                      // dat de titel leesbaar blijft boven scrollende inhoud.
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Column(
                            children: [
                              Container(height: padding.top, color: background),
                              Container(
                                height: 64,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    // Solid behind the title; it stands at 40 of the 64.
                                    stops: const [0, 0.75, 1],
                                    colors: [
                                      background,
                                      background,
                                      background.withValues(alpha: 0),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Topbar: logo/terug, de titel van het scherm, en rechts
                      // de acties (⋯) naast de bel.
                      Positioned(
                        top: padding.top + ShellInsets.pillTopGap,
                        left: padding.left + ShellInsets.side(context),
                        right: padding.right + ShellInsets.side(context),
                        child: Row(
                          children: [
                            HomeBackPill(
                              team: membership?.team,
                              clubIcon: ref.watch(clubAppIconEnabledProvider),
                              showBack: !isTabRoot(path),
                              onHome: () => router.go(AppRoutes.home),
                              // Exactly what system back does, so a screen can ask
                              // first (unsaved changes) whichever way you leave.
                              onBack: () => router.routerDelegate.popRoute(),
                            ),
                            const SizedBox(width: 12),
                            // De titel vangt geen tikken: inhoud die onder de
                            // balk doorschuift blijft bereikbaar, net als vóór de
                            // titel er stond.
                            Expanded(
                              child: IgnorePointer(
                                child: AnimatedSwitcher(
                                  duration: duration,
                                  layoutBuilder: (current, previous) => Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [...previous, ?current],
                                  ),
                                  child: KeyedSubtree(
                                    key: ValueKey(bar.title),
                                    child: ShellBarTitle(data: bar),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (bar.actions.isNotEmpty)
                              ActionsPill(
                                single: bar.actions.length == 1
                                    ? bar.actions.single
                                    : null,
                                // De acties van nu, niet die van de laatste
                                // rebuild: een scherm vernieuwt zijn closures
                                // zonder de balk te laten herbouwen.
                                onTap: () => showShellActions(
                                  context,
                                  _bar.data?.actions ?? bar.actions,
                                ),
                              ),
                            // De bel hoort bij de hele app: alleen op de vijf
                            // tabschermen. Op een vervolgscherm is rechtsboven
                            // alleen plek voor wat dat scherm zelf doet.
                            if (isTabRoot(path)) ...[
                              if (bar.actions.isNotEmpty)
                                const SizedBox(width: 8),
                              BellPill(
                                unread:
                                    membership?.unreadNotificationsCount ?? 0,
                                onBell: openNotifications,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Voorwaarden nog niet geaccepteerd: een deur over alles heen,
                // ook over de zijkanten van een iPad.
                if (terms != null && !terms.accepted)
                  const Positioned.fill(child: TermsGate()),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Holds everything to a readable width in the middle of an iPad. On a phone
/// this adds nothing. Public for screens that open on top of the shell.
class PhoneWidth extends StatelessWidget {
  const PhoneWidth({super.key, required this.child});

  final Widget child;

  static const double _max = 720;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final extra = constraints.maxWidth - _max;
      if (extra <= 0) return child;
      return StripedBackground(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: extra / 2),
          child: child,
        ),
      );
    },
  );
}
