import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/app_icon/app_icon_service.dart';
import '../../../../core/auth/logout_flow.dart';
import '../../../../core/config/legal_links.dart';
import '../../../../core/push/device_repository.dart';
import '../../../../core/push/push_messaging.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/session/models/team.dart';
import '../../../../core/session/models/team_membership.dart';
import '../../../../core/session/session_providers.dart';
import '../../../../core/store/review_prompt.dart';
import '../../../../core/store/store_links.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/theme/theme_providers.dart';
import '../../../../core/widgets/daylight.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../player_management/application/share_service.dart';
import '../../application/profile_controller.dart';
import '../../application/team_leave_controller.dart';
import '../../data/models/profile_models.dart';
import 'app_settings.dart';
import 'profile_ui.dart';
import 'settings_group.dart';

// ── Meldingen ───────────────────────────────────────────────────────────────

/// De groep "Meldingen": de schakelaar voor dit toestel en de weg naar de
/// lijst met soorten. That list lives on one screen only, so a choice can not
/// look different in two places.
class NextNotificationsGroup extends ConsumerWidget {
  const NextNotificationsGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SettingsGroup(
      key: const ValueKey('profile-group-notifications'),
      label: l10n.profileNextGroupNotifications,
      children: [
        if (ref.watch(pushMessagingProvider) != null) const NextPushRow(),
        SettingsRow(
          key: const ValueKey('profile-notification-preferences'),
          title: l10n.profileNextPreferencesTitle,
          detail: l10n.profileNextPreferencesBody,
          onTap: () => context.push(AppRoutes.notificationPreferences),
        ),
      ],
    );
  }
}

/// Hoe het met push op dit toestel staat. `requestPermission` vraagt het
/// systeem niets meer als de gebruiker al gekozen heeft (dat gebeurt bij het
/// inloggen); dan geeft hij alleen de stand terug.
final nextPushPermissionProvider = FutureProvider.autoDispose<PushPermission?>((
  ref,
) async {
  final messaging = ref.watch(pushMessagingProvider);
  if (messaging == null) return null;
  return messaging.requestPermission();
});

/// "Op dit toestel" (`PushToggle` met label): de stand van push hier, met
/// een schakelaar. Anders dan in de browser kan een app zijn eigen
/// toestemming niet intrekken of opnieuw vragen nadat je hebt geweigerd: dat
/// gaat via de instellingen van de telefoon, en dat zegt de rij dan ook.
class NextPushRow extends ConsumerStatefulWidget {
  const NextPushRow({super.key});

  @override
  ConsumerState<NextPushRow> createState() => _NextPushRowState();
}

class _NextPushRowState extends ConsumerState<NextPushRow> {
  String? _feedback;
  bool _busy = false;

  Future<void> _changed(bool on) async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.selection());
    if (!on) {
      setState(() => _feedback = l10n.profileNextPushOffHint);
      return;
    }
    final messaging = ref.read(pushMessagingProvider);
    if (messaging == null) return;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      final permission = await messaging.requestPermission();
      if (permission == PushPermission.granted) {
        final token = await messaging.getToken();
        if (token != null && token.isNotEmpty) {
          await ref.read(deviceRepositoryProvider).register(token);
        }
      }
    } on Object catch (_) {
      // Lukt het aanmelden niet, dan probeert de app het bij de volgende
      // start opnieuw; de stand hieronder klopt in elk geval.
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ref.invalidate(nextPushPermissionProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final async = ref.watch(nextPushPermissionProvider);
    final permission = async.value;
    final loading = async.isLoading && permission == null;
    final on = permission == PushPermission.granted;
    final blocked = permission == PushPermission.denied;
    final feedback = _feedback;

    return SettingsRow(
      key: const ValueKey('profile-push'),
      title: l10n.profileNextPushTitle,
      detail: loading
          ? '…'
          : on
          ? l10n.profileNextPushOn
          : blocked
          ? l10n.profileNextPushBlocked
          : l10n.profileNextPushOff,
      trailing: Semantics(
        label: l10n.profileNextPushLabel,
        child: appSwitch(
          context,
          key: const ValueKey('profile-push-switch'),
          value: on,
          onChanged: loading || blocked || _busy ? null : _changed,
        ),
      ),
      child: blocked || feedback != null
          ? Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                blocked ? l10n.profileNextPushBlockedHint : feedback!,
                key: const ValueKey('profile-push-hint'),
                style: TextStyle(fontSize: 13, color: t.muted),
              ),
            )
          : null,
    );
  }
}

