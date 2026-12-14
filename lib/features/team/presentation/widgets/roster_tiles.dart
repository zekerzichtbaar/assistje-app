import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/daylight.dart';
import '../../../../core/widgets/sticker_chevron.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/roster_models.dart';
import 'roster_ui.dart';

/// Eén speler in de selectie: rugnummer, avatar, naam + markers, positie.
/// Tik = spelerdetail.
///
/// Rij 14/10, naam Figtree 700 15, positie 13 `muted` en een inktpijltje van
/// 14. Jouw rij ([isMe]) is een zon-gele sticker (ronding 12, schaduw 2, marge
/// 2/6) zonder "Jij"-label; marge en binnenruimte samen zijn die van een gewone
/// rij, zodat alles recht onder elkaar blijft staan.
class RosterPlayerTile extends StatelessWidget {
  const RosterPlayerTile({
    super.key,
    required this.player,
    required this.positionLabel,
    required this.onTap,
    this.isMe = false,
  });

  final RosterPlayer player;

  /// De volledige positienaam uit de sport, of `null`.
  final String? positionLabel;
  final VoidCallback onTap;

  /// Jouw eigen speler (alleen zichtbaar).
  final bool isMe;

  /// De binnenruimte van een rij.
  static const double padH = 14;
  static const double padV = 10;

  /// De marge rond jouw rij.
  static const double mineMarginH = 6;
  static const double mineMarginV = 2;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.onFill(context, isMe ? AssistjeDesign.sun : null);
    final l10n = AppLocalizations.of(context);
    final p = player;
    final content = Row(
      children: [
        SizedBox(
          width: 22,
          child: Text(
            p.shirtNumber?.toString() ?? '',
            textAlign: TextAlign.center,
            style: stickerShirtNumberStyle(context),
          ),
        ),
        const SizedBox(width: 10),
        // Een sticker: inkrand van 1,5 (zoals de Ranglijst).
        AppAvatar(
          name: p.name,
          imageUrl: p.avatarUrl,
          ring: AssistjeDesign.ink,
          ringWidth: AssistjeDesign.stickerBorder,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bij grote tekst schuiven de labels onder de naam.
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    p.name,
                    // Zonder label zegt alleen de kleur dat jij het bent.
                    semanticsLabel: isMe
                        ? '${p.name}, ${l10n.playerDetailSelfBadge}'
                        : null,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: rosterNameStyle(t),
                  ),
                  if (p.isInjured)
                    StatusSticker.injured(
                      key: ValueKey('roster-injured-${p.id}'),
                      label: l10n.rosterInjuredBadge,
                    )
                  else if (p.isOnVacation)
                    StatusSticker.vacation(
                      key: ValueKey('roster-vacation-${p.id}'),
                      label: l10n.rosterVacationBadge,
                    ),
                  if (p.isGuest)
                    RosterBadge.amber(label: l10n.rosterGuestBadge),
                ],
              ),
              if (positionLabel != null)
                Text(
                  positionLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: rosterDetailStyle(t),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        rosterChevron,
      ],
    );

    if (!isMe) {
      return Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('roster-player-${p.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: padH,
              vertical: padV,
            ),
            child: content,
          ),
        ),
      );
    }

    const radius = BorderRadius.all(Radius.circular(12));
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: mineMarginH,
        vertical: mineMarginV,
      ),
      child: DecoratedBox(
        key: const ValueKey('roster-player-mine'),
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: AssistjeDesign.of(context).shadow(StickerLift.dot),
        ),
        child: Material(
          color: AssistjeDesign.sun,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          child: InkWell(
            key: ValueKey('roster-player-${p.id}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: padH - mineMarginH,
                vertical: padV - mineMarginV,
              ),
              child: Daylight(child: content),
            ),
          ),
        ),
      ),
    );
  }
}

/// De naam in een rij van de selectie: Figtree 700 15 in inkt.
TextStyle rosterNameStyle(AssistjeTokens t) =>
    TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: t.ink);

/// De regel onder de naam: 13 `muted`.
TextStyle rosterDetailStyle(AssistjeTokens t) =>
    TextStyle(fontSize: 13, height: 1.3, color: t.muted);

/// Het pijltje van een tikbare rij: inkt, 14.
const Widget rosterChevron = StickerChevron();

/// Een trainer zonder spelersprofiel (niet aantikbaar: geen player-id).
class RosterCoachTile extends StatelessWidget {
  const RosterCoachTile({super.key, required this.coach});

  final RosterCoach coach;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);

    final vacation = coach.isOnVacation
        ? RosterBadge(
            label: l10n.rosterVacationBadge,
            tone: AttendanceTone.vacation,
          )
        : null;
    return Padding(
      key: ValueKey('roster-coach-${coach.id}'),
      padding: const EdgeInsets.symmetric(
        horizontal: RosterPlayerTile.padH,
        vertical: RosterPlayerTile.padV,
      ),
      child: Row(
        children: [
          const SizedBox(width: 32),
          AppAvatar(
            name: coach.name,
            imageUrl: coach.avatarUrl,
            ring: AssistjeDesign.ink,
            ringWidth: AssistjeDesign.stickerBorder,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      coach.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: rosterNameStyle(t),
                    ),
                    ?vacation,
                  ],
                ),
                Text(l10n.rosterCoachRole, style: rosterDetailStyle(t)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Laadweergave: twee kaarten met rijen (plat, ze tonen alleen).
class RosterSkeleton extends StatelessWidget {
  const RosterSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    key: ValueKey('roster-loading'),
    children: [
      AppCard(
        padding: EdgeInsets.all(12),
        lifted: false,
        child: SkeletonList(count: 2),
      ),
      SizedBox(height: 14),
      AppCard(
        padding: EdgeInsets.all(12),
        lifted: false,
        child: SkeletonList(),
      ),
    ],
  );
}
