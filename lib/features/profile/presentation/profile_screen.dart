import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../team/application/sport_info.dart';
import '../application/profile_controller.dart';
import '../data/models/profile_models.dart';
import 'widgets/next_absence_group.dart';
import 'widgets/next_account_group.dart';
import 'widgets/next_settings_groups.dart';
import 'widgets/player_sections.dart';
import 'widgets/profile_ui.dart';
import 'widgets/settings_group.dart';
import 'widgets/shirt_number_picker.dart';

/// De Mij-tab (`Pages/Profile/Edit` in de PWA, tab "Profiel"): bovenaan
/// blessure, vakanties en vaste afwezigheid, dan je account (foto, e-mail,
/// naam, geboortedatum), weergave, pushvoorkeuren, je spelersprofiel
/// in dit team, het team, je teams (verlaten), uitloggen en je account verwijderen.
///
/// Team, weergave, meldingen en uitloggen staan er ook als het profiel niet
/// laadt — uitloggen moet altijd kunnen.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _emailFocus = FocusNode();

  @override
  void dispose() {
    _emailFocus.dispose();
    super.dispose();
  }

  ProfileController _controller(int teamId) =>
      ref.read(profileControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showProfileError(
        context,
        AppLocalizations.of(context).profileLoadError,
        error,
      );
    }
  }

  Future<void> _setInjured(int teamId, {required bool injured}) async {
    unawaited(injured ? Haptics.error() : Haptics.light());
    final error = await _controller(teamId).setInjured(injured: injured);
    if (error != null && mounted) {
      showProfileError(
        context,
        AppLocalizations.of(context).profileInjuryFailed,
        error,
      );
    }
  }

  Future<void> _activatePlayer(int teamId, SportInfo sport) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final done = await showAttachPlayerSheet(
      context,
      positions: sport.positions,
      onSubmit: (draft) => _controller(
        teamId,
      ).attachPlayer(position: draft.position, shirtNumber: draft.shirtNumber),
    );
    if ((done ?? false) && mounted) {
      showProfileSuccess(context, l10n.profilePlayerCreated);
    }
  }

  bool _savingNumber = false;

  Future<void> _pickShirtNumber(int teamId, OwnPlayer player) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final number = await showShirtNumberPicker(context, player);
    if (number == null || number == player.shirtNumber || !mounted) return;
    setState(() => _savingNumber = true);
    final error = await _controller(teamId).setShirtNumber(number);
    if (!mounted) return;
    setState(() => _savingNumber = false);
    if (error != null) {
      showProfileError(context, l10n.profileSaveFailed, error);
    } else {
      showProfileSuccess(context, l10n.profilePlayerNumberSaved(number));
    }
  }

  Future<void> _removePlayer(int teamId) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmProfileAction(
      context,
      question: l10n.profilePlayerRemoveConfirm,
      confirmLabel: l10n.profileDelete,
    );
    if (!ok || !mounted) return;
    final error = await _controller(teamId).detachPlayer();
    if (!mounted) return;
    if (error != null) {
      showProfileError(context, l10n.profileSaveFailed, error);
    } else {
      showProfileSuccess(context, l10n.profilePlayerRemoved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    final l10n = AppLocalizations.of(context);
    final teamId = membership?.team.id;
    final async = teamId == null
        ? null
        : ref.watch(profileControllerProvider(teamId));
    final profile = async?.value;
    final multiTeam = (ref.watch(meProvider).value?.teams.length ?? 0) > 1;
    // Bord Profiel: 18 van de kant en 14 tussen de blokken; een groep met een
    // kop krijgt daar zelf 4 bij.

    const side = 18.0;
    const gap = 14.0;

    final cards = _groups(
      teamId,
      membership,
      profile,
      async,
      multiTeam: multiTeam,
    );

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: l10n.navProfile,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('profile-screen'),
        body: AppRefresh(
          onRefresh: () async {
            if (teamId != null) await _refresh(teamId);
          },
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: [
            // Een handvol kaarten: gewoon een kolom (alles gebouwd, zodat
            // formulierstaat niet verdwijnt bij wegscrollen).
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, card) in cards.indexed) ...[
                    if (index > 0) const SizedBox(height: gap),
                    card,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// De Mij-tab (`Pages/Profile/Edit.tsx`): groepen met een label boven de
  /// kaart; anders dan het web staat Afwezig vóór je gegevens. Zonder geladen
  /// profiel blijven meldingen, weergave, teams en uitloggen staan.
  List<Widget> _groups(
    int? teamId,
    TeamMembership? membership,
    Profile? profile,
    AsyncValue<Profile>? async, {
    required bool multiTeam,
  }) {
    final l10n = AppLocalizations.of(context);

    final List<Widget> top;
    if (teamId != null && membership != null && profile != null) {
      final player = profile.player;
      final standing = profile.standingAbsences;
      final sport = SportInfo.of(membership);
      final showInjury = player != null && membership.hasFeature('injuries');
      final showVacation =
          profile.canUseVacations && membership.hasFeature('vacations');
      final showStanding =
          standing != null &&
          standing.choices.isNotEmpty &&
          membership.hasFeature('standing_absences');
      // Afwezig bovenaan: vakantie en blessure zoek je vaker dan je naam.
      top = [
        if (showInjury || showVacation || showStanding)
          NextAbsenceGroup(
            teamId: teamId,
            profile: profile,
            showInjury: showInjury,
            showVacation: showVacation,
            showStanding: showStanding,
            onInjuryChanged: (value) => _setInjured(teamId, injured: value),
          ),
        NextAccountGroup(
          teamId: teamId,
          account: profile.user,
          emailFocus: _emailFocus,
        ),
        const NextNotificationsGroup(),
        const NextThemeGroup(),
        if (!membership.isSpectator || player != null)
          NextPlayerGroup(
            player: player,
            positionLabel: sport.positionLabel,
            onActivate: () => _activatePlayer(teamId, sport),
            onRemove: () => _removePlayer(teamId),
            onShirtNumber: player == null || membership.isSpectator
                ? null
                : () => _pickShirtNumber(teamId, player),
            shirtNumberBusy: _savingNumber,
          ),
      ];
    } else {
      top = [
        if (async != null && async.hasError)
          SettingsGroup(
            key: const ValueKey('profile-error'),
            children: [
              SettingsRow(
                title: l10n.profileLoadError,
                trailing: SettingsButton(
                  key: const ValueKey('profile-retry'),
                  label: l10n.retry,
                  onPressed: () => _refresh(teamId!),
                ),
              ),
            ],
          )
        else if (async != null)
          const Skeleton(
            key: ValueKey('profile-loading'),
            height: 220,
            radius: AssistjeDesign.cardRadius,
          ),
        const NextNotificationsGroup(),
        const NextThemeGroup(),
      ];
    }

    return [
      ...top,
      if (multiTeam) const NextTeamsGroup(),
      const NextAppGroup(),
      NextAccountActionsGroup(
        onAddEmail: _emailFocus.requestFocus,
        onDelete: teamId != null && profile != null
            ? (confirm) => _controller(teamId).deleteAccount(confirm)
            : null,
      ),
      const NextLegalLinks(),
    ];
  }
}
