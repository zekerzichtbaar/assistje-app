import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../session/models/me.dart';
import 'app_routes.dart';

/// De redirectregels als pure functie (los testbaar):
///
/// - publieke schermen (teamlink, uitnodiging: [AppRoutes.isPublic]) mogen
///   altijd — uitgelogd, ingelogd, zonder team en tijdens het opstarten;
/// - status onbekend, of ingelogd terwijl `/me` laadt of faalde →
///   [AppRoutes.splash]; net ingelogd en `/me` laadt nog → blijf op het
///   loginscherm, waar de knop al draait (geen leeg groen scherm ertussen);
/// - uitgelogd → [AppRoutes.login] (de loginroutes zelf mogen); met een
///   lopende aanmelding ([pendingSignup]) → [AppRoutes.signupCode], zodat het
///   codescherm terugkomt na een app-wissel of herstart; met een lopende
///   join ([pendingJoin], het pad van die teamlink) → daarheen, waar het
///   codescherm van meedoen staat;
/// - ingelogd zonder teams → [AppRoutes.noTeam];
/// - ingelogd met een lopende join, bij het opstarten (splash of `/`) →
///   [pendingJoin]: ook een ingelogde speler kan met zijn bestaande adres
///   in een tweede team stappen, en dan komt het codescherm terug;
/// - ingelogd met team, maar op een login-/start-/geen-teamscherm of op `/`
///   → [AppRoutes.home] (de Agenda-tab).
///
/// Geeft `null` als [location] goed is.
String? authRedirect({
  required AuthStatus status,
  required AsyncValue<Me?> me,
  required String location,
  bool pendingSignup = false,
  String? pendingJoin,
}) {
  final path = Uri.parse(location).path;
  if (AppRoutes.isPublic(path)) return null;
  final onLogin =
      path == AppRoutes.login ||
      path == AppRoutes.loginCode ||
      path == AppRoutes.signupCode;

  String? goTo(String target) => path == target ? null : target;

  switch (status) {
    case AuthStatus.unknown:
      return goTo(AppRoutes.splash);
    case AuthStatus.signedOut:
      if (pendingSignup) {
        return path == AppRoutes.loginCode ? null : goTo(AppRoutes.signupCode);
      }
      if (pendingJoin != null) return pendingJoin;
      if (path == AppRoutes.signupCode) return AppRoutes.login;
      return onLogin ? null : AppRoutes.login;
    case AuthStatus.signedIn:
      final data = me.value;
      if (data == null && !me.hasError && onLogin) return null;
      if (data == null || (me.hasError && !me.isLoading)) {
        return goTo(AppRoutes.splash);
      }
      final starting =
          path == AppRoutes.splash || path == AppRoutes.root || path.isEmpty;
      if (pendingJoin != null && starting) return pendingJoin;
      if (data.teams.isEmpty) return goTo(AppRoutes.noTeam);
      if (onLogin ||
          path == AppRoutes.splash ||
          path == AppRoutes.noTeam ||
          path == AppRoutes.root ||
          path.isEmpty) {
        return AppRoutes.home;
      }
      return null;
  }
}