// ── Weergave ────────────────────────────────────────────────────────────────

/// Licht, donker of wat het toestel doet, als segmenten. In de app staat
/// daaronder ook de keuze voor het app-icoon (alleen als het wapen van deze
/// club in de build zit).
class NextThemeGroup extends ConsumerWidget {
  const NextThemeGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final choice = ref.watch(themeModeProvider);
    final icon = ref.watch(clubIconProvider).value;
    final team = ref.watch(currentMembershipProvider)?.team;

    return SettingsGroup(
      key: const ValueKey('profile-theme'),
      label: l10n.profileThemeTitle,
      footer: l10n.profileNextThemeFooter,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: AppTabPills<ThemeMode>(
            key: const ValueKey('profile-theme-pills'),
            fullWidth: true,
            selected: choice,
            onChanged: (mode) {
              unawaited(Haptics.selection());
              unawaited(ref.read(themeModeProvider.notifier).set(mode));
            },
            tabs: [
              AppTabPill(value: ThemeMode.light, label: l10n.themeModeLight),
              AppTabPill(value: ThemeMode.dark, label: l10n.themeModeDark),
              AppTabPill(value: ThemeMode.system, label: l10n.themeModeSystem),
            ],
          ),
        ),
        if (icon != null && team != null)
          SettingsRow(
            key: const ValueKey('profile-app-icon'),
            title: l10n.profileAppIconTitle,
            detail: l10n.profileAppIconBody(team.name),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AppIconChoices(
                club: ref.watch(clubAppIconEnabledProvider),
                logoUrl: team.logoUrl,
              ),
            ),
          ),
      ],
    );
  }
}

// ── Speler ──────────────────────────────────────────────────────────────────

/// Je spelersprofiel in dit team: "Je speelt mee" met Verwijder, of "Speel
/// je mee in dit team?" met Activeer.
class NextPlayerGroup extends StatelessWidget {
  const NextPlayerGroup({
    super.key,
    required this.player,
    required this.positionLabel,
    required this.onActivate,
    required this.onRemove,
    required this.onShirtNumber,
    this.shirtNumberBusy = false,
  });

  final OwnPlayer? player;

  /// `null`: may not choose a number (a spectator).
  final VoidCallback? onShirtNumber;
  final bool shirtNumberBusy;
  final String? Function(String? code) positionLabel;
  final VoidCallback onActivate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final player = this.player;

    if (player == null) {
      return SettingsGroup(
        key: const ValueKey('profile-group-player'),
        label: l10n.profileNextGroupPlayer,
        children: [
          SettingsRow(
            key: const ValueKey('profile-player-join'),
            title: l10n.profilePlayerJoinTitle,
            detail: l10n.profileNextPlayerJoinBody,
            trailing: SettingsButton(
              key: const ValueKey('profile-player-activate'),
              label: l10n.profilePlayerActivate,
              variant: SettingsButtonVariant.primary,
              onPressed: onActivate,
            ),
          ),
        ],
      );
    }

    final shirt = player.shirtNumber;
    final position = positionLabel(player.position) ?? player.position ?? '';
    return SettingsGroup(
      key: const ValueKey('profile-group-player'),
      label: l10n.profileNextGroupPlayer,
      footer: l10n.profileNextPlayerFooter,
      children: [
        SettingsRow(
          key: const ValueKey('profile-player'),
          title: l10n.profileNextPlayerActive,
          detail: position,
          trailing: SettingsButton(
            key: const ValueKey('profile-player-remove'),
            label: l10n.profilePlayerRemove,
            variant: SettingsButtonVariant.danger,
            onPressed: onRemove,
          ),
        ),
        SettingsRow(
          key: const ValueKey('profile-player-number'),
          title: l10n.profilePlayerNumber,
          detail: shirt == null ? l10n.profilePlayerNoNumber : '$shirt',
          trailing: onShirtNumber == null
              ? null
              : SettingsButton(
                  key: const ValueKey('profile-player-number-pick'),
                  label: shirt == null
                      ? l10n.profilePlayerNumberPick
                      : l10n.profilePlayerNumberChange,
                  loading: shirtNumberBusy,
                  onPressed: shirtNumberBusy ? null : onShirtNumber,
                ),
        ),
      ],
    );
  }
}

