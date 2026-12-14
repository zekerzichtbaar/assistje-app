import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/widgets/settings_group.dart';
import '../../data/models/player_management_models.dart';
import 'pm_ui.dart';

/// Een klein stickerlabel naast de naam (gast, admin, jij, …) in de tint
/// van de huisstijl/RSVP-tinten.
class PmBadge extends StatelessWidget {
  const PmBadge({
    super.key,
    required this.label,
    required this.sticker,
    this.stickerForeground,
  });

  final String label;
  final Color sticker;
  final Color? stickerForeground;

  @override
  Widget build(BuildContext context) =>
      StickerTag(label: label, fill: sticker, foreground: stickerForeground);
}

/// Het meldingen-icoon rechts (`PushStatusIcon`); niets zonder account.
///
/// Iedereen moet naar de native app. Wie daar al zit krijgt
/// niets, wie er nog niet zit een geel telefoontje-met-streep, ook als hij via de
/// webapp meldingen heeft. Stuurt de server [hasNativeApp] nog niet mee
/// (`null`), dan alleen de uitzonderingen van [status] als icoontje.
class PushStatusIcon extends StatelessWidget {
  const PushStatusIcon({super.key, required this.status, this.hasNativeApp});

  final PushStatus status;
  final bool? hasNativeApp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final noAccount = status == PushStatus.na || status == PushStatus.unknown;
    if (hasNativeApp != null) {
      if (hasNativeApp! || noAccount) return const SizedBox.shrink();
      return Tooltip(
        message: l10n.pmPushNone,
        child: StatusSticker.noApp(
          key: const ValueKey('pm-no-app'),
          label: l10n.pmPushNone,
          size: 22,
        ),
      );
    }
    // Meldingen aan is het gewone geval en krijgt geen icoon; alleen de
    // uitzonderingen, in gedempte inktlijn.
    final (IconData? icon, String label) = switch (status) {
      PushStatus.installed => (
        PhosphorIconsBold.deviceMobile,
        l10n.pmPushInstalled,
      ),
      PushStatus.none => (PhosphorIconsBold.bellSlash, l10n.pmPushNone),
      _ => (null, ''),
    };
    if (icon == null) return const SizedBox.shrink();
    return Semantics(
      label: label,
      child: Tooltip(
        message: label,
        child: Icon(icon, size: 16, color: t.inkSoft),
      ),
    );
  }
}

/// De naam met zijn labels. [spoken] is wat VoiceOver voorleest als dat meer
/// is dan de naam (bij jouw eigen rij zegt alleen de kleur dat jij het bent).
Widget _name(
  BuildContext context,
  String name,
  List<Widget> badges, {
  String? spoken,
}) {
  final t = AssistjeTokens.of(context);
  if (!AssistjeDesign.of(context).dark) {
    // Licht: de naam van een rij zoals op de borden (700 15); past een
    // label er niet meer naast (smal scherm, grote tekst), dan schuift het
    // eronder in plaats van over de rand.
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          name,
          semanticsLabel: spoken,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: t.ink,
          ),
        ),
        ...badges,
      ],
    );
  }
  return Row(
    children: [
      Flexible(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: t.ink,
          ),
        ),
      ),
      for (final badge in badges) ...[const SizedBox(width: 6), badge],
    ],
  );
}

/// De regel onder de naam (positie, e-mail): licht 13 `muted`, donker 12.
TextStyle _detailStyle(BuildContext context) {
  final t = AssistjeTokens.of(context);
  return AssistjeDesign.of(context).dark
      ? TextStyle(fontSize: 12, color: t.muted)
      : SettingsRow.boardDetailStyle(t);
}

