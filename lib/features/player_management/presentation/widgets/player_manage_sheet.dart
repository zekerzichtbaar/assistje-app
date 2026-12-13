import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/player_management_controller.dart';
import '../../data/models/player_management_models.dart';
import 'pm_ui.dart';

/// Wat de trainer in het beheer van één speler koos dat buiten de sheet
/// verder gaat.
enum PlayerManageResult { profile, edit, deleted }

/// Het beheer van één speler (het trainersdeel van `Trainer/PlayerDetail`):
/// spelerpagina, bewerken, verwijderen, vaste aanvoerder,
/// beheerders-rechten, losse bevoegdheden en de uitnodiging. De sheet volgt
/// de controller, dus schakelaars zie je meteen omgaan.
///
/// Licht: de naam in Archivo Black, delen gescheiden door een stippellijn,
/// de schakelaars als rijen in een platte kaart (er staan schakelaars in,
/// dus geen schaduw) en "Mag ook" als sectiekop in de smalle letter.
Future<PlayerManageResult?> showPlayerManageSheet(
  BuildContext context, {
  required int teamId,
  required int playerId,
  required bool readOnly,
  required Map<String, bool> features,
  required String positionLabel,
  bool showProfile = true,
}) => showAppSheet<PlayerManageResult>(
  context: context,
  scrollable: true,
  builder: (context) => _PlayerManagePanel(
    teamId: teamId,
    playerId: playerId,
    readOnly: readOnly,
    features: features,
    positionLabel: positionLabel,
    showProfile: showProfile,
  ),
);

class _PlayerManagePanel extends ConsumerStatefulWidget {
  const _PlayerManagePanel({
    required this.teamId,
    required this.playerId,
    required this.readOnly,
    required this.features,
    required this.positionLabel,
    required this.showProfile,
  });

  final int teamId;
  final int playerId;
  final bool readOnly;
  final Map<String, bool> features;
  final String positionLabel;

  /// De knop naar de spelerpagina; niet als je daar al bent.
  final bool showProfile;

  @override
  ConsumerState<_PlayerManagePanel> createState() => _PlayerManagePanelState();
}