// ── Mijn teams ──────────────────────────────────────────────────────────────

/// De teams waar je in zit, met een uitweg. Alleen bij meer dan één team:
/// met één team zou vertrekken je uitsluiten, en dat weigert de server ook.
class NextTeamsGroup extends ConsumerStatefulWidget {
  const NextTeamsGroup({super.key});

  @override
  ConsumerState<NextTeamsGroup> createState() => _NextTeamsGroupState();
}

class _NextTeamsGroupState extends ConsumerState<NextTeamsGroup> {
  int? _leaving;

  bool _isOnlyTrainer(Team team) =>
      ref
          .read(meProvider)
          .value
          ?.teams
          .any((m) => m.team.id == team.id && m.onlyTrainer) ??
      false;

  Future<void> _leave(Team team) async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    if (_isOnlyTrainer(team)) {
      // Someone else may have become trainer since `/me` was loaded.
      setState(() => _leaving = team.id);
      await ref.read(meProvider.notifier).refreshQuietly();
      if (!mounted) return;
      setState(() => _leaving = null);
      if (_isOnlyTrainer(team)) return _explainOnlyTrainer(team);
    }
    final ok = await confirmProfileAction(
      context,
      title: l10n.profileTeamLeaveTitle(team.name),
      question: l10n.profileTeamLeaveBody,
      confirmLabel: l10n.profileTeamLeave,
    );
    if (!ok || !mounted) return;
    setState(() => _leaving = team.id);
    final error = await ref.read(teamLeaveControllerProvider).leave(team.id);
    if (!mounted) return;
    setState(() => _leaving = null);
    if (error != null) {
      showProfileError(context, l10n.profileTeamLeaveFailed, error);
    } else {
      showProfileSuccess(context, l10n.profileTeamLeft(team.name));
    }
  }

  /// The server refuses this too; here with the way out.
  Future<void> _explainOnlyTrainer(Team team) async {
    final l10n = AppLocalizations.of(context);
    final toPlayers = await showConfirmDialog(
      context,
      title: l10n.profileOnlyTrainerTitle,
      message: l10n.profileOnlyTrainerLeave(team.name),
      confirmLabel: l10n.profileOnlyTrainerToPlayers,
      cancelLabel: l10n.profileCancel,
      cancelKey: const ValueKey('profile-only-trainer-cancel'),
      confirmKey: const ValueKey('profile-only-trainer-players'),
    );
    if (!toPlayers || !mounted) return;
    await ref.read(currentTeamIdProvider.notifier).select(team.id);
    if (mounted) context.go(AppRoutes.players);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final teams = ref.watch(meProvider).value?.teams ?? const [];
    final current = ref.watch(currentMembershipProvider);
    // De rij van het bord (12/14, Figtree 700 16, 13 `muted`).

    return SettingsGroup(
      key: const ValueKey('profile-teams'),
      label: l10n.profileTeamsTitle,
      footer: l10n.profileNextTeamsFooter,
      children: [
        for (final membership in teams)
          Padding(
            key: ValueKey('profile-teams-${membership.team.id}'),
            padding: SettingsRow.boardPadding,
            child: Row(
              children: [
                _TeamLogo(team: membership.team),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: membership.team.name,
                      children: [
                        if (current?.team.id == membership.team.id)
                          TextSpan(
                            text: '  ${l10n.profileTeamsCurrent}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: t.muted,
                            ),
                          ),
                      ],
                    ),
                    maxLines: fitLines(context),
                    overflow: TextOverflow.ellipsis,
                    style: SettingsRow.boardTitleStyle(t),
                  ),
                ),
                const SizedBox(width: 12),
                SettingsButton(
                  key: ValueKey('profile-teams-leave-${membership.team.id}'),
                  label: l10n.profileTeamLeave,
                  variant: SettingsButtonVariant.danger,
                  loading: _leaving == membership.team.id,
                  onPressed: _leaving == null
                      ? () => _leave(membership.team)
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TeamLogo extends StatelessWidget {
  const _TeamLogo({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final url = team.logoUrl;
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusMd),
      ),
    );
    final logo = SizedBox(
      width: 32,
      height: 32,
      child: url == null
          ? placeholder
          : ClipRRect(
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusMd),
              child: NetworkLogo(url, fallback: placeholder),
            ),
    );

    // Een inkrand eromheen, zoals de avatars.
    return Container(
      key: const ValueKey('profile-team-logo'),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusMd),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: logo,
    );
  }
}