/// De avatar met het uitnodigingsstipje. Licht: een eigen stip in de
/// soortkleur met inkrand (een zon-geel stipje met een witte rand verdwijnt
/// op een witte kaart); donker het stipje van [AppAvatar].
Widget _avatarWithInvite(
  BuildContext context, {
  required String name,
  required String? imageUrl,
  required InviteStatus status,
}) {
  final l10n = AppLocalizations.of(context);
  final t = AssistjeTokens.of(context);
  if (AssistjeDesign.of(context).dark) {
    return Semantics(
      label: inviteStatusLabel(l10n, status),
      child: AppAvatar(
        name: name,
        imageUrl: imageUrl,
        statusColor: inviteStatusColor(t, status),
      ),
    );
  }
  return Semantics(
    label: inviteStatusLabel(l10n, status),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        AppAvatar(name: name, imageUrl: imageUrl),
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            key: const ValueKey('pm-invite-dot'),
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: inviteStatusFill(status),
              shape: BoxShape.circle,
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Jouw eigen rij (licht): een zon-gele sticker in de kaart (ronding 12,
/// schaduw 2, 2/6 van de rand), zoals "onze" rij in een stand. De rand telt
/// mee in de padding, zodat alles recht onder de andere rijen staat.
class PmSelfRow extends StatelessWidget {
  const PmSelfRow({super.key, required this.child});

  final Widget child;

  /// Hoe ver de sticker van de kaartrand ligt.
  static const EdgeInsets margin = EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 2,
  );

  /// Wat de inhoud aan elke kant minder krijgt dan een gewone rij.
  static const double inset = 6 + AssistjeDesign.stickerBorder;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('pm-self-row'),
    margin: margin,
    decoration: BoxDecoration(
      color: AssistjeDesign.sun,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
      boxShadow: AssistjeDesign.of(context).shadow(StickerLift.dot),
    ),
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(12 - AssistjeDesign.stickerBorder),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

/// Een icoonknop in een rij (weghalen, herinneren). Licht: de stickerknop
/// van 44 met schaduw (tikbaar); de prullenbak in `dangerText`. Donker de
/// kale [IconButton] van altijd. [tapKey] staat op het tikvlak.
Widget _rowButton(
  BuildContext context, {
  required Key tapKey,
  required String label,
  required IconData icon,
  required VoidCallback onTap,
  bool danger = false,
}) {
  final t = AssistjeTokens.of(context);
  if (AssistjeDesign.of(context).dark) {
    return IconButton(
      key: tapKey,
      tooltip: label,
      onPressed: onTap,
      icon: PhosphorIcon(icon, size: 16, color: t.muted),
    );
  }
  return StickerIconButton(
    tapKey: tapKey,
    label: label,
    onTap: onTap,
    icon: PhosphorIcon(
      icon,
      size: 18,
      color: danger ? AssistjeDesign.dangerText : AssistjeDesign.ink,
    ),
  );
}

/// Eén speler in het beheeroverzicht (`PlayerItem`): rugnummer, avatar met
/// uitnodigingsstip, naam met badges, positie en het meldingen-icoon.
/// Tikken opent het beheer van die speler.
///
/// Licht: naam 700 15, positie 13, een inkt-pijltje; [isSelf] (jij speelt
/// zelf mee) is een zon-gele sticker, zonder "Jij"-label. De
/// aanvoerder krijgt perzik in plaats van de clubkleur (die is alleen voor
/// de hoofdactie).
class ManagedPlayerTile extends StatelessWidget {
  const ManagedPlayerTile({
    super.key,
    required this.player,
    required this.positionLabel,
    required this.onTap,
    this.isSelf = false,
  });

  final ManagedPlayer player;
  final String positionLabel;
  final VoidCallback onTap;

  /// Jouw eigen spelersprofiel (licht: de gele sticker).
  final bool isSelf;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final self = isSelf && !dark;
    final badges = <Widget>[
      // Een stickertje dat opvalt.
      if (player.isInjured)
        StatusSticker.injured(label: l10n.pmBadgeInjured)
      else if (player.isOnVacation)
        StatusSticker.vacation(label: l10n.pmBadgeVacation),
      if (player.isCaptain)
        PmBadge(
          key: ValueKey('pm-captain-${player.id}'),
          label: l10n.pmBadgeCaptain,
          // Donker de aanvoerder in de clubkleur, met de contrastletter;
          // licht perzik (de clubkleur is voor de hoofdactie).
          sticker: dark ? t.primary : AssistjeDesign.peach,
          stickerForeground: dark ? t.primaryContrast : null,
        ),
      if (player.isTrainer)
        PmBadge(
          key: ValueKey('pm-admin-${player.id}'),
          label: l10n.pmBadgeAdmin,
          sticker: Colors.white,
        ),
      if (player.isGuest)
        PmBadge(label: l10n.pmBadgeGuest, sticker: AssistjeDesign.sun),
    ];
    final side = self ? 14 - PmSelfRow.inset : (dark ? 16.0 : 14.0);
    final tile = Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('pm-player-${player.id}'),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: side,
            vertical: self ? 10 - PmSelfRow.margin.top : 10,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: Text(
                  player.shirtNumber?.toString() ?? '',
                  textAlign: TextAlign.center,
                  style: stickerShirtNumberStyle(context),
                ),
              ),
              const SizedBox(width: 10),
              _avatarWithInvite(
                context,
                name: player.name,
                imageUrl: player.avatarUrl,
                status: player.inviteStatus,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _name(
                      context,
                      player.name,
                      badges,
                      spoken: self
                          ? '${player.name}, ${l10n.pmBadgeSelf}'
                          : null,
                    ),
                    if (positionLabel.isNotEmpty)
                      Text(
                        positionLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _detailStyle(context),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PushStatusIcon(
                status: player.pushStatus,
                hasNativeApp: player.hasNativeApp,
              ),
              const SizedBox(width: 6),
              if (dark)
                PhosphorIcon(
                  PhosphorIconsBold.caretRight,
                  size: 16,
                  color: t.muted,
                )
              else
                SettingsRow.boardChevron,
            ],
          ),
        ),
      ),
    );
    return self ? PmSelfRow(child: tile) : tile;
  }
}