class _PlayerManagePanelState extends ConsumerState<_PlayerManagePanel> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _emailError;

  PlayerManagementController get _controller =>
      ref.read(playerManagementControllerProvider(widget.teamId).notifier);

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<Object?> Function() action, {
    String? success,
    String? failure,
  }) async {
    if (_busy) return;
    final l10n = _l10n;
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showPmError(context, failure ?? l10n.pmActionFailed, error);
    } else if (success != null) {
      showPmSuccess(context, success);
    } else {
      unawaited(Haptics.light());
    }
  }

  Future<void> _captain(ManagedPlayer player, bool value) =>
      _run(() => _controller.setCaptain(player.id, captain: value));

  Future<void> _trainer(ManagedPlayer player, bool value) async {
    final l10n = _l10n;
    final ok = await confirmPm(
      context,
      message: value
          ? l10n.pmTrainerGrantConfirm(player.name)
          : l10n.pmTrainerRevokeConfirm(player.name),
      destructive: !value,
    );
    if (!ok || !mounted) return;
    await _run(() => _controller.setTrainer(player.id, isTrainer: value));
  }

  Future<void> _ability(
    ManagedPlayer player,
    String ability,
    bool value,
  ) async {
    final l10n = _l10n;
    final label = abilityLabel(l10n, ability);
    final ok = await confirmPm(
      context,
      message: value
          ? l10n.pmAbilityGrantConfirm(player.name, label.toLowerCase())
          : l10n.pmAbilityRevokeConfirm(player.name, label),
      destructive: !value,
    );
    if (!ok || !mounted) return;
    await _run(
      () => _controller.setAbility(player.id, ability: ability, granted: value),
    );
  }

  Future<void> _invite(ManagedPlayer player) async {
    final l10n = _l10n;
    final email = _email.text.trim();
    if (!looksLikeEmail(email)) {
      setState(
        () => _emailError = email.isEmpty
            ? l10n.pmEmailRequired
            : l10n.pmEmailInvalid,
      );
      return;
    }
    setState(() => _emailError = null);
    if (_busy) return;
    setState(() => _busy = true);
    final error = await _controller.invitePlayer(player.id, email);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      _email.clear();
      showPmSuccess(context, l10n.pmInviteSent);
      return;
    }
    final field = pmFieldError(error, 'email');
    if (field != null) {
      setState(() => _emailError = field);
    } else {
      showPmError(context, l10n.pmActionFailed, error);
    }
  }

  Future<void> _delete(ManagedPlayer player) async {
    final l10n = _l10n;
    final ok = await confirmPm(
      context,
      title: l10n.pmDeleteTitle(player.name),
      message: l10n.pmDeleteMessage,
      confirmLabel: l10n.pmDelete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final error = await _controller.deletePlayer(player.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showPmError(context, l10n.pmActionFailed, error);
      return;
    }
    Navigator.of(context).pop(PlayerManageResult.deleted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final state = ref
        .watch(playerManagementControllerProvider(widget.teamId))
        .value;
    final player = state?.player(widget.playerId);
    if (player == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: SkeletonList(count: 3),
      );
    }
    final readOnly = widget.readOnly || (state?.writesForbidden ?? false);
    final selfId = [
      for (final trainer in state!.data.trainers)
        if (trainer.isSelf) trainer.id,
    ].firstOrNull;
    final isSelf = selfId != null && player.userId == selfId;
    final enabled = !readOnly && !_busy;
    final abilities = [
      for (final ability in PlayerAbility.all)
        if (abilityFeature(ability) case final feature
            when feature == null || widget.features[feature] != false)
          ability,
    ];

    final dark = AssistjeDesign.of(context).dark;
    return Column(
      key: ValueKey('pm-manage-${player.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AppAvatar(name: player.name, imageUrl: player.avatarUrl, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    key: const ValueKey('pm-manage-name'),
                    // Licht: titels schreeuwen (Archivo Black 22).
                    style: dark
                        ? TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: t.ink,
                          )
                        : DesignType.wide(
                            fontSize: 22,
                            color: AssistjeDesign.ink,
                            height: 1.15,
                          ),
                  ),
                  if (!dark) const SizedBox(height: 4),
                  Text(
                    [
                      if (player.shirtNumber != null) '#${player.shirtNumber}',
                      if (widget.positionLabel.isNotEmpty) widget.positionLabel,
                      inviteStatusLabel(l10n, player.inviteStatus),
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 13,
                      height: dark ? null : 1.35,
                      color: t.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        pmPart(context, dark: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (widget.showProfile)
              SecondaryButton(
                key: const ValueKey('pm-manage-profile'),
                label: l10n.pmViewProfile,
                icon: const PhosphorIcon(PhosphorIconsDuotone.user, size: 16),
                onPressed: () =>
                    Navigator.of(context).pop(PlayerManageResult.profile),
              ),
            if (!readOnly) ...[
              SecondaryButton(
                key: const ValueKey('pm-manage-edit'),
                label: l10n.pmEdit,
                icon: const PhosphorIcon(
                  PhosphorIconsDuotone.notePencil,
                  size: 16,
                ),
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).pop(PlayerManageResult.edit),
              ),
              // `btn('danger', 'sm')`, wit met rode letters.
              AppButtonBase(
                key: const ValueKey('pm-manage-delete'),
                label: l10n.pmDelete,
                icon: const PhosphorIcon(PhosphorIconsDuotone.trash, size: 16),
                background: t.surface,
                foreground: AssistjeDesign.of(context).dark
                    ? AssistjeDesign.dangerTextDark
                    : AssistjeDesign.dangerText,
                horizontalPadding: 16,
                onPressed: _busy ? null : () => _delete(player),
              ),
            ],
          ],
        ),
        if (!readOnly) ..._inviteSection(player, l10n, t),
        if (!player.isGuest)
          if (dark)
            ..._darkToggles(player, l10n, abilities, isSelf, enabled)
          else
            ..._boardToggles(player, l10n, abilities, isSelf, enabled),
      ],
    );
  }

  PmToggleRow _captainRow(
    ManagedPlayer player,
    AppLocalizations l10n,
    bool enabled,
  ) => PmToggleRow(
    key: const ValueKey('pm-toggle-captain'),
    title: l10n.pmCaptain,
    subtitle: l10n.pmCaptainHint,
    value: player.isCaptain,
    onChanged: enabled ? (v) => _captain(player, v) : null,
  );

  PmToggleRow _trainerRow(
    ManagedPlayer player,
    AppLocalizations l10n,
    bool isSelf,
    bool enabled,
  ) => PmToggleRow(
    key: const ValueKey('pm-toggle-trainer'),
    title: l10n.pmTrainerRole,
    subtitle: l10n.pmTrainerRoleHint,
    value: player.isTrainer,
    onChanged: enabled && !(isSelf && player.isTrainer)
        ? (v) => _trainer(player, v)
        : null,
  );

  PmToggleRow _abilityRow(
    ManagedPlayer player,
    AppLocalizations l10n,
    String ability,
    bool enabled,
  ) => PmToggleRow(
    key: ValueKey('pm-toggle-ability-$ability'),
    title: abilityLabel(l10n, ability),
    subtitle: abilityHint(l10n, ability),
    value: player.hasAbility(ability),
    onChanged: enabled ? (v) => _ability(player, ability, v) : null,
  );

  /// Donker: losse grijze vlakken, zoals altijd.
  List<Widget> _darkToggles(
    ManagedPlayer player,
    AppLocalizations l10n,
    List<String> abilities,
    bool isSelf,
    bool enabled,
  ) => [
    const SizedBox(height: 16),
    _captainRow(player, l10n, enabled),
    const SizedBox(height: 10),
    if (!player.hasAccount)
      PmNotice(
        key: const ValueKey('pm-trainer-no-account'),
        text: l10n.pmTrainerRoleNoAccount,
      )
    else
      _trainerRow(player, l10n, isSelf, enabled),
    if (player.hasAccount && !player.isTrainer && abilities.isNotEmpty) ...[
      const SizedBox(height: 14),
      // De smalle sectiekop van de agenda.
      SectionLabel(l10n.pmAbilitiesHeader),
      for (final ability in abilities) ...[
        _abilityRow(player, l10n, ability, enabled),
        const SizedBox(height: 8),
      ],
    ],
  ];

  /// Licht: de schakelaars als rijen in een platte kaart met stippellijnen
  /// (zoals Functies in de teaminstellingen); "Mag ook" als sectiekop.
  List<Widget> _boardToggles(
    ManagedPlayer player,
    AppLocalizations l10n,
    List<String> abilities,
    bool isSelf,
    bool enabled,
  ) {
    Widget card(Key key, List<Widget> rows) => AppCard(
      key: key,
      padding: EdgeInsets.zero,
      lifted: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const StickerDivider(),
            rows[i],
          ],
        ],
      ),
    );

    return [
      pmPart(context, dark: 16),
      card(const ValueKey('pm-manage-roles'), [
        _captainRow(player, l10n, enabled),
        if (player.hasAccount) _trainerRow(player, l10n, isSelf, enabled),
      ]),
      if (!player.hasAccount) ...[
        const SizedBox(height: 10),
        PmNotice(
          key: const ValueKey('pm-trainer-no-account'),
          text: l10n.pmTrainerRoleNoAccount,
        ),
      ],
      if (player.hasAccount && !player.isTrainer && abilities.isNotEmpty) ...[
        const SizedBox(height: 14),
        SettingsSection(
          key: const ValueKey('pm-manage-abilities'),
          title: l10n.pmAbilitiesHeader,
          child: card(const ValueKey('pm-manage-abilities-card'), [
            for (final ability in abilities)
              _abilityRow(player, l10n, ability, enabled),
          ]),
        ),
      ],
    ];
  }

  List<Widget> _inviteSection(
    ManagedPlayer player,
    AppLocalizations l10n,
    AssistjeTokens t,
  ) {
    switch (player.inviteStatus) {
      case InviteStatus.accepted:
      case InviteStatus.unknown:
        return const [];
      case InviteStatus.pending:
        final dark = Theme.of(context).brightness == Brightness.dark;
        return [
          pmPart(context, dark: 16),
          Container(
            key: const ValueKey('pm-invite-pending'),
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            // Een gele sticker (huisstijlgeel, inkrand).
            decoration: BoxDecoration(
              color: dark
                  ? AssistjeDesign.sun.withValues(alpha: 0.18)
                  : AssistjeDesign.sun,
              borderRadius: BorderRadius.circular(
                AssistjeDesign.of(context).fieldCorner,
              ),
              border: dark
                  ? null
                  : Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
            ),
            child: Row(
              children: [
                PhosphorIcon(
                  PhosphorIconsDuotone.envelopeSimple,
                  size: 20,
                  color: dark ? t.ink : AssistjeDesign.ink,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.pmInvitePendingTitle,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: dark ? t.ink : AssistjeDesign.ink,
                        ),
                      ),
                      if ((player.email ?? '').isNotEmpty)
                        Text(
                          l10n.pmInvitePendingTo(player.email!),
                          style: TextStyle(
                            fontSize: 12,
                            color: !dark
                                ? AssistjeDesign.ink.withValues(alpha: 0.7)
                                : t.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                // `btn('secondary', 'sm')`.
                SecondaryButton(
                  key: const ValueKey('pm-invite-resend'),
                  label: l10n.pmInviteResend,
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () => _controller.resendPlayerInvite(player.id),
                          success: l10n.pmInviteResent,
                        ),
                ),
              ],
            ),
          ),
        ];
      case InviteStatus.none:
        final dark = AssistjeDesign.of(context).dark;
        return [
          pmPart(context, dark: 16),
          // Licht: een crème vlak met inkrand zonder schaduw (er staat een
          // veld in); de knop erin is de sticker.
          Container(
            key: const ValueKey('pm-invite-form'),
            padding: EdgeInsets.all(dark ? 12 : 14),
            decoration: BoxDecoration(
              color: t.raised,
              borderRadius: BorderRadius.circular(
                dark ? AssistjeTokens.radiusXl : AssistjeDesign.buttonRadius,
              ),
              border: dark
                  ? null
                  : Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.pmInviteTitle,
                  style: TextStyle(
                    fontSize: dark ? 14 : 15,
                    fontWeight: dark ? FontWeight.w600 : FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.pmInviteHint(player.name),
                  style: TextStyle(
                    fontSize: dark ? 12 : 13,
                    height: dark ? null : 1.35,
                    color: t.inkSoft,
                  ),
                ),
                SizedBox(height: dark ? 8 : 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('pm-invite-email'),
                        controller: _email,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: InputDecoration(
                          hintText: l10n.pmFieldEmail,
                          errorText: _emailError,
                          errorStyle: pmErrorStyle(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PrimaryButton(
                      key: const ValueKey('pm-invite-send'),
                      label: l10n.pmInviteSend,
                      loading: _busy,
                      onPressed: _busy ? null : () => _invite(player),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ];
    }
  }
}