// ── Assistje (alleen in de app) ─────────────────────────────────────────────

/// Assistje aanraden en beoordelen: in de webapp bestaat dit niet, in de
/// app wel (store-links), dus een eigen kleine groep.
class NextAppGroup extends ConsumerWidget {
  const NextAppGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SettingsGroup(
      key: const ValueKey('profile-group-app'),
      label: l10n.profileNextGroupApp,
      children: [
        Builder(
          builder: (rowContext) => SettingsRow(
            key: const ValueKey('profile-tell'),
            title: l10n.profileTellTitle,
            detail: l10n.profileTellBody,
            onTap: () {
              unawaited(Haptics.light());
              final box = rowContext.findRenderObject() as RenderBox?;
              final origin = box == null || !box.hasSize
                  ? null
                  : box.localToGlobal(Offset.zero) & box.size;
              unawaited(
                ref
                    .read(shareServiceProvider)
                    .share(
                      l10n.profileTellMessage(
                        StoreLinks.shareLink().toString(),
                      ),
                      subject: l10n.profileTellSubject,
                      origin: origin,
                    )
                    .catchError((Object _) => false),
              );
            },
          ),
        ),
        SettingsRow(
          key: const ValueKey('profile-rate'),
          title: l10n.profileRateTitle,
          detail: l10n.profileRateBody,
          onTap: () {
            unawaited(Haptics.light());
            unawaited(
              ref
                  .read(reviewRequesterProvider)
                  .openStoreListing()
                  .catchError((Object _) {}),
            );
          },
        ),
      ],
    );
  }
}

// ── Account ─────────────────────────────────────────────────────────────────

/// De groep "Account": uitloggen (in de webapp zit dat in het menu, in de
/// app moet het hier altijd kunnen) en je account verwijderen, dat openklapt
/// naar een rood vak waarin je [deleteAccountConfirmWord] typt.
class NextAccountActionsGroup extends ConsumerStatefulWidget {
  const NextAccountActionsGroup({
    super.key,
    required this.onAddEmail,
    this.onDelete,
  });

  /// Iemand zonder e-mailadres wil het toch invullen in plaats van uitloggen.
  final VoidCallback onAddEmail;

  /// Geeft de fout terug of `null` (dan logt de controller al uit). Zonder
  /// geladen profiel `null`: dan alleen uitloggen.
  final Future<Object?> Function(String confirm)? onDelete;

  @override
  ConsumerState<NextAccountActionsGroup> createState() =>
      _NextAccountActionsGroupState();
}