/// Een trainer zonder spelersprofiel, met prullenbak (niet bij jezelf).
/// Licht: jezelf is de zon-gele sticker (zonder "Jij"-label), de
/// prullenbak een stickerknop van 44.
class ManagedTrainerTile extends StatelessWidget {
  const ManagedTrainerTile({super.key, required this.trainer, this.onRemove});

  final ManagedTrainer trainer;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final self = trainer.isSelf && !dark;
    final onRemove = this.onRemove;
    final row = Row(
      children: [
        const SizedBox(width: 32),
        AppAvatar(name: trainer.name, imageUrl: trainer.avatarUrl),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _name(
                context,
                trainer.name,
                [
                  if (trainer.isSelf && dark)
                    PmBadge(
                      label: l10n.pmBadgeSelf,
                      sticker: AssistjeDesign.chosenPresent,
                    ),
                ],
                spoken: self ? '${trainer.name}, ${l10n.pmBadgeSelf}' : null,
              ),
              if ((trainer.email ?? '').isNotEmpty)
                Text(
                  trainer.email!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _detailStyle(context),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        PushStatusIcon(
          status: trainer.pushStatus,
          hasNativeApp: trainer.hasNativeApp,
        ),
        if (onRemove != null) ...[
          if (!dark) const SizedBox(width: 8),
          _rowButton(
            context,
            tapKey: ValueKey('pm-trainer-remove-${trainer.id}'),
            label: l10n.pmRemoveTrainerLabel(trainer.name),
            icon: PhosphorIconsBold.trash,
            danger: true,
            onTap: onRemove,
          ),
        ] else if (dark)
          const SizedBox(width: 12),
      ],
    );
    if (dark) {
      return Padding(
        key: ValueKey('pm-trainer-${trainer.id}'),
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: row,
      );
    }
    final padded = Padding(
      key: self ? null : ValueKey('pm-trainer-${trainer.id}'),
      padding: EdgeInsets.symmetric(
        horizontal: self ? 14 - PmSelfRow.inset : 14,
        vertical: onRemove != null ? 8 : 10,
      ),
      child: row,
    );
    return self
        ? KeyedSubtree(
            key: ValueKey('pm-trainer-${trainer.id}'),
            child: PmSelfRow(child: padded),
          )
        : padded;
  }
}

/// Een toeschouwer: opnieuw uitnodigen (zolang open) en weghalen. Licht:
/// beide als stickerknop van 44 (de prullenbak in `dangerText`), het
/// uitnodigingsstipje in de soortkleur.
class ManagedSpectatorTile extends StatelessWidget {
  const ManagedSpectatorTile({
    super.key,
    required this.spectator,
    this.onResend,
    this.onRemove,
  });

  final ManagedSpectator spectator;
  final VoidCallback? onResend;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final pending = spectator.inviteStatus == InviteStatus.pending;
    final onResend = this.onResend;
    final onRemove = this.onRemove;
    final resend = pending && onResend != null;
    return Padding(
      key: ValueKey('pm-spectator-${spectator.id}'),
      padding: dark
          ? const EdgeInsets.fromLTRB(16, 10, 4, 10)
          : EdgeInsets.symmetric(
              horizontal: 14,
              vertical: resend || onRemove != null ? 8 : 10,
            ),
      child: Row(
        children: [
          const SizedBox(width: 32),
          _avatarWithInvite(
            context,
            name: spectator.name,
            imageUrl: spectator.avatarUrl,
            status: spectator.inviteStatus,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _name(context, spectator.name, const []),
                Text(
                  pending ? l10n.pmInvitePending : (spectator.email ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _detailStyle(context),
                ),
              ],
            ),
          ),
          if (resend) ...[
            if (!dark) const SizedBox(width: 8),
            _rowButton(
              context,
              tapKey: ValueKey('pm-spectator-resend-${spectator.id}'),
              label: l10n.pmResendSpectatorLabel(spectator.name),
              icon: PhosphorIconsBold.bell,
              onTap: onResend,
            ),
          ],
          if (onRemove != null) ...[
            if (!dark) const SizedBox(width: 8),
            _rowButton(
              context,
              tapKey: ValueKey('pm-spectator-remove-${spectator.id}'),
              label: l10n.pmRemoveSpectatorLabel(spectator.name),
              icon: PhosphorIconsBold.trash,
              danger: true,
              onTap: onRemove,
            ),
          ] else if (dark)
            const SizedBox(width: 12),
        ],
      ),
    );
  }
}