class _NextAccountActionsGroupState
    extends ConsumerState<NextAccountActionsGroup> {
  final _confirm = TextEditingController();
  bool _open = false;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _confirm.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  bool get _matches =>
      _confirm.text.trim().toUpperCase() == deleteAccountConfirmWord;

  Future<void> _submit() async {
    final onDelete = widget.onDelete;
    if (onDelete == null) return;
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await onDelete(deleteAccountConfirmWord);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error != null && profileFieldError(error, 'confirm') == null) {
      showProfileError(context, l10n.profileDeleteFailed, error);
    }
  }

  void _cancel() => setState(() {
    _open = false;
    _error = null;
    _confirm.clear();
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onlyTrainerOf = [
      for (final m in ref.watch(meProvider).value?.teams ?? <TeamMembership>[])
        if (m.onlyTrainer) m.team.name,
    ].join(' en ');

    return SettingsGroup(
      key: const ValueKey('profile-group-account'),
      label: l10n.profileNextGroupAccount,
      children: [
        // Uitloggen in de rode vorm uit Meer, zonder pijltje: het is een
        // handeling, er zit geen scherm achter (R5, R6).
        Padding(
          padding: SettingsRow.boardPadding,
          child: DangerButton(
            key: const Key('logout'),
            label: l10n.logout,
            icon: const Icon(PhosphorIconsBold.signOut, size: 18),
            expand: true,
            onPressed: () {
              unawaited(Haptics.light());
              unawaited(
                logoutOrAskEmail(context, ref, onAddEmail: widget.onAddEmail),
              );
            },
          ),
        ),
        if (widget.onDelete != null)
          SettingsRow(
            key: const ValueKey('profile-delete'),
            title: l10n.profileNextDeleteTitle,
            detail: l10n.profileNextDeleteBody,
            trailing: _open
                ? null
                : SettingsButton(
                    key: const ValueKey('profile-delete-open'),
                    label: l10n.profileDeleteButton,
                    variant: SettingsButtonVariant.danger,
                    icon: const Icon(PhosphorIconsRegular.trash, size: 14),
                    onPressed: () {
                      unawaited(Haptics.light());
                      setState(() => _open = true);
                      // The warning below must match who is trainer now.
                      unawaited(ref.read(meProvider.notifier).refreshQuietly());
                    },
                  ),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: !_open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      // Een roze vlak met inkrand, geen schaduw (het
                      // informeert; de knoppen erin zijn de stickers).
                      child: Container(
                        key: const ValueKey('profile-delete-box'),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AssistjeDesign.chosenAbsent,
                          borderRadius: BorderRadius.circular(
                            AssistjeDesign.buttonRadius,
                          ),
                          border: Border.all(
                            color: AssistjeDesign.ink,
                            width: AssistjeDesign.stickerBorder,
                          ),
                        ),
                        child: Daylight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Only a warning: deleting must always work.
                              if (onlyTrainerOf.isNotEmpty) ...[
                                Text(
                                  l10n.profileOnlyTrainerDelete(onlyTrainerOf),
                                  key: const ValueKey(
                                    'profile-delete-only-trainer',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AssistjeDesign.dangerText,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              NamedField(
                                name: l10n.profileDeleteConfirmBody(
                                  deleteAccountConfirmWord,
                                ),
                                title: Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    l10n.profileDeleteConfirmBody(
                                      deleteAccountConfirmWord,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AssistjeDesign.dangerText,
                                    ),
                                  ),
                                ),
                                field: TextField(
                                  key: const ValueKey('profile-delete-confirm'),
                                  controller: _confirm,
                                  autofocus: true,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  // Het invoerveld van het thema (crème, inkrand).
                                  decoration: InputDecoration(
                                    hintText: deleteAccountConfirmWord,
                                    errorText: profileFieldError(
                                      _error,
                                      'confirm',
                                    ),
                                    filled: true,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  SettingsButton(
                                    key: const ValueKey(
                                      'profile-delete-cancel',
                                    ),
                                    label: l10n.profileCancel,
                                    onPressed: _busy ? null : _cancel,
                                  ),
                                  SettingsButton(
                                    key: const ValueKey(
                                      'profile-delete-submit',
                                    ),
                                    label: l10n.profileDelete,
                                    variant: SettingsButtonVariant.danger,
                                    loading: _busy,
                                    onPressed: _matches && !_busy
                                        ? _submit
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}

// ── Onderaan ────────────────────────────────────────────────────────────────

/// "Privacyverklaring · Wat verwijderen precies doet", klein en gecentreerd
/// onder de laatste groep (Apple en Google willen het privacybeleid in de
/// app vindbaar).
class NextLegalLinks extends StatefulWidget {
  const NextLegalLinks({super.key});

  @override
  State<NextLegalLinks> createState() => _NextLegalLinksState();
}

class _NextLegalLinksState extends State<NextLegalLinks> {
  late final TapGestureRecognizer _privacy;
  late final TapGestureRecognizer _deletion;

  @override
  void initState() {
    super.initState();
    _privacy = TapGestureRecognizer()..onTap = () => _open(LegalLinks.privacy);
    _deletion = TapGestureRecognizer()
      ..onTap = () => _open(LegalLinks.accountDeletion);
  }

  @override
  void dispose() {
    _privacy.dispose();
    _deletion.dispose();
    super.dispose();
  }

  void _open(Uri url) {
    unawaited(Haptics.light());
    unawaited(launchUrl(url, mode: LaunchMode.inAppBrowserView));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final link = TextStyle(
      decoration: TextDecoration.underline,
      decorationColor: t.muted,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text.rich(
        key: const ValueKey('profile-privacy'),
        TextSpan(
          children: [
            TextSpan(
              text: l10n.profileNextPrivacyLink,
              style: link,
              recognizer: _privacy,
            ),
            const TextSpan(text: ' · '),
            TextSpan(
              text: l10n.profileNextDeletionLink,
              style: link,
              recognizer: _deletion,
            ),
          ],
        ),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: t.muted),
      ),
    );
  }
}
